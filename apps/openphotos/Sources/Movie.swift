import SwiftUI
import AVFoundation

@MainActor @Observable
final class MoviePlayer {
    let player = AVPlayer()
    private var observer: Any?
    private var status: NSKeyValueObservation?
    private var generation = UUID()
    private var pendingPlayback: UUID?
    private(set) var position = 0.0
    private(set) var selection = MovieSelection(duration: 0)
    private(set) var playing = false
    var duration: Double { selection.duration }
    var muted = true
    var rate: Float = 1

    func open(_ url: URL, duration: Double, autoplay: Bool = true) {
        stop()
        selection = MovieSelection(duration: duration)
        guard selection.length > 0 else { return }
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        player.isMuted = muted
        let session = generation
        status = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                guard let self, self.generation == session, self.pendingPlayback == nil else { return }
                // AVPlayer pauses automatically when an audio route disappears.
                self.playing = self.player.timeControlStatus != .paused
            }
        }
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.generation == session, self.pendingPlayback == nil else { return }
                let seconds = self.player.currentTime().seconds
                guard seconds.isFinite else { return }
                self.position = self.selection.constrain(seconds)
                if self.playing && seconds >= self.selection.end { self.pause() }
            }
        }
        if autoplay { play() }
    }

    func select(_ newValue: MovieSelection, at second: Double) {
        guard newValue.duration == duration else { return }
        pause()
        selection = newValue
        player.currentItem?.forwardPlaybackEndTime = newValue.end == duration
            ? .invalid : CMTime(seconds: newValue.end, preferredTimescale: 600)
        seek(second)
    }

    func play() {
        guard player.currentItem != nil, selection.length > 0 else { return }
        let from = selection.playPosition(from: position)
        if from != position { preview(); return }
        player.playImmediately(atRate: rate)
        playing = true
    }

    /// A trim gesture can leave AVPlayer on its forward boundary. Start
    /// playback only after the exact seek finishes on this same item.
    func preview() {
        guard player.currentItem != nil, selection.length > 0 else { return }
        pause()
        let ticket = UUID()
        pendingPlayback = ticket
        position = selection.start
        let time = CMTime(seconds: position, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] completed in
            Task { @MainActor [weak self] in
                guard let self, self.pendingPlayback == ticket else { return }
                self.pendingPlayback = nil
                guard completed else { return }
                self.player.playImmediately(atRate: self.rate)
                self.playing = true
            }
        }
    }

    func pause() {
        pendingPlayback = nil
        player.pause()
        playing = false
    }

    func seek(_ value: Double) {
        pendingPlayback = nil
        position = selection.constrain(value)
        player.seek(to: CMTime(seconds: position, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func stop() {
        generation = UUID()
        status?.invalidate()
        status = nil
        pause()
        if let observer { player.removeTimeObserver(observer) }
        observer = nil
        player.replaceCurrentItem(with: nil)
        position = 0
        selection = MovieSelection(duration: 0)
    }

    func toggleMuted() {
        muted.toggle()
        player.isMuted = muted
    }
}

struct PlayerSurface: UIViewRepresentable {
    let player: AVPlayer
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var videoLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    func makeUIView(context: Context) -> Surface {
        let surface = Surface()
        surface.videoLayer.videoGravity = .resizeAspect
        return surface
    }
    func updateUIView(_ view: Surface, context: Context) { view.videoLayer.player = player }
    static func dismantleUIView(_ view: Surface, coordinator: ()) { view.videoLayer.player = nil }
}

struct MovieControls: View {
    let movie: MoviePlayer
    var controlID = "movie"
    @State private var wasPlaying = false
    @State private var scrubbing = false
    var body: some View {
        HStack(spacing: 8) {
            Button {
                if movie.playing { movie.pause() } else { movie.play() }
            } label: {
                Image(systemName: movie.playing ? "pause.fill" : "play.fill").frame(width: 32, height: 44)
            }
            .accessibilityLabel(movie.playing ? "Pause" : "Play").accessibilityIdentifier(controlID + ".play")
            GeometryReader { geo in
                let elapsed = movie.position - movie.selection.start
                let progress = elapsed / max(0.001, movie.selection.length)
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.15))
                    Capsule().fill(Color.secondary).frame(width: max(0, geo.size.width * progress))
                }
                .frame(height: scrubbing ? 10 : 7)
                .frame(height: 42)
                .overlay(alignment: .top) {
                    if scrubbing {
                        Text(elapsed.playbackLabel + " / " + movie.selection.length.playbackLabel)
                            .font(.caption.monospacedDigit()).padding(6).glassEffect().offset(y: -34)
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
                    if !scrubbing { wasPlaying = movie.playing; movie.pause(); scrubbing = true }
                    movie.seek(movie.selection.sourcePosition(fraction: drag.location.x / max(1, geo.size.width)))
                }.onEnded { _ in
                    scrubbing = false
                    if wasPlaying { movie.play() }
                })
                .accessibilityElement()
                .accessibilityLabel("Playback Position").accessibilityIdentifier(controlID + ".seek")
                .accessibilityValue(elapsed.playbackLabel + " / " + movie.selection.length.playbackLabel)
                .accessibilityAdjustableAction { direction in movie.seek(movie.position + (direction == .increment ? 1 : -1)) }
            }.frame(height: 42)
            Button { movie.toggleMuted() } label: {
                Image(systemName: movie.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .frame(width: 32, height: 44)
            }.accessibilityLabel(movie.muted ? "Unmute" : "Mute").accessibilityIdentifier(controlID + ".mute")
        }
        .font(.system(size: 18, weight: .medium)).buttonStyle(.plain)
        .padding(.horizontal, 9).frame(height: 48).glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 28)
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { note in
            if let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
               AVAudioSession.InterruptionType(rawValue: raw) == .began {
                wasPlaying = false
                movie.pause()
            }
        }
    }
}

struct MovieEditor: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    let item: Photo
    private let initial: MovieSelection
    @State private var range: MovieSelection
    @State private var movie = MoviePlayer()
    @State private var exporting = false
    @State private var request: UUID?
    @State private var error: String?
    @State private var confirmRevert = false
    @State private var editingTime: MovieSelection.Boundary?

    init(item: Photo) {
        self.item = item
        let saved = MovieSelection(duration: item.duration, start: item.trimmedStart, end: item.trimmedEnd)
        initial = saved
        _range = State(initialValue: saved)
    }

    private var source: URL { library.mediaURL(item, original: true) }
    private var canSave: Bool { range.duration > 0 && range != initial && !exporting }
    private var playable: Bool { range.length > 0 }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                PlayerSurface(player: movie.player)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.black)
                MovieControls(movie: movie, controlID: "trim").disabled(!playable)
                controls.padding(.horizontal, 20).padding(.bottom, 10)
            }
            .navigationTitle("Trim Video").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }.accessibilityIdentifier("trim.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        if range.isOriginal { confirmRevert = true }
                        else { request = UUID() }
                    }
                    .accessibilityIdentifier("trim.save")
                    .disabled(!canSave)
                }
            }
            .disabled(exporting)
            .overlay {
                if exporting {
                    VStack(spacing: 12) {
                        ProgressView("Saving…")
                        Button("Cancel Export", role: .cancel) { request = nil }
                            .accessibilityIdentifier("trim.cancel-export")
                    }.padding(20).glassEffect(.regular, in: .rect(cornerRadius: 20))
                }
            }
            .onAppear {
                movie.open(source, duration: range.duration, autoplay: false)
                movie.select(range, at: range.start)
            }
            .onChange(of: phase) { _, next in if next != .active { movie.pause() } }
            .onDisappear { movie.stop() }
            .task(id: request) {
                guard let ticket = request else { return }
                await trim(ticket)
            }
            .sheet(item: $editingTime) { edge in
                MovieTimeSheet(selection: range, boundary: edge, current: time(edge == .start ? range.start : range.end)) { seconds in
                    if edge == .start { moveStart(seconds) } else { moveEnd(seconds) }
                }
            }
            .confirmationDialog("Revert to original video?", isPresented: $confirmRevert) {
                Button("Revert to Original", role: .destructive) { revert() }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Couldn’t Save Video", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(error ?? "") }
        }
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(exporting)
    }

    private var controls: some View {
        VStack(spacing: 6) {
            MovieStrip(url: source, range: range, position: movie.position,
                       changeStart: moveStart, changeEnd: moveEnd) { position in
                movie.pause()
                movie.seek(position)
            }
            endpoint("Start", "trim.start", range.start, moveStart)
            endpoint("End", "trim.end", range.end, moveEnd)
            HStack(spacing: 12) {
                Button("Preview", systemImage: "play.fill") {
                    movie.preview()
                }.buttonStyle(.glass).accessibilityIdentifier("trim.preview")
                Spacer(minLength: 0)
                Text(time(range.length)).font(.subheadline.monospacedDigit())
                    .accessibilityLabel("Selected duration").accessibilityValue(time(range.length))
                    .accessibilityIdentifier("trim.duration")
                Spacer(minLength: 0)
                if item.trimmedFile != nil {
                    Button("Revert", role: .destructive) { movie.pause(); confirmRevert = true }
                        .accessibilityIdentifier("trim.revert")
                } else {
                    Button("Reset") { range = initial; movie.select(range, at: range.start) }
                        .disabled(range == initial).accessibilityIdentifier("trim.reset")
                }
            }
        }
        .disabled(!playable)
    }

    private func time(_ seconds: Double) -> String {
        let tenths = Int((seconds * 10).rounded())
        return Double(tenths / 10).playbackLabel + "." + String(tenths % 10)
    }

    private func endpoint(_ name: String, _ id: String, _ timeValue: Double,
                          _ change: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 10) {
            Text(name).frame(width: 40, alignment: .leading)
            Slider(value: Binding(get: { timeValue }, set: change), in: 0...max(0.001, range.duration))
                .tint(.yellow).accessibilityLabel(name + " Time")
                .accessibilityValue(time(timeValue)).accessibilityIdentifier(id)
            Button {
                movie.pause()
                editingTime = id == "trim.start" ? .start : .end
            } label: {
                Text(time(timeValue)).monospacedDigit().foregroundStyle(.yellow)
                    .frame(minWidth: 58, minHeight: 40, alignment: .trailing).contentShape(Rectangle())
            }
            .accessibilityLabel("Set " + name + " Time").accessibilityValue(time(timeValue))
            .accessibilityIdentifier(id + ".edit")
        }.font(.subheadline)
    }

    private func moveStart(_ value: Double) {
        range.moveStart(to: value)
        movie.select(range, at: range.start)
    }

    private func moveEnd(_ value: Double) {
        range.moveEnd(to: value)
        movie.select(range, at: max(range.start, range.end - 0.035))
    }

    private func revert() {
        guard let current = library.photo(item.id), current.deletedAt == nil, current.trimmedFile == item.trimmedFile,
              library.update([item.id], { photo in
                  photo.trimmedFile = nil
                  photo.trimmedDuration = nil
                  photo.trimmedStart = nil
                  photo.trimmedEnd = nil
              }) else {
            error = MediaError.cannotSave.localizedDescription
            return
        }
        if let old = current.trimmedFile { library.removeUnused(old) }
        dismiss()
    }

    private func trim(_ ticket: UUID) async {
        guard request == ticket, canSave else { return }
        movie.pause()
        exporting = true
        defer { exporting = false }
        let selection = range
        let asset = AVURLAsset(url: source)
        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            error = MediaError.failedToExport.localizedDescription
            return
        }
        let target = library.root.appendingPathComponent(UUID().uuidString + ".mov")
        export.timeRange = CMTimeRange(start: CMTime(seconds: selection.start, preferredTimescale: 600),
                                       end: CMTime(seconds: selection.end, preferredTimescale: 600))
        do {
            try Task.checkCancellation()
            try await export.export(to: target, as: .mov)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: target.path)
            let output = AVURLAsset(url: target)
            let length = try await output.load(.duration).seconds
            guard let track = try await output.loadTracks(withMediaType: .video).first else { throw MediaError.unreadable }
            let frameDuration = try? await track.load(.minFrameDuration).seconds
            guard selection.acceptsExport(duration: length, frameDuration: frameDuration) else {
                throw MediaError.failedToExport
            }
            if !(try await asset.loadTracks(withMediaType: .audio)).isEmpty,
               (try await output.loadTracks(withMediaType: .audio)).isEmpty { throw MediaError.failedToExport }
            try Task.checkCancellation()
            guard request == ticket else { throw CancellationError() }
            guard let current = library.photo(item.id), current.deletedAt == nil,
                  current.trimmedFile == item.trimmedFile else { throw MediaError.unavailable }
            guard library.update([item.id], { photo in
                photo.trimmedFile = target.lastPathComponent
                photo.trimmedDuration = length
                photo.trimmedStart = selection.start
                photo.trimmedEnd = selection.end
            }) else { throw MediaError.cannotSave }
            if let old = current.trimmedFile { library.removeUnused(old) }
            dismiss()
        } catch {
            library.removeUnused(target.lastPathComponent)
            if !Task.isCancelled && request == ticket { self.error = error.localizedDescription }
        }
    }
}
