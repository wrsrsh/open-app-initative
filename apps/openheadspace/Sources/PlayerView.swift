import SwiftUI

struct MiniPlayer: View {
    @EnvironmentObject private var store: PracticeStore
    @ObservedObject var player: PracticePlayer

    var body: some View {
        if let item = player.item, !player.finished {
            HStack(spacing: 6) {
                Button { store.showingPlayer = true } label: {
                    HStack(spacing: 12) {
                        Artwork(item.art).frame(width: 44, height: 44).clipShape(.rect(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title).font(.display(15)).lineLimit(1)
                            Text("\(PracticePlayer.clock(player.duration - player.position)) left").font(.display(13, weight: .regular))
                                .foregroundStyle(.secondary).monospacedDigit()
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("mini-expand")
                SymbolButton(player.playing ? "pause.fill" : "play.fill", player.playing ? "Pause" : "Play",
                             dark: item.dark, filled: false) { player.toggle() }.accessibilityIdentifier("mini-toggle")
                SymbolButton("xmark", "Close player", dark: item.dark, filled: false) { player.stop() }
                    .accessibilityIdentifier("mini-close")
            }
            .foregroundStyle(item.dark ? Color.white : .ink)
            .padding(.leading, 16).padding(.trailing, 9).padding(.vertical, 10)
            .background(item.dark ? Color.indigoCard : .milk)
            .overlay(alignment: .top) {
                ProgressView(value: player.position, total: max(1, player.duration)).tint(.action)
                    .progressViewStyle(.linear).scaleEffect(x: 1, y: 0.6)
            }
        }
    }
}

private enum PlayerSheet: String, Identifiable {
    case sound, timer, transcript, guide, duration, info, settings
    var id: String { rawValue }
}

struct PlayerView: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject var player: PracticePlayer
    @State private var presented: PlayerSheet?
    @State private var dragPosition: Double?
    @State private var requestStop = false
    @State private var hideOverlays = false
    @State private var careIntro = false
    @State private var restartAfterIntro = false
    private var dark: Bool { player.item?.dark ?? false }
    private var foreground: Color { dark ? .white : .ink }
    private var background: Color { dark ? .midnight : .white }
    private var progress: Double { dragPosition ?? player.position }

    var body: some View {
        Group {
            if let item = player.item {
                if player.finished {
                    FinishedView(player: player, item: item)
                } else {
                    Group {
                    if !item.dark && [.meditation, .breathing, .animation, .podcast].contains(item.kind) {
                        stage(item)
                    } else {
                    VStack(spacing: 0) {
                        HStack(spacing: 1) {
                            SymbolButton("chevron.down", "Minimize player", dark: dark, filled: false) {
                                store.showingPlayer = false
                            }.accessibilityIdentifier("player-minimize")
                            Spacer()
                            let saved = store.journal.favorites.contains(item.id)
                            SymbolButton(saved ? "heart.fill" : "heart", saved ? "Remove from Favorites" : "Add to Favorites",
                                         dark: dark, filled: false) { store.journal.toggleFavorite(item.id) }
                            SymbolButton("xmark", "End session", dark: dark, filled: false) { requestStop = true }
                                .accessibilityIdentifier("player-end")
                        }.padding(.horizontal, 13).padding(.vertical, 6)
                        ViewThatFits(in: .vertical) {
                            playback(item, compact: false)
                            ScrollView { playback(item, compact: true) }
                        }
                    }
                    }
                    }
                    .foregroundStyle(foreground)
                    .sensoryFeedback(.impact(weight: .light), trigger: player.caption) { _, caption in
                        store.journal.useHaptics && store.journal.captions && caption != nil
                    }
                    .background(background.ignoresSafeArea())
                    .environment(\.colorScheme, dark ? .dark : .light)
                    .sheet(isPresented: $careIntro, onDismiss: {
                        if restartAfterIntro && !player.playing && !player.finished { player.toggle() }
                        restartAfterIntro = false
                    }) {
                        CareIntroduction(action: "View the sample journey") {
                            restartAfterIntro = false
                            careIntro = false
                            store.showingPlayer = false
                            store.choose(.care)
                        }
                    }
                    .sheet(item: $presented) { selection in
                        switch selection {
                        case .sound:
                            AudioOptions(player: player, dark: dark)
                        case .timer:
                            TimerPicker(player: player, dark: dark)
                        case .transcript:
                            TranscriptView(practice: item, dark: dark)
                        case .guide:
                            PlayerGuidePicker(player: player)
                        case .duration:
                            LengthPicker(values: item.minutes, selected: Binding(get: { Int(player.duration / 60) }, set: { value in
                                if player.duration != Double(value * 60) {
                                    player.changeLength(minutes: value)
                                    store.journal.lastMinutes[item.id] = value
                                }
                            }))
                        case .info:
                            PlayerInfo(item: item)
                        case .settings:
                            PlayerSettings(player: player, item: item)
                        }
                    }
                    .confirmationDialog("End this session?", isPresented: $requestStop, titleVisibility: .visible) {
                        Button("End session", role: .destructive) {
                            store.showingPlayer = false
                            player.stop()
                        }
                        Button("Keep listening", role: .cancel) {}
                    } message: { Text("You can pick up where you left off from Today.") }
                }
            } else {
                Color.clear.onAppear { store.showingPlayer = false }
            }
        }.interactiveDismissDisabled()
    }

    private func stage(_ item: Practice) -> some View {
        let video = item.kind == .animation
        let breathing = item.kind == .breathing
        let showSkips = video || breathing || item.kind == .podcast
        let fg = (video || breathing) ? Color.white : Color.ink
        let guiding = GuideChoice(guided: player.guided, alternate: player.alternate)
        let period = item.id == "reset" ? max(1, player.duration / 5) : 8
        let inhaling = player.position.truncatingRemainder(dividingBy: period) < period / 2
        let breaths = max(0, Int(ceil((player.duration - player.position) / period)) - (inhaling ? 0 : 1))
        let phase = reduceMotion ? 0 : -cos(player.position / period * .pi * 2)
        return ZStack {
            Group {
                if breathing {
                    SkyArt(.breathingFlower, phase: phase)
                        .overlay(Color.black.opacity(hideOverlays ? 0 : 0.55).allowsHitTesting(false))
                }
                else if video {
                    MorningFilm(player: player, item: item)
                        .overlay(Color.black.opacity(hideOverlays ? 0.09 : 0.47).allowsHitTesting(false))
                } else { SkyArt(.meditation, phase: reduceMotion ? 0 : phase * 0.25) }
            }
            .ignoresSafeArea().contentShape(Rectangle())
            .onTapGesture { withAnimation(.easeInOut(duration: 0.16)) { hideOverlays.toggle() } }
            if !hideOverlays {
                VStack(spacing: 0) {
                    HStack {
                        SymbolButton("chevron.down", "Minimize player", dark: video || breathing, filled: false) {
                            store.showingPlayer = false
                        }.accessibilityIdentifier("player-minimize")
                        Spacer()
                        if video {
                            let boundary = max(0, player.duration - min(16, player.duration / 4))
                            let closing = player.position >= boundary
                            HStack(spacing: 3) {
                                Button { player.seek(0) } label: {
                                    Circle().fill(.white.opacity(closing ? 0.45 : 1))
                                        .frame(width: 10, height: 10).frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }.accessibilityLabel("Morning story").accessibilityIdentifier("story-first")
                                Button { player.seek(boundary) } label: {
                                    Circle().fill(.white.opacity(closing ? 1 : 0.45))
                                        .frame(width: 10, height: 10).frame(width: 44, height: 44)
                                        .contentShape(Rectangle())
                                }.accessibilityLabel("Closing thought").accessibilityIdentifier("story-last")
                            }.buttonStyle(.plain)
                            Spacer()
                        }
                        if breathing {
                            SymbolButton("heart.text.clipboard", "About the Care preview", dark: true, filled: false) {
                                restartAfterIntro = player.playing
                                player.pause()
                                careIntro = true
                            }.accessibilityIdentifier("breath-care-info")
                        }
                        SymbolButton("xmark", "End session", dark: video || breathing, filled: false) { requestStop = true }
                            .accessibilityIdentifier("player-end")
                    }.padding(.horizontal, 15).padding(.top, 9)
                    Text(video ? "Wake Up" : item.kind.rawValue).font(.display(16, weight: .regular)).padding(.top, 11)
                    Text(item.title).font(.display(31)).tracking(-0.7).lineLimit(2).minimumScaleFactor(0.72)
                        .padding(.top, 8).accessibilityIdentifier("player-title").padding(.horizontal, 24)
                    if breathing {
                        breathPrompt(inhaling: inhaling, count: breaths)
                    } else if !video {
                        HStack(spacing: 10) {
                            Button { presented = .guide } label: {
                                HStack(spacing: 6) {
                                    Artwork(guiding.art).frame(width: 37, height: 37).clipShape(Circle())
                                    Text(guiding.rawValue)
                                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                                }.padding(.leading, 3).padding(.trailing, 12).frame(minHeight: 43)
                                    .background(.white.opacity(0.68), in: Capsule())
                            }.accessibilityIdentifier("player-guide")
                            if item.minutes.count > 1 {
                                Button { presented = .duration } label: {
                                    HStack(spacing: 8) {
                                        Text("\(Int(player.duration / 60)) min")
                                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                                    }.padding(.horizontal, 17).frame(minHeight: 43)
                                        .background(.white.opacity(0.68), in: Capsule())
                                }.accessibilityIdentifier("player-duration")
                            }
                        }.font(.display(15, weight: .medium)).buttonStyle(.plain).padding(.top, 21)
                    }
                    Spacer(minLength: 12)
                }.foregroundStyle(fg).multilineTextAlignment(.center)
            }
            if hideOverlays && breathing {
                VStack {
                    breathPrompt(inhaling: inhaling, count: breaths)
                    Spacer()
                }.padding(.top, 57).allowsHitTesting(false)
            }
            if !hideOverlays || (!video && !breathing) {
                HStack(spacing: 31) {
                    if showSkips { skip(false) }
                    Button { player.toggle() } label: {
                        Image(systemName: player.playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle((video || breathing) ? Color.ink : .white)
                            .frame(width: 96, height: 96)
                            .background(fg, in: Circle())
                    }.buttonStyle(.plain).accessibilityLabel(player.playing ? "Pause" : "Play")
                        .accessibilityIdentifier("player-toggle")
                    if showSkips { skip(true) }
                }.foregroundStyle(fg).offset(y: breathing ? 40 : -12)
            }
            VStack(spacing: 0) {
                Spacer(minLength: 6)
                if let error = player.error {
                    Text(error).font(.display(16)).padding(12).background(.white, in: .rect(cornerRadius: 8))
                        .foregroundStyle(Color.ink).accessibilityIdentifier("player-error")
                } else if (store.journal.captions || video) && player.guided, let caption = player.caption {
                    Text(caption).font(.display(17)).foregroundStyle(.white)
                        .multilineTextAlignment(.center).padding(.vertical, 7).padding(.horizontal, 14)
                        .frame(maxWidth: .infinity).background(.black.opacity(0.4), in: .rect(cornerRadius: 7))
                        .accessibilityIdentifier("player-caption")
                }
                if !hideOverlays {
                    Slider(value: Binding(get: { progress }, set: { dragPosition = $0 }), in: 0...max(1, player.duration)) { editing in
                        if !editing, let dragPosition { player.seek(dragPosition); self.dragPosition = nil }
                    }
                    .tint(fg).accessibilityLabel("Session position").accessibilityIdentifier("player-slider")
                    .accessibilityValue(PracticePlayer.clock(progress))
                    .accessibilityAdjustableAction { direction in
                        player.seek(player.position + (direction == .increment ? 15 : -15))
                    }
                    HStack {
                        Text(PracticePlayer.clock(progress)).accessibilityIdentifier("player-elapsed")
                        Spacer()
                        if let remaining = player.endTimer { Label(PracticePlayer.clock(remaining), systemImage: "timer") }
                        Spacer()
                        Text(PracticePlayer.clock(player.duration - progress))
                    }.font(.display(13, weight: .medium)).monospacedDigit()
                    HStack(spacing: 0) {
                        if breathing {
                            let saved = store.journal.favorites.contains(item.id)
                            Button {
                                store.journal.toggleFavorite(item.id)
                            } label: {
                                Image(systemName: saved ? "heart.fill" : "heart").frame(maxWidth: .infinity, minHeight: 48)
                            }
                            .accessibilityLabel(saved ? "Remove from Favorites" : "Add to Favorites")
                            .accessibilityIdentifier("breath-favorite")
                            .accessibilityAddTraits(saved ? .isSelected : [])
                        }
                        ShareLink(item: "\(item.title) • \(item.detail)\n\(item.about)\nOpenHeadspace") {
                            Image(systemName: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: 48)
                        }.accessibilityLabel("Share session")
                        Button { presented = .info } label: {
                            Image(systemName: "info.circle").frame(maxWidth: .infinity, minHeight: 48)
                        }.accessibilityLabel("Session information").accessibilityIdentifier("player-info")
                        AudioRouteButton(dark: video || breathing).frame(width: 40, height: 40).frame(maxWidth: .infinity)
                        Button { presented = .settings } label: {
                            Image(systemName: "gearshape").frame(maxWidth: .infinity, minHeight: 48)
                        }.accessibilityLabel("Playback settings").accessibilityIdentifier("player-settings")
                    }.buttonStyle(.plain).font(.system(size: 21, weight: .medium)).padding(.top, 14)
                }
            }.padding(.horizontal, 24).padding(.bottom, 7).foregroundStyle(fg)
        }.onChange(of: player.playing) { _, playing in
            if !playing { hideOverlays = false }
        }
    }

    private func breathPrompt(inhaling: Bool, count: Int) -> some View {
        VStack(spacing: 7) {
            Text(inhaling ? "Breathe in" : "Breathe out")
                .font(.display(hideOverlays ? 32 : 23)).accessibilityIdentifier("player-breath")
            Text(count == 1 ? "1 breath left" : "\(count) breaths left").font(.display(16, weight: .medium))
        }.padding(.top, 15)
    }

    private func playback(_ item: Practice, compact: Bool) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)
            let motion = reduceMotion ? 0 : player.position / 8
            if item.kind == .breathing {
                BreathGuide(position: player.position, animated: !reduceMotion)
                    .frame(height: compact ? 190 : 242)
            } else {
                Artwork(item.art, phase: motion)
                    .frame(height: compact ? 160 : 245)
                    .clipShape(.rect(cornerRadius: 20))
                    .padding(.horizontal, 20)
            }
            Spacer(minLength: 18)
            VStack(spacing: 8) {
                Text(item.title).font(.display(compact ? 24 : 28)).tracking(-0.8)
                    .accessibilityAddTraits(.isHeader).accessibilityIdentifier("player-title")
                Text(item.kind.rawValue + " • " + (player.guided ? "Guided" : player.bed.title))
                    .font(.display(15, weight: .regular)).foregroundStyle(.secondary)
                if let error = player.error {
                    Text(error).font(.display(15, weight: .medium)).foregroundStyle(dark ? .yellow : .red)
                } else if store.journal.captions && player.guided {
                    Text(player.caption ?? " ").font(.display(16, weight: .medium)).lineSpacing(3)
                        .frame(minHeight: 64).accessibilityIdentifier("player-caption")
                }
            }.multilineTextAlignment(.center).padding(.horizontal, 24)
            Spacer(minLength: 18)
            VStack(spacing: 0) {
                Slider(value: Binding(get: { progress }, set: { dragPosition = $0 }), in: 0...max(1, player.duration)) { editing in
                    if !editing, let dragPosition {
                        player.seek(dragPosition)
                        self.dragPosition = nil
                    }
                }
                .tint(dark ? .white : .ink).accessibilityLabel("Session position")
                .accessibilityIdentifier("player-slider")
                .accessibilityValue(PracticePlayer.clock(progress))
                .accessibilityAdjustableAction { direction in
                    player.seek(player.position + (direction == .increment ? 15 : -15))
                }
                HStack {
                    Text(PracticePlayer.clock(progress)).accessibilityIdentifier("player-elapsed")
                    Spacer()
                    if let remaining = player.endTimer {
                        Label(PracticePlayer.clock(remaining), systemImage: "timer")
                    }
                    Spacer()
                    Text("−" + PracticePlayer.clock(player.duration - progress))
                }.font(.display(13, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
            }.padding(.horizontal, 30)
            HStack(spacing: 37) {
                skip(false)
                Button { player.toggle() } label: {
                    Image(systemName: player.playing ? "pause.fill" : "play.fill")
                        .font(.system(size: 30, weight: .bold)).foregroundStyle(background)
                        .frame(width: 77, height: 77).background(foreground, in: Circle())
                }.buttonStyle(.plain).accessibilityLabel(player.playing ? "Pause" : "Play")
                    .accessibilityIdentifier("player-toggle")
                skip(true)
            }.padding(.vertical, compact ? 14 : 22)
            Spacer(minLength: 6)
            HStack(spacing: 0) {
                tool("slider.horizontal.3", "Sound", "player-sound") { presented = .sound }
                if item.kind.spoken {
                    tool(store.journal.captions ? "captions.bubble.fill" : "captions.bubble", "Captions", "player-captions") {
                        store.journal.captions.toggle()
                    }.accessibilityValue(store.journal.captions ? "On" : "Off")
                    tool("text.alignleft", "Transcript", "player-transcript") { presented = .transcript }
                }
                tool("timer", "Timer", "player-timer") { presented = .timer }
            }.padding(.horizontal, 21).padding(.bottom, 12)
        }
    }

    private func skip(_ forward: Bool) -> some View {
        Button { player.seek(player.position + (forward ? 15 : -15)) } label: {
            Image(systemName: forward ? "goforward.15" : "gobackward.15")
                .font(.system(size: 28, weight: .medium)).frame(width: 48, height: 48)
        }.buttonStyle(.plain).accessibilityLabel(forward ? "Forward 15 seconds" : "Back 15 seconds")
            .accessibilityIdentifier(forward ? "player-forward" : "player-back")
    }

    private func tool(_ symbol: String, _ text: String, _ id: String, _ tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            VStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 21)).frame(height: 24)
                Text(text).font(.display(12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.74)
            }.frame(maxWidth: .infinity, minHeight: 55).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
}

struct BreathGuide: View {
    let position: Double
    let animated: Bool

    var body: some View {
        let phase = position.truncatingRemainder(dividingBy: 8)
        let scale = animated ? 0.77 - 0.21 * cos(phase * .pi / 4) : 0.90
        ZStack {
            ForEach(0..<5) { layer in
                Circle().fill([Color(hex: 0xffeed2), .sunshine, Color(hex: 0xffbe25), .zest, Color(hex: 0xe85114)][layer])
                    .scaleEffect(scale * (1.0 - Double(layer) * 0.13))
            }
            Text(phase < 4 ? "Breathe in" : "Breathe out").font(.display(19))
                .foregroundStyle(.white).shadow(color: .black.opacity(0.15), radius: 2)
        }
    }
}

struct AudioOptions: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var player: PracticePlayer
    let dark: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Sound").font(.display(25))
                    Spacer()
                    SymbolButton("xmark", "Close sound options", dark: dark, filled: false) { dismiss() }
                        .accessibilityIdentifier("sound-close")
                }
                if player.item?.kind.spoken == true {
                    Toggle("Spoken guidance", isOn: Binding(get: { player.guided }, set: player.setGuide))
                        .font(.display(17, weight: .medium)).tint(.action).accessibilityIdentifier("sound-guidance")
                    Divider()
                }
                Text("Background volume").font(.display(16, weight: .medium))
                HStack {
                    Image(systemName: "speaker.fill")
                    Slider(value: Binding(get: { player.volume }, set: { value in
                        player.setVolume(value)
                    }), in: 0...1) { editing in
                        if !editing { store.journal.ambientVolume = player.volume }
                    }.accessibilityLabel("Background volume")
                    Image(systemName: "speaker.wave.3.fill")
                }
                if player.item?.kind.spoken == true {
                    Text("Soundscape").font(.display(18))
                    ForEach(Backing.allCases) { bed in
                        ChoiceRow(title: bed.title, selected: player.bed == bed, dark: dark) { player.changeBacking(bed) }
                    }
                }
            }.padding(24)
        }
        .foregroundStyle(dark ? Color.white : .ink).presentationDetents([.medium, .large])
        .presentationBackground(dark ? Color.midnight : .white)
        .presentationDragIndicator(.visible)
    }
}

struct TimerPicker: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var player: PracticePlayer
    let dark: Bool
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("Sleep timer").font(.display(23))
                Text("Playback pauses when your timer ends or stops when the session finishes.")
                    .font(.display(15, weight: .regular)).multilineTextAlignment(.center)
                ChoiceRow(title: "Off", selected: player.endTimer == nil, dark: dark) {
                    player.setTimer(minutes: nil)
                    dismiss()
                }
                ForEach([5, 10, 15, 30, 45], id: \.self) { value in
                    ChoiceRow(title: "\(value) min", selected: Int(ceil((player.endTimer ?? 0) / 60)) == value, dark: dark) {
                        player.setTimer(minutes: value)
                        dismiss()
                    }.accessibilityIdentifier("timer-" + String(value))
                }
            }.padding(24).padding(.top, 14)
        }
        .foregroundStyle(dark ? Color.white : .ink)
        .presentationBackground(dark ? Color.midnight : .white)
        .presentationDetents([.height(570), .large]).presentationDragIndicator(.visible)
    }
}

struct FinishedView: View {
    @EnvironmentObject private var store: PracticeStore
    @ObservedObject var player: PracticePlayer
    let item: Practice
    private var finished: Completion? {
        store.journal.sessions.first { $0.practiceID == item.id }
    }
    private var course: Pathway? {
        (Library.courses + Library.programs).first { $0.id == player.courseID }
    }
    private var reflection: String {
        if item.dark { return "The day can end here. Tomorrow can wait until the morning." }
        if item.kind == .breathing { return "There’s no need to keep count now. Let your next breath find its own pace." }
        if item.kind == .animation { return "A familiar room can look different when the light changes. What did you see today?" }
        return "A few minutes of quiet may feel different every day. Today you gave yourself time to notice."
    }

    var body: some View {
        VStack(spacing: 12) {
            ViewThatFits(in: .vertical) {
                panels
                ScrollView { panels }
            }
            if let course, store.journal.completed(course).count < course.sessions.count {
                PrimaryButton("Next session") { store.begin(store.journal.next(course), course: course) }
                    .accessibilityIdentifier("course-next")
            }
            HStack(spacing: 9) {
                let saved = store.journal.favorites.contains(item.id)
                SymbolButton(saved ? "heart.fill" : "heart", saved ? "Remove from Favorites" : "Add to Favorites") {
                    store.journal.toggleFavorite(item.id)
                }.accessibilityIdentifier("completion-favorite")
                ShareLink(item: "\(item.title) • \(item.detail)\n\(item.about)\nOpenHeadspace") {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(Color.ink).font(.system(size: 18, weight: .semibold))
                        .frame(width: 42, height: 42).background(.white, in: Circle())
                }.accessibilityLabel("Share this practice")
                PrimaryButton("I’m done") { close() }.accessibilityIdentifier("completion-done")
            }
        }.padding(24).foregroundStyle(Color.ink)
            .background {
                if item.dark { Artwork(.dream).overlay(Color.midnight.opacity(0.7)).ignoresSafeArea() }
                else {
                    SkyArt(.meditation)
                        .overlay(LinearGradient(colors: [.black.opacity(0.42), .black.opacity(0.56), .white.opacity(0.44)],
                                                startPoint: .init(x: 0.5, y: 0.52), endPoint: .bottom))
                        .ignoresSafeArea()
                }
            }
    }

    private var panels: some View {
        VStack(spacing: 12) {
            summary(symbol: store.journal.showStreak ? "diamond.fill" : "checkmark.circle.fill",
                    color: Color(hex: 0x00854e),
                    value: store.journal.showStreak ? "\(store.journal.streak) \(store.journal.streak == 1 ? "day" : "days")" : "Nicely done",
                    label: store.journal.showStreak ? "Run streak" : item.title)
                .accessibilityIdentifier("player-complete")
            let seconds = finished?.seconds ?? 0
            summary(symbol: "clock.fill", color: .action,
                    value: seconds < 60 ? "\(seconds)" : "\(seconds / 60)",
                    label: seconds < 60 ? "Seconds practiced" : "Minutes practiced")
            VStack(spacing: 10) {
                Image(systemName: "quote.opening").font(.system(size: 17, weight: .bold)).accessibilityHidden(true)
                Text(reflection).font(.display(19)).lineSpacing(2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "quote.closing").font(.system(size: 17, weight: .bold)).accessibilityHidden(true)
                Button("Check in") { close(); store.open(.checkIn) }.font(.display(15, weight: .medium))
                    .buttonStyle(.plain).underline().frame(minHeight: 36)
            }.padding(.vertical, 22).padding(.horizontal, 25).frame(maxWidth: .infinity)
                .background(Color.milk, in: .rect(cornerRadius: 23))
        }
    }

    private func summary(symbol: String, color: Color, value: String, label: String) -> some View {
        VStack(spacing: 7) {
            ZStack {
                Image(systemName: symbol).font(.system(size: 48, weight: .semibold))
                    .foregroundStyle(color).accessibilityHidden(true)
                Image(systemName: "sparkle").font(.system(size: 25, weight: .bold))
                    .foregroundStyle(Color.sunshine).offset(x: 18, y: -13).accessibilityHidden(true)
            }.frame(height: 61)
            Text(value).font(.display(38)).tracking(-1.3)
            Text(label).font(.display(15, weight: .regular))
        }.padding(.vertical, 22).frame(maxWidth: .infinity)
            .background(Color.milk, in: .rect(cornerRadius: 23))
            .accessibilityElement(children: .combine)
    }

    private func close() {
        store.showingPlayer = false
        player.stop()
    }
}
