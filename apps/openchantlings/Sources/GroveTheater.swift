import SwiftUI
import AVFoundation

/// A separate player previews the encoded file. A preview cannot resume the
/// live synth or touch the recording engine.
private struct GroveProjection: UIViewRepresentable {
    let player: AVPlayer
    final class Screen: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var projection: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    func makeUIView(context: Context) -> Screen {
        let screen = Screen()
        screen.projection.videoGravity = .resizeAspect
        return screen
    }
    func updateUIView(_ view: Screen, context: Context) { view.projection.player = player }
    static func dismantleUIView(_ view: Screen, coordinator: ()) { view.projection.player = nil }
}

struct GroveTheater: View {
    let take: Performance
    let quieterMotion: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    @State private var audible: Bool
    @State private var closeUp = false
    @State private var movie: GroveMovie?
    @State private var progress = 0.0
    @State private var status = ""
    @State private var failure: String?
    @State private var work: Task<Void, Never>?
    @State private var ticket = UUID()
    @State private var player = AVPlayer()
    @State private var playing = false
    @State private var position = 0.0
    @State private var seeking = false

    init(take: Performance, quieterMotion: Bool, muted: Bool) {
        self.take = take
        self.quieterMotion = quieterMotion
        _audible = State(initialValue: !muted)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                if let movie {
                    review(movie)
                } else {
                    poster
                    if work != nil { processing } else { settings }
                }
            }
            .frame(maxWidth: 540)
            .padding(.horizontal, 18).padding(.bottom, 12)
            .navigationTitle(take.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { clear(); dismiss() }.accessibilityIdentifier("movie-close")
                }
            }
            .alert("Couldn’t make the movie", isPresented: Binding(
                get: { failure != nil }, set: { if !$0 { failure = nil } }
            )) {
                Button("OK",role:.cancel) { failure = nil }
            } message: { Text(failure ?? "") }
        }
        .presentationDragIndicator(.visible)
        .onChange(of: phase) { _, next in if next != .active { pause() } }
        .onDisappear { clear() }
    }

    private var poster: some View {
        let sample = take.events.first(where: { !$0.frame.silent }) ?? take.events.first
        let time = sample?.at ?? 0
        let notes = take.frame(at: time)
        let pose = GrovePose(energy:notes.gain, pitch:notes.pitch, vowel:notes.vowel, beat:take.pulse(at:time),
                             reduced:quieterMotion || systemReduced, clock:time)
        let zoom = closeUp
        return Canvas(opaque:true) { canvas, size in
            canvas.withCGContext { context in
                GroveRenderer.draw(pose,context:context,target:size,closeUp:zoom)
            }
        }
        .aspectRatio(9.0 / 16,contentMode:.fit)
        .clipShape(RoundedRectangle(cornerRadius:18))
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(zoom ? "Close-up of the performers" : "Full stage with all five performers")
        .accessibilityIdentifier("movie-poster")
    }

    private var settings: some View {
        VStack(spacing:14) {
            HStack(spacing:9) {
                option(closeUp ? "Close-up" : "Full stage", icon:closeUp ? "arrow.up.left.and.arrow.down.right" : "rectangle.inset.filled",
                       id:"movie-zoom") { closeUp.toggle() }
                option(audible ? "With audio" : "Silent", icon:audible ? "speaker.wave.2.fill" : "speaker.slash.fill",
                       id:"movie-audio") { audible.toggle() }
            }
            Text(audible ? "The voices and drum are synthesized from this take. Your microphone audio stays out of the movie."
                         : "This version contains only the animation.")
                .font(.footnote).foregroundStyle(.secondary)
                .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
            Button(action: render) {
                Label("Make Video",systemImage:"film").font(.headline).frame(maxWidth:.infinity).padding(.vertical,5)
            }
            .buttonStyle(.borderedProminent).accessibilityIdentifier("movie-render")
        }.layoutPriority(1)
    }

    private func option(_ name: String, icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Label(name, systemImage:icon)
                .font(.subheadline.weight(.medium))
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(maxWidth:.infinity,minHeight:34)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(name).accessibilityIdentifier(id)
    }

    private var processing: some View {
        VStack(spacing:13) {
            Text(status).font(.headline).accessibilityIdentifier("movie-status")
            ProgressView(value:progress)
            Button("Cancel rendering") { clear() }.accessibilityIdentifier("movie-cancel")
        }.padding().layoutPriority(1)
    }

    @ViewBuilder private func review(_ movie: GroveMovie) -> some View {
        GroveProjection(player:player)
            .aspectRatio(9.0/16,contentMode:.fit)
            .background(.black,in:RoundedRectangle(cornerRadius:18))
            .clipShape(RoundedRectangle(cornerRadius:18))
            .accessibilityLabel("Video preview")
            .task(id: movie.url) { await watch(movie) }
        VStack(spacing:12) {
            HStack(spacing:9) {
                Button { playing ? pause() : play(movie) } label: {
                    Image(systemName:playing ? "pause.fill" : "play.fill")
                        .frame(width:44,height:44).contentShape(Rectangle())
                }
                .accessibilityLabel(playing ? "Pause" : "Play")
                .accessibilityIdentifier("movie-play")
                Slider(value:$position,in:0...movie.duration) { changing in
                    seeking = changing
                    pause()
                    if !changing {
                        player.seek(to: CMTime(seconds:position,preferredTimescale:600),
                                    toleranceBefore:.zero,toleranceAfter:.zero)
                    }
                }
                .accessibilityLabel("Movie position").accessibilityIdentifier("movie-position")
                Text(verbatim:String(format:"%.1f / %.1f",position,movie.duration))
                    .font(.caption.monospacedDigit()).accessibilityIdentifier("movie-time")
            }
            let size = "\(Int(movie.size.width)) × \(Int(movie.size.height))"
            Text(verbatim:"MP4 · \(size) · \(movie.audible ? "With audio" : "Silent")")
                .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                .accessibilityIdentifier("movie-report")
            ShareLink(item:movie.url) {
                Label("Share Video",systemImage:"square.and.arrow.up")
                    .font(.headline).frame(maxWidth:.infinity).padding(.vertical,5)
            }
            .buttonStyle(.borderedProminent).accessibilityIdentifier("movie-share")
            .simultaneousGesture(TapGesture().onEnded { pause() })
            Button("Change options") { clear() }.accessibilityIdentifier("movie-options")
        }.layoutPriority(1)
    }

    private func watch(_ movie: GroveMovie) async {
        while !Task.isCancelled && self.movie?.url == movie.url {
            let seconds = player.currentTime().seconds
            if seconds.isFinite && !seeking { position = min(movie.duration,max(0,seconds)) }
            playing = player.timeControlStatus != .paused
            if player.currentItem?.status == .failed {
                clear()
                failure = "Couldn’t play the finished file. Please try again."
                return
            }
            do { try await Task.sleep(for:.milliseconds(90)) } catch { return }
        }
    }

    private func play(_ movie: GroveMovie) {
        if position >= movie.duration - 0.05 { player.seek(to:.zero) }
        player.play()
    }

    private func pause() {
        player.pause()
        playing = false
    }

    private func clear() {
        ticket = UUID()
        work?.cancel()
        work = nil
        pause()
        player.replaceCurrentItem(with:nil)
        movie?.discard()
        movie = nil
        position = 0
        seeking = false
    }

    private func render() {
        guard work == nil, let plan = GroveMoviePlan(take,reduced:systemReduced || quieterMotion,
                                                    closeUp:closeUp,withSound:audible) else { return }
        let request = UUID()
        ticket = request
        status = "Setting the stage"
        progress = 0
        let update: GroveMovieWriter.Progress = { label, value in
            guard ticket == request else { return }
            status = label
            progress = value
        }
        work = Task {
            defer { if ticket == request { work = nil } }
            do {
                let worker = Task.detached(priority:.userInitiated) {
                    try await GroveMovieWriter.make(plan,progress:update)
                }
                let result = try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
                guard ticket == request, !Task.isCancelled else { result.discard(); return }
                player.isMuted = !result.audible
                player.replaceCurrentItem(with:AVPlayerItem(url:result.url))
                movie = result
            } catch {
                if ticket == request && !Task.isCancelled { failure = error.localizedDescription }
            }
        }
    }
}
