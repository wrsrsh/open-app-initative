import SwiftUI
import AVFoundation

/// Used for both the draft and the archived file. Each transport owns its
/// player so dismissing a sheet, swapping drafts or leaving the app stops it.
struct MemoPlayer: View {
    let url: URL
    @Environment(\.scenePhase) private var phase
    @State private var player: AVAudioPlayer?
    @State private var position: TimeInterval = 0
    @State private var playing = false
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let player {
                HStack(spacing: 14) {
                    Button {
                        toggle(player)
                    } label: {
                        Image(systemName: playing ? "pause.fill" : "play.fill")
                            .frame(width: 32, height: 40)
                    }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.circle)
                    .accessibilityLabel(playing ? "Pause" : "Play")
                    .accessibilityIdentifier("memo-play")
                    VStack(spacing: 0) {
                        Slider(value: Binding(get: { position }, set: { value in
                            player.currentTime = value
                            position = player.currentTime
                        }), in: 0...player.duration)
                        .accessibilityLabel("Playback position")
                        .accessibilityValue(stamp(position))
                        .accessibilityIdentifier("memo-position")
                        HStack {
                            Text(verbatim: stamp(position)).accessibilityIdentifier("memo-elapsed")
                            Spacer()
                            Text(verbatim: stamp(player.duration)).accessibilityIdentifier("memo-duration")
                        }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            }
            if let failure {
                Label(failure, systemImage: "exclamationmark.circle")
                    .font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("memo-playback-failed")
            } else if player == nil { ProgressView() }
        }
        .padding(16)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 19))
        .task(id: url) {
            stop()
            position = 0
            failure = nil
            player = nil
            do {
                let audio: AVAudioPlayer
                if url.pathExtension == "asset" {
                    // The archive is keyed by UUID. Decode the contents without
                    // treating its private file extension as an audio format.
                    audio = try AVAudioPlayer(data: Data(contentsOf: url, options: .mappedIfSafe))
                } else { audio = try AVAudioPlayer(contentsOf: url) }
                guard audio.duration.isFinite && audio.duration > 0 else { throw CocoaError(.fileReadCorruptFile) }
                player = audio
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                    guard playing else { continue }
                    position = min(audio.duration, max(0, audio.currentTime))
                    if !audio.isPlaying { playing = false }
                }
            } catch {
                failure = "This audio file couldn’t be opened. Check the recording and its format."
            }
        }
        .onChange(of: phase) { _, next in if next != .active { stop() } }
        .onDisappear { stop() }
    }

    private func stamp(_ time: TimeInterval) -> String {
        let seconds = max(0, Int(time))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func toggle(_ audio: AVAudioPlayer) {
        if playing { stop(); return }
        if position >= audio.duration - 0.01 { audio.currentTime = 0 }
        playing = audio.play()
        failure = playing ? nil : "Playback is unavailable. Try a different audio output."
    }

    private func stop() {
        player?.pause()
        playing = false
    }
}
