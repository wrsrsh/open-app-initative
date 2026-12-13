import SwiftUI
import AVFoundation

@MainActor @Observable
final class MoviePlayer {
    let player = AVPlayer()
    private var observer: Any?
    private var status: NSKeyValueObservation?
    private var generation = UUID()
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
                guard let self, self.generation == session else { return }
                // AVPlayer pauses automatically when an audio route disappears.
                self.playing = self.player.timeControlStatus != .paused
            }
        }
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.generation == session else { return }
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
        if from != position { seek(from) }
        player.playImmediately(atRate: rate)
        playing = true
    }

    func pause() { player.pause(); playing = false }

    func seek(_ value: Double) {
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
    @State private var wasPlaying = false
    @State private var scrubbing = false
    var body: some View {
        HStack(spacing: 8) {
            Button {
                if movie.playing { movie.pause() } else { movie.play() }
            } label: {
                Image(systemName: movie.playing ? "pause.fill" : "play.fill").frame(width: 32, height: 44)
            }
            .accessibilityLabel(movie.playing ? "Pause" : "Play").accessibilityIdentifier("movie.play")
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
                .accessibilityLabel("Playback Position").accessibilityIdentifier("movie.seek")
                .accessibilityValue(elapsed.playbackLabel + " / " + movie.selection.length.playbackLabel)
                .accessibilityAdjustableAction { direction in movie.seek(movie.position + (direction == .increment ? 1 : -1)) }
            }.frame(height: 42)
            Button { movie.toggleMuted() } label: {
                Image(systemName: movie.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .frame(width: 32, height: 44)
            }.accessibilityLabel(movie.muted ? "Unmute" : "Mute").accessibilityIdentifier("movie.mute")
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
    let item: Photo
    @State private var movie = MoviePlayer()
    @State private var start = 0.0
    @State private var end = 0.0
    @State private var saving = false
    @State private var error: String?
    @State private var confirmRevert = false
    private var minimum: Double { min(0.1, item.duration / 5) }
    var body: some View {
        NavigationStack {
            VStack {
                PlayerSurface(player: movie.player)
                MovieControls(movie: movie)
                VStack(spacing: 10) {
                    HStack {
                        Text("Start \(start.playbackLabel)")
                        Spacer()
                        Text((end - start).playbackLabel).foregroundStyle(.secondary)
                        Spacer()
                        Text("End \(end.playbackLabel)")
                    }
                    .font(.subheadline.monospacedDigit())
                    Slider(value: Binding(get: { start }, set: {
                        movie.pause()
                        start = min($0, end - minimum)
                        movie.seek(start)
                    }), in: 0...item.duration).accessibilityLabel("Start Time")
                    Slider(value: Binding(get: { end }, set: {
                        movie.pause()
                        end = max($0, start + minimum)
                        movie.seek(max(start, end - 0.05))
                    }), in: 0...item.duration).accessibilityLabel("End Time")
                    HStack {
                        Button("Preview", systemImage: "play.fill") {
                            movie.seek(start)
                            movie.play()
                        }.buttonStyle(.glass)
                        Spacer()
                        if item.trimmedFile != nil {
                            Button("Revert", role: .destructive) { confirmRevert = true }
                        }
                    }
                }.padding(24).tint(.yellow)
            }
            .navigationTitle("Trim Video").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { Task { await trim() } }
                        .disabled(start <= 0 && end >= item.duration)
                }
            }
            .disabled(saving)
            .overlay { if saving { ProgressView("Saving…").padding().glassEffect() } }
            .onAppear {
                end = item.duration
                movie.open(library.mediaURL(item, original: true), duration: item.duration, autoplay: false)
            }
            .onChange(of: movie.position) { _, position in if position >= end { movie.pause() } }
            .onDisappear { movie.stop() }
            .confirmationDialog("Revert to original video?", isPresented: $confirmRevert) {
                Button("Revert to Original", role: .destructive) {
                    if library.update([item.id], { $0.trimmedFile = nil; $0.trimmedDuration = nil }) {
                        if let old = item.trimmedFile { library.removeUnused(old) }
                        dismiss()
                    }
                }
            }
            .alert("Couldn’t Save Video", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(error ?? "") }
        }
    }

    private func trim() async {
        movie.pause()
        saving = true
        defer { saving = false }
        let asset = AVURLAsset(url: library.mediaURL(item, original: true))
        guard let export = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality) else {
            error = MediaError.failedToExport.localizedDescription
            return
        }
        let target = library.root.appendingPathComponent(UUID().uuidString + ".mov")
        export.timeRange = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                       end: CMTime(seconds: end, preferredTimescale: 600))
        do {
            try await export.export(to: target, as: .mov)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: target.path)
            if library.update([item.id], { $0.trimmedFile = target.lastPathComponent; $0.trimmedDuration = end - start }) {
                if let old = item.trimmedFile { library.removeUnused(old) }
                dismiss()
            } else { library.removeUnused(target.lastPathComponent) }
        } catch {
            library.removeUnused(target.lastPathComponent)
            self.error = error.localizedDescription
        }
    }
}
