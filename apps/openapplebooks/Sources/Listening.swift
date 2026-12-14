import SwiftUI
import AVFoundation
import AVKit
import MediaPlayer

func clockString(_ seconds: Double) -> String {
    let ticks = max(0, Int(seconds))
    if ticks >= 3600 { return String(format: "%d:%02d:%02d", ticks / 3600, ticks / 60 % 60, ticks % 60) }
    return String(format: "%d:%02d", ticks / 60, ticks % 60)
}

@MainActor @Observable
final class ListeningSession: NSObject, AVAudioPlayerDelegate {
    weak var shelf: Bookshelf?
    private(set) var book: Book?
    private(set) var isPlaying = false
    private(set) var duration: Double = 0
    private(set) var time: Double = 0
    private(set) var track = 0
    private(set) var loading = false
    // The bundled first track is temporary while a later chapter is restoring.
    // Losing connectivity must leave the saved chapter and offset intact.
    @ObservationIgnored private var preservingResumePoint = false
    var downloadError: String?
    // LibriVox 4023, second-resolution durations in the edition's track order.
    static let chapters: [Int] = [
        328, 296, 586, 370, 344, 801, 638, 719, 585, 748, 544, 226, 571, 403, 568,
        1122, 458, 1682, 693, 550, 665, 567, 513, 659, 499, 735, 428, 473, 835,
        378, 517, 476, 578, 679, 994, 662, 499, 364, 489, 540, 782, 602, 1503,
        778, 587, 969, 1242, 713, 692, 756, 628, 950, 922, 504, 734, 956, 529,
        799, 807, 513, 445
    ]
    var isSeries: Bool {
        guard let book else { return false }
        return book.id == "prideAudio" && shelf?.isSample(book) == false
    }
    var trackLengths: [Int] { isSeries ? Self.chapters : [Int(duration)] }
    var trackStart: Int { trackLengths.prefix(track).reduce(0, +) }
    var absoluteTime: Int { trackStart + Int(time) }
    var durationRemaining: String {
        let seconds = max(0, Int(Double(trackLengths.reduce(0, +) - absoluteTime) / Double(max(0.1, rate))))
        if seconds >= 3600 { return "\(seconds / 3600) hours, \(seconds % 3600 / 60) minutes left" }
        return "\(Int(ceil(Double(seconds) / 60))) minutes left"
    }
    @ObservationIgnored private var request: Task<Void, Never>?
    var rate: Float = 1 {
        didSet { output?.rate = rate; shelf?.data.audioRate = rate; publishStatus() }
    }
    var volume: Float = 1 { didSet { output?.volume = volume } }
    var stopAt: Date? {
        didSet {
            sleepClock?.cancel()
            guard let deadline = stopAt else { sleepClock = nil; return }
            sleepClock = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow))) }
                catch { return }
                guard let self, self.stopAt == deadline else { return }
                self.stopAt = nil
                if self.isPlaying { self.pause() }
            }
        }
    }
    var untilEnd = false
    var sleepTimerLabel: String {
        if untilEnd { return "End of chapter" }
        if let stopAt { return "Stops at " + stopAt.formatted(date: .omitted, time: .shortened) }
        return "Off"
    }
    @ObservationIgnored private var sleepClock: Task<Void, Never>?
    @ObservationIgnored private var output: AVAudioPlayer?
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var registered = false

    func load(_ item: Book) throws {
        if item == book && !(shelf?.owns(item) == true && duration == 120 && (output?.duration ?? 0) > 120) { return }
        guard let url = item.url else { throw BookError.missing }
        let player = try AVAudioPlayer(contentsOf: url)
        guard player.duration > 0 else { throw BookError.unreadable }
        close()
        output = player
        player.enableRate = true
        player.volume = volume
        player.delegate = self
        player.prepareToPlay()
        book = item
        duration = player.duration
        if shelf?.isSample(item) == true { duration = min(120, duration) }
        rate = shelf?.data.audioRate ?? 1
        let state = shelf?.state(item)
        let start = state?.position.map(Double.init) ?? (state?.fraction ?? 0) * duration
        if isSeries && start >= Double(Self.chapters[0]) {
            preservingResumePoint = true
            goTo(absolute: Int(start), resume: false)
        } else { seek(start >= duration - 1 ? 0 : start) }
    }

    func goTo(absolute: Int, resume: Bool) {
        var remaining = max(0, absolute)
        for (index, length) in trackLengths.enumerated() {
            if remaining < length {
                if index == track { seek(Double(remaining)); persist() }
                else { selectTrack(index, offset: Double(remaining), resume: resume) }
                return
            }
            remaining -= length
        }
        selectTrack(0, offset: 0, resume: resume)
    }

    private func bundledTrack(_ index: Int) -> URL? {
        Bundle.main.url(forResource: String(format: "prideAudio%02d", index + 1), withExtension: "m4a")
    }
    private func cachedTrack(_ index: Int) -> URL {
        URL.cachesDirectory.appending(path: "PrideAudio/\(index).mp3")
    }
    func downloaded(_ index: Int) -> Bool {
        !isSeries || bundledTrack(index) != nil || FileManager.default.fileExists(atPath: cachedTrack(index).path)
    }
    var localChapterNumbers: [Int] {
        Self.chapters.indices.compactMap { index in
            bundledTrack(index) != nil || FileManager.default.fileExists(atPath: cachedTrack(index).path) ? index + 1 : nil
        }
    }
    func isBundledChapter(_ number: Int) -> Bool { bundledTrack(number - 1) != nil }
    func removeLocalChapter(_ number: Int) throws {
        let index = number - 1
        guard Self.chapters.indices.contains(index), !isBundledChapter(number), !(isSeries && track == index) else { return }
        try FileManager.default.removeItem(at: cachedTrack(index))
    }

    func selectTrack(_ index: Int, offset: Double = 0, resume: Bool) {
        guard isSeries, Self.chapters.indices.contains(index) else { seek(0); return }
        request?.cancel()
        let timerDeadline = stopAt
        downloadError = nil
        pause()
        loading = true
        request = Task { [weak self] in
            guard let self else { return }
            do {
                let url: URL
                if let file = self.bundledTrack(index) { url = file }
                else {
                    url = self.cachedTrack(index)
                    if !FileManager.default.fileExists(atPath: url.path) {
                        let path = String(format: "prideandprejudice_%02d_austen_64kb.mp3", index + 1)
                        guard let link = URL(string: "https://archive.org/download/prideandprejudice_1005_librivox/" + path)
                        else { throw BookError.missing }
                        let (temporary, response) = try await URLSession.shared.download(from: link)
                        try Task.checkCancellation()
                        guard let status = response as? HTTPURLResponse, (200...299).contains(status.statusCode),
                              let decoded = try? AVAudioPlayer(contentsOf: temporary),
                              abs(decoded.duration - Double(Self.chapters[index])) < 12 else { throw BookError.unreadable }
                        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                        try FileManager.default.moveItem(at: temporary, to: url)
                    }
                }
                try Task.checkCancellation()
                let player = try AVAudioPlayer(contentsOf: url)
                player.delegate = self
                player.enableRate = true
                player.rate = self.rate
                player.volume = self.volume
                self.output = player
                self.duration = player.duration
                self.track = index
                self.loading = false
                self.seek(offset)
                self.persist()
                // A sleep timer may have elapsed while the next chapter downloaded.
                if resume, timerDeadline.map({ $0 > .now }) ?? true { self.play() }
            } catch {
                if !Task.isCancelled {
                    self.loading = false
                    self.downloadError = "Track \(index + 1) is unavailable. \(error.localizedDescription)"
                }
            }
        }
    }

    func toggle() { if isPlaying { pause() } else { play() } }

    func play() {
        guard let output, !loading else { return }
        if let stopAt, stopAt <= .now { self.stopAt = nil }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio)
            try session.setActive(true)
        } catch { downloadError = error.localizedDescription; return }
        if time >= duration - 0.25 { seek(0) }
        guard output.play() else { downloadError = "This file couldn’t start playback."; return }
        preservingResumePoint = false
        isPlaying = true
        registerControls()
        publishStatus()
        timer?.cancel()
        timer = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
                guard let self, let output = self.output else { return }
                if let stopAt = self.stopAt, stopAt <= .now { self.stopAt = nil; self.pause(); return }
                let previous = Int(self.time)
                self.time = min(output.currentTime, self.duration)
                if self.time >= self.duration { self.finish(); return }
                if !output.isPlaying && self.time > 0 { self.pause(); return }
                if Int(self.time) / 5 > previous / 5 { self.persist() }
            }
        }
    }

    func pause() {
        timer?.cancel()
        output?.pause()
        isPlaying = false
        persist()
        publishStatus()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func seek(_ value: Double) {
        guard !loading else { return }
        preservingResumePoint = false
        time = max(0, min(value, duration))
        output?.currentTime = time
        publishStatus()
    }

    func close() {
        request?.cancel()
        loading = false
        downloadError = nil
        if output != nil { pause() }
        output?.stop()
        output = nil
        preservingResumePoint = false
        book = nil
        time = 0
        track = 0
        duration = 0
        untilEnd = false
        stopAt = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    private func finish() {
        guard isPlaying else { return }
        time = duration
        pause()
        if isSeries && track + 1 < Self.chapters.count {
            selectTrack(track + 1, resume: !untilEnd)
            untilEnd = false
            return
        }
        untilEnd = false
        stopAt = nil
        if let book, let shelf, !shelf.isSample(book), shelf.state(book).completed == nil { shelf.toggleFinished(book) }
    }

    func persist() {
        guard let book, duration > 0, !loading, !preservingResumePoint else { return }
        let total = isSeries ? Double(Self.chapters.reduce(0, +)) : duration
        shelf?.update(book, position: absoluteTime, fraction: (Double(trackStart) + time) / total)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self, self.output === player else { return }
            if flag { self.finish() } else { self.pause() }
        }
    }

    private func publishStatus() {
        guard let book else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: book.title, MPMediaItemPropertyArtist: book.author,
            MPMediaItemPropertyPlaybackDuration: duration, MPNowPlayingInfoPropertyElapsedPlaybackTime: time,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? rate : 0
        ]
    }

    private func registerControls() {
        guard !registered else { return }
        registered = true
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.preferredIntervals = [15]
        for (command, interval) in [(center.skipForwardCommand, 15.0), (center.skipBackwardCommand, -15.0)] {
            command.addTarget { [weak self] _ in
                Task { @MainActor in if let self { self.seek(self.time + interval); self.persist() } }
                return .success
            }
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let seconds = (event as? MPChangePlaybackPositionCommandEvent)?.positionTime else { return .commandFailed }
            Task { @MainActor in self?.seek(seconds); self?.persist() }
            return .success
        }
    }
}

struct MiniPlayer: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    var body: some View {
        let player = shelf.player
        HStack(spacing: 13) {
            Button { shelf.playerVisible = true } label: {
                HStack {
                    Cover(book: book, width: 37, shadow: false)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.title).font(.subheadline.weight(.medium)).lineLimit(1)
                        Text(player.durationRemaining).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("audio.mini")
            Button { player.seek(player.time - 15); player.persist() } label: { Image(systemName: "gobackward.15") }
                .accessibilityLabel("Back 15 seconds")
                .accessibilityIdentifier("audio.miniBack").disabled(player.loading)
            Button { player.toggle() } label: { Image(systemName: player.isPlaying ? "pause.fill" : "play.fill") }
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                .accessibilityIdentifier("audio.miniToggle").disabled(player.loading)
                .frame(width: 30)
        }
        .font(.title3.weight(.medium)).padding(.horizontal, 12)
    }
}

struct PlayerView: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book
    @State private var chapters = false
    @State private var customSleep = false
    @State private var sleepOptions = false
    @State private var choosingSpeed = false
    @State private var hours = 0
    @State private var minutes = 1
    @State private var skipMessage: String?

    var body: some View {
        @Bindable var player = shelf.player
        GeometryReader { frame in
            let width = max(145, min(frame.size.width - 50, frame.size.height * 0.465))
            VStack(spacing: 0) {
                Button { dismiss() } label: {
                    Capsule().fill(.white.opacity(0.57)).frame(width: 38, height: 5)
                        .frame(width: 100, height: 36).contentShape(Rectangle())
                }.accessibilityLabel("Minimize").accessibilityIdentifier("audio.minimize")
                Cover(book: book, width: width, describedAs: "audio.cover")
                    .overlay { if player.loading { ProgressView().controlSize(.large).padding().background(.ultraThinMaterial, in: Circle()) } }
                    .shadow(color: .black.opacity(0.26), radius: 16, y: 12)
                    .padding(.bottom, 23)
                Spacer(minLength: 0)
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(player.isSeries ? "Track \(player.track + 1)" : book.title).font(.title3.bold()).lineLimit(1)
                        Text(player.isSeries ? book.credit : book.narrator.map { "\(book.author) — \($0)" } ?? book.author)
                            .font(.headline.weight(.regular)).foregroundStyle(.white.opacity(0.66)).lineLimit(1)
                    }
                    Spacer()
                    Menu {
                        Button("Add Bookmark", systemImage: "bookmark") { shelf.bookmark(book, at: player.absoluteTime) }
                        ShareLink(item: book.credit)
                        Button("Close Audiobook", systemImage: "xmark.circle", role: .destructive) {
                            dismiss()
                            player.close()
                        }
                    } label: {
                        Image(systemName: "ellipsis").font(.headline).frame(width: 32, height: 32)
                            .background(.white.opacity(0.16), in: Circle())
                    }.accessibilityLabel("More").accessibilityIdentifier("audio.more")
                }
                .padding(.bottom, 11)
                Slider(value: Binding(get: { player.time }, set: { player.seek($0) }),
                       in: 0...max(1, player.duration), onEditingChanged: { active in if !active { player.persist() } })
                    .accessibilityLabel("Playback position")
                    .accessibilityIdentifier("audio.position")
                    .accessibilityValue(clockString(player.time))
                    .disabled(player.loading)
                    .overlay(alignment: .leading) {
                        if let message = skipMessage {
                            Text(message).font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 5)
                                .background(.black.opacity(0.58), in: Capsule()).offset(x: 12, y: -30)
                                .allowsHitTesting(false)
                                .task(id: message) {
                                    do { try await Task.sleep(for: .seconds(1.3)) } catch { return }
                                    withAnimation { skipMessage = nil }
                                }
                        }
                    }
                HStack {
                    Text(clockString(player.time))
                    Spacer()
                    Text(player.durationRemaining)
                    Spacer()
                    Text("−\(clockString(player.duration - player.time))")
                }.font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.7))
                Spacer(minLength: 9)
                HStack {
                    Spacer()
                    Button { player.seek(player.time - 15); player.persist(); skipMessage = "−0:15" } label: { Image(systemName: "gobackward.15") }
                        .accessibilityLabel("Back 15 seconds").accessibilityIdentifier("audio.back")
                    Spacer()
                    Button { player.toggle() } label: {
                        Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 43))
                            .frame(width: 54, height: 54)
                    }.accessibilityLabel(player.isPlaying ? "Pause" : "Play").accessibilityIdentifier("audio.toggle")
                    Spacer()
                    Button { player.seek(player.time + 15); player.persist(); skipMessage = "+0:15" } label: { Image(systemName: "goforward.15") }
                        .accessibilityLabel("Forward 15 seconds").accessibilityIdentifier("audio.forward")
                    Spacer()
                }.font(.system(size: 31, weight: .medium))
                    .disabled(player.loading)
                Spacer(minLength: 10)
                if shelf.isSample(book) {
                    Button("Get Full Audiobook") {
                        player.close()
                        shelf.acquire(book)
                        do { try player.load(book) }
                        catch { player.downloadError = error.localizedDescription }
                    }.buttonStyle(.bordered).buttonBorderShape(.capsule)
                } else {
                    HStack {
                        Image(systemName: "speaker.fill")
                        Slider(value: $player.volume).accessibilityLabel("Volume")
                        Image(systemName: "speaker.wave.3.fill")
                    }.font(.caption).opacity(0.78)
                }
                HStack {
                    Button { choosingSpeed = true } label: {
                        Text("\(String(format: "%g", player.rate))×").font(.headline).frame(minWidth: 42, minHeight: 44)
                    }
                        .accessibilityLabel("Playback Speed").accessibilityIdentifier("audio.speed")
                        .accessibilityValue("\(String(format: "%g", player.rate)) times")
                        .popover(isPresented: $choosingSpeed, arrowEdge: .bottom) {
                            VStack(spacing: 0) {
                                Text("Narration Speed").font(.subheadline.weight(.medium)).padding(.top, 12)
                                Picker("Narration Speed", selection: $player.rate) {
                                    ForEach(5...20, id: \.self) { n in
                                        let rate = Float(n) / 10
                                        Text("\(String(format: "%g", rate))×").tag(rate)
                                    }
                                }.pickerStyle(.wheel).frame(width: 197, height: 162).clipped()
                                    .accessibilityIdentifier("audio.speedWheel")
                            }.padding(.horizontal, 8).presentationCompactAdaptation(.popover)
                                .preferredColorScheme(.dark)
                        }
                    Spacer()
                    Button {
                        customSleep=false
                        sleepOptions=true
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: player.stopAt != nil || player.untilEnd ? "moon.zzz.fill" : "moon.zzz")
                            if let stop = player.stopAt { Text(stop, style: .timer).font(.caption).monospacedDigit() }
                        }.frame(minWidth:44,minHeight:44).contentShape(.rect)
                    }.accessibilityLabel("Sleep Timer").accessibilityIdentifier("audio.sleep")
                        .accessibilityValue(player.sleepTimerLabel)
                        .popover(isPresented: $sleepOptions, arrowEdge: .bottom) {
                            Group {
                                if customSleep {sleepPicker(player)}
                                else {sleepChoices(player)}
                            }.presentationCompactAdaptation(.popover).preferredColorScheme(.dark)
                        }
                    Spacer()
                    RoutePicker().frame(width: 40, height: 40)
                    Spacer()
                    Button("Chapters", systemImage: "list.bullet") { chapters = true }
                        .labelStyle(.iconOnly).accessibilityIdentifier("audio.tracks")
                }.font(.title3.weight(.medium)).opacity(0.82).padding(.vertical, 15)
            }
            .frame(maxWidth: .infinity).padding(.horizontal, 28)
        }
        .background(LinearGradient(colors: [book.tint, book.tint.opacity(0.93), book.tint.opacity(0.57)],
                                   startPoint: .top, endPoint: .bottom).background(.black).ignoresSafeArea())
        .foregroundStyle(.white).tint(.white).preferredColorScheme(.dark)
        .onDisappear { player.persist() }
        .alert("Unable to Play", isPresented: Binding(get: { player.downloadError != nil }, set: { if !$0 { player.downloadError = nil } })) {
            Button("OK") {}
        } message: { Text(player.downloadError ?? "") }
        .sheet(isPresented: $chapters) {
            NavigationStack {
                List {
                    Section {
                        ForEach(player.trackLengths.indices, id: \.self) { number in
                            Button {
                                player.selectTrack(number, resume: player.isPlaying)
                                chapters = false
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("Track \(number + 1)")
                                        Text(clockString(Double(player.trackLengths[number]))).font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if number == player.track { Image(systemName: "waveform") }
                                    else if !player.downloaded(number) { Image(systemName: "icloud.and.arrow.down") }
                                }
                            }
                            .accessibilityIdentifier("audio.track.\(number + 1)")
                        }
                    }
                    Section("Bookmarks") {
                        ForEach(shelf.state(book).bookmarks, id: \.self) { second in
                            Button(clockString(Double(second))) { player.goTo(absolute: second, resume: player.isPlaying); chapters = false }
                                .swipeActions { Button("Delete", role: .destructive) { shelf.bookmark(book, at: second) } }
                        }
                        Button("Bookmark Current Position", systemImage: "bookmark") { shelf.bookmark(book, at: player.absoluteTime) }
                    }
                }
                .navigationTitle(book.title).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
            }.preferredColorScheme(.dark)
        }
    }

    private func sleepChoices(_ player:ListeningSession)->some View {
        VStack(alignment:.leading,spacing:0) {
            timerOption("Custom") {customSleep=true}
                .accessibilityIdentifier("audio.sleepCustom")
            timerOption("When current chapter ends",checked:player.untilEnd) {
                player.stopAt=nil
                player.untilEnd=true
                sleepOptions=false
            }
            ForEach([60,45,30,15,10,5],id:\.self) { count in
                timerOption(count==60 ? "1 hour":"\(count) minutes") {
                    player.stopAt=Date().addingTimeInterval(Double(count*60))
                    player.untilEnd=false
                    sleepOptions=false
                }
            }
            timerOption("Off",checked:player.stopAt == nil && !player.untilEnd) {
                player.stopAt=nil
                player.untilEnd=false
                sleepOptions=false
            }
        }.frame(width:225).padding(.vertical,8)
    }
    private func timerOption(_ title:String,checked:Bool=false,action:@escaping ()->Void) -> some View {
        Button(action:action){
            HStack(spacing:7) {
                Image(systemName:"checkmark").font(.footnote.bold()).opacity(checked ? 1:0)
                Text(title).font(.body).multilineTextAlignment(.leading)
                Spacer()
            }.padding(.horizontal,13).frame(minHeight:44).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityAddTraits(checked ? .isSelected:[])
    }
    private func sleepPicker(_ player: ListeningSession) -> some View {
        VStack(spacing: 9) {
            Text("Custom Sleep Timer").font(.headline)
            HStack(spacing: 0) {
                Picker("Hours", selection: $hours) {
                    ForEach(0..<13, id: \.self) { Text("\($0) hr") }
                }.pickerStyle(.wheel).frame(width: 99, height: 169).clipped()
                Picker("Minutes", selection: $minutes) {
                    ForEach(0..<60, id: \.self) { Text("\($0) min") }
                }.pickerStyle(.wheel).frame(width: 99, height: 169).clipped()
            }
            Button("Done") {
                player.untilEnd = false
                player.stopAt = .now.addingTimeInterval(Double(hours * 3600 + minutes * 60))
                sleepOptions = false
            }.accessibilityIdentifier("audio.sleepDone").disabled(hours + minutes == 0).buttonStyle(.bordered)
        }.frame(width: 208).padding(14).preferredColorScheme(.dark)
    }
}

private struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = .white
        picker.activeTintColor = .cyan
        return picker
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
