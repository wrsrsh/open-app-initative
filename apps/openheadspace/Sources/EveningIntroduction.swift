import SwiftUI
import AVFoundation
import Combine
import UIKit

/// A short, optional film with its own playback state. Watching it does not earn meditation minutes.
@MainActor
private final class IntroductionVideo: ObservableObject {
    let player = AVPlayer()
    lazy var layer = AVPlayerLayer(player: player)
    @Published private(set) var position = 0.0
    @Published private(set) var duration = 10.0
    @Published private(set) var ready = false
    @Published private(set) var failed = false
    @Published private(set) var playing = false
    @Published private(set) var ended = false
    private var activeSession = false
    private var playingBeforeScrub = false
    private var dragging = false

    func load() async {
        guard let url = Bundle.main.url(forResource: "EveningIntro", withExtension: "mp4") else {
            failed = true
            return
        }
        layer.videoGravity = .resizeAspect
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        player.actionAtItemEnd = .pause
        play()
        let start = ProcessInfo.processInfo.systemUptime
        while !Task.isCancelled, let item = player.currentItem {
            if item.status == .failed || player.status == .failed ||
                (!ready && ProcessInfo.processInfo.systemUptime - start > 10) {
                failed = true
                pause()
                return
            }
            if !ready, layer.isReadyForDisplay, item.status == .readyToPlay {
                ready = true
                let length = item.duration.seconds
                if length.isFinite, length > 0 { duration = length }
            }
            let seconds = player.currentTime().seconds
            if ready, !dragging, seconds.isFinite {
                position = min(duration, max(0, seconds))
                if seconds >= duration - 0.035, player.rate == 0 {
                    ended = true
                    playing = false
                }
            }
            do { try await Task.sleep(for: .milliseconds(90)) }
            catch { return }
        }
    }

    func play() {
        guard !failed else { return }
        if ended { seek(0) }
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playback, mode: .moviePlayback)
            try audio.setActive(true)
            player.isMuted = false
            activeSession = true
        } catch {
            // The guide remains usable silently, including the caption and transcript options.
            player.isMuted = true
        }
        player.play()
        playing = true
    }

    func pause() {
        player.pause()
        playing = false
        playingBeforeScrub = false
    }

    func finish() {
        pause()
        player.replaceCurrentItem(with: nil)
        if activeSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            activeSession = false
        }
    }

    func seek(_ seconds: Double) {
        let time = min(duration, max(0, seconds))
        ended = false
        position = time
        player.seek(to: CMTime(seconds: time, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func scrub(_ active: Bool) {
        dragging = active
        if active {
            playingBeforeScrub = playing
            player.pause()
        } else if playingBeforeScrub {
            playingBeforeScrub = false
            play()
        }
    }

    var caption: String? {
        switch position {
        case 0.65..<2.75: "As your day comes to a close,"
        case 2.75..<5.60: "find a comfortable place to rest."
        case 6.2..<9.1: "You can let your eyes close if you like."
        default: nil
        }
    }
}

private final class IntroCanvas: UIView {
    var movie: AVPlayerLayer? {
        didSet {
            oldValue?.removeFromSuperlayer()
            if let movie { layer.addSublayer(movie) }
            setNeedsLayout()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        movie?.frame = bounds
        CATransaction.commit()
    }
}

private struct IntroPicture: UIViewRepresentable {
    let layer: AVPlayerLayer

    func makeUIView(context: Context) -> IntroCanvas {
        let view = IntroCanvas()
        view.movie = layer
        view.backgroundColor = .black
        view.isUserInteractionEnabled = false
        return view
    }
    func updateUIView(_ view: IntroCanvas, context: Context) {}
    static func dismantleUIView(_ view: IntroCanvas, coordinator: ()) { view.movie = nil }
}

struct EveningIntroduction: View {
    let startPractice: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @StateObject private var movie = IntroductionVideo()
    @State private var captions = UIAccessibility.isClosedCaptioningEnabled
    @State private var controls = false
    @State private var transcript = false

    private var showControls: Bool { controls || voiceOver || !movie.playing || movie.ended || movie.failed }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if movie.failed {
                VStack(spacing: 15) {
                    Image(systemName: "moon.stars.fill").font(.system(size: 46)).foregroundStyle(.orange)
                    Text("Read the introduction").font(.display(24))
                    Text(Self.words).font(.body).multilineTextAlignment(.center).lineSpacing(5)
                }.padding(.horizontal, 32)
            } else {
                IntroPicture(layer: movie.layer)
                    .aspectRatio(9/16, contentMode: .fit)
                    .overlay(alignment: .bottomLeading) {
                        if movie.ready && !showControls {
                            HStack(spacing: 10) {
                                Circle().fill(.orange).frame(width: 32, height: 32)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Lily").font(.display(23))
                                    Text("Sleep guide").font(.display(16, weight: .medium))
                                }
                            }
                            .shadow(color: .black.opacity(0.8), radius: 5)
                            .padding(.leading, 23).padding(.bottom, captions || movie.player.isMuted ? 116 : 72)
                            .accessibilityHidden(true)
                        }
                    }
                    .overlay {
                        Button { controls.toggle() } label: {
                            Rectangle().fill(Color.clear).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                            .accessibilityLabel(showControls ? "Lily, animated sleep guide. Hide video controls." : "Lily, animated sleep guide. Show video controls.")
                            .accessibilityIdentifier(movie.ready ? "intro-movie" : "intro-loading")
                    }
                if !movie.ready { ProgressView().tint(.white).allowsHitTesting(false) }
                if (captions || movie.player.isMuted), let text = movie.caption {
                    VStack {
                        Spacer()
                        Text(text).font(.headline).lineSpacing(3).multilineTextAlignment(.center)
                            .padding(9).background(.black.opacity(0.80), in: .rect(cornerRadius: 9))
                            .padding(.horizontal, 20).accessibilityIdentifier("intro-caption")
                    }.padding(.bottom, showControls ? 205 : 54).allowsHitTesting(false)
                }
            }
            if showControls {
                VStack(spacing: 0) {
                    HStack(spacing: 16) {
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").frame(width: 48, height: 48)
                        }.accessibilityLabel("Close introduction").accessibilityIdentifier("intro-close")
                        Spacer()
                        Button {
                            movie.pause()
                            transcript = true
                        } label: {
                            Image(systemName: "text.alignleft").frame(width: 44, height: 44)
                        }.accessibilityLabel("Transcript").accessibilityIdentifier("intro-transcript")
                        if !movie.failed {
                            Button { captions.toggle() } label: {
                                Image(systemName: captions ? "captions.bubble.fill" : "captions.bubble")
                                    .frame(width: 44, height: 44)
                            }.accessibilityLabel("Captions").accessibilityValue(captions ? "On" : "Off")
                                .accessibilityIdentifier("intro-captions")
                        }
                    }.padding(.horizontal, 14).background(.black.opacity(0.55))
                    Spacer()
                    if !movie.failed {
                        Button {
                            if movie.playing { movie.pause() }
                            else { movie.play(); controls = false }
                        } label: {
                            Image(systemName: movie.ended ? "arrow.counterclockwise" : movie.playing ? "pause.fill" : "play.fill")
                                .font(.title).frame(width: 70, height: 70).background(.black.opacity(0.54), in: Circle())
                        }
                        .accessibilityLabel(movie.ended ? "Replay" : movie.playing ? "Pause" : "Play")
                        .accessibilityIdentifier("intro-toggle").disabled(!movie.ready)
                    }
                    Spacer()
                    VStack(spacing: 12) {
                        if movie.ready && !movie.failed {
                            HStack {
                                Text(Self.clock(movie.position)).monospacedDigit()
                                Slider(value: Binding(get: { movie.position }, set: movie.seek),
                                       in: 0...movie.duration, onEditingChanged: movie.scrub)
                                    .tint(.white).accessibilityLabel("Video position")
                                    .accessibilityIdentifier("intro-progress")
                                Text(Self.clock(movie.duration)).monospacedDigit()
                            }.font(.caption)
                        }
                        Button("Start the practice") { movie.finish(); startPractice() }
                            .font(.display(16)).frame(maxWidth: .infinity, minHeight: 50)
                            .background(Color.action, in: Capsule()).accessibilityIdentifier("intro-practice")
                    }.padding(20).background(.black.opacity(0.66))
                }.buttonStyle(.plain)
            }
        }
        .foregroundStyle(.white)
        .statusBarHidden()
        .accessibilityAction(.escape) { dismiss() }
        .task { await movie.load() }
        .onDisappear { movie.finish() }
        .onChange(of: phase) { _, next in if next != .active { movie.pause() } }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { notice in
            if notice.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
                movie.pause()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { notice in
            if notice.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                movie.pause()
            }
        }
        .sheet(isPresented: $transcript) {
            NavigationStack {
                ScrollView {
                    Text(Self.words).font(.title3).lineSpacing(7).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(24).accessibilityIdentifier("intro-words")
                }
                .navigationTitle("Transcript")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { transcript = false }.accessibilityIdentifier("intro-read")
                    }
                }
            }.presentationDetents([.medium, .large])
        }
    }

    private static let words = "As your day comes to a close, find a comfortable place to rest.\n\nYou can let your eyes close if you like."
    private static func clock(_ time: Double) -> String {
        String(format: "%d:%02d", Int(time)/60, Int(time)%60)
    }
}

struct GuideWelcomeCard: View {
    let compact: Bool
    let preview: () -> Void

    private var portrait: some View {
        ZStack {
            Color(hex: 0x039ef1)
            Image(systemName: "moon.fill").foregroundStyle(.yellow)
                .font(.system(size: compact ? 20 : 46)).rotationEffect(.degrees(-24))
                .offset(x: compact ? 25 : 93, y: compact ? -17 : -55)
            Image(systemName: "sparkles").foregroundStyle(.white)
                .font(.system(size: compact ? 14 : 32))
                .offset(x: compact ? -27 : -101, y: compact ? 18 : 34)
            if let poster = UIImage(named: "EveningPoster.jpg") {
                Image(uiImage: poster).resizable().scaledToFill()
                    .frame(width: compact ? 62 : 166, height: compact ? 62 : 166)
                    .clipShape(RoundedRectangle(cornerRadius: compact ? 5 : 16)
                        .inset(by: compact ? 7 : 21).rotation(.degrees(45)))
            } else {
                Image(systemName: "moon.stars.fill").font(.largeTitle).foregroundStyle(.yellow)
            }
        }.accessibilityHidden(true)
    }

    var body: some View {
        Button(action: preview) {
            if compact {
                HStack(spacing: 13) {
                    portrait.frame(width: 86, height: 68).clipShape(.rect(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 6) {
                        Text("A word from Lily").font(.display(16))
                        Text("Replay introduction").font(.display(14, weight: .regular))
                    }
                    Spacer()
                    Image(systemName: "play.circle").foregroundStyle(Color.action)
                }.padding(13).background(Color.milk, in: .rect(cornerRadius: 14))
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    portrait.frame(height: 192)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "play.fill").font(.title2).foregroundStyle(.white)
                                .frame(width: 56, height: 56).background(Color.action, in: Circle())
                                .offset(x: -18, y: 25)
                        }
                    VStack(alignment: .leading, spacing: 9) {
                        Text("A word from Lily").font(.display(19))
                        Label("Video  •  10 sec", systemImage: "video").font(.display(14, weight: .regular))
                        Text("Meet your guide for the evening.").font(.display(15, weight: .regular))
                    }.padding(20)
                }.background(Color.milk).clipShape(.rect(cornerRadius: 18))
            }
        }.buttonStyle(.plain).multilineTextAlignment(.leading)
            .accessibilityIdentifier("program-meet-guide")
    }
}
