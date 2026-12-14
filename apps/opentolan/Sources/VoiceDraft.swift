import SwiftUI
import Speech
import AVFoundation

/// Speech is opt-in and remains on the device. There is no file recorder.
@MainActor
final class VoiceDraft: ObservableObject {
    enum State: Equatable {
        case idle, requesting, listening, unavailable(String)
    }
    @Published private(set) var state = State.idle
    @Published private(set) var words = ""
    private var generation = 0
    private var engine: AVAudioEngine?
    private var input: SFSpeechAudioBufferRecognitionRequest?
    private var transcription: SFSpeechRecognitionTask?
    private var timeout: Task<Void, Never>?
    private var recognizer: SFSpeechRecognizer?
    private let speaker = AVSpeechSynthesizer()

    func start() async {
        guard state != .listening && state != .requesting else { return }
        stop()
        words = ""
        state = .requesting
        let token = generation
        if ProcessInfo.processInfo.arguments.contains("-micUnavailable") {
            state = .unavailable("Microphone access is off for this example. You can still type a message.")
            return
        }
        let allowed = await AVAudioApplication.requestRecordPermission()
        guard generation == token else { return }
        guard allowed else {
            state = .unavailable("Allow Microphone in Settings to speak, or type a message.")
            return
        }
        let permitted = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        guard generation == token else { return }
        guard permitted, let recognizer = SFSpeechRecognizer(), recognizer.isAvailable,
              recognizer.supportsOnDeviceRecognition else {
            state = .unavailable("On-device transcription is unavailable. You can still type a message.")
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try session.setActive(true)
            let engine = AVAudioEngine()
            let node = engine.inputNode
            let format = node.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
                state = .unavailable("No microphone was detected. You can still type a message.")
                return
            }
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = true
            self.recognizer = recognizer
            self.engine = engine
            input = request
            Self.connect(node, format, request)
            transcription = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let finished = result?.isFinal == true
                let failed = error != nil
                Task { @MainActor in
                    guard let self, self.generation == token else { return }
                    if let text { self.words = String(text.prefix(1800)) }
                    if finished || failed {
                        self.stop()
                        if failed && self.words.isEmpty {
                            self.state = .unavailable("Mica couldn’t hear that. Try again or use the keyboard.")
                        }
                    }
                }
            }
            engine.prepare()
            try engine.start()
            state = .listening
            timeout = Task { @MainActor in
                try? await Task.sleep(for: .seconds(60))
                if !Task.isCancelled && generation == token { stop() }
            }
        } catch {
            stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            state = .unavailable("Audio input couldn’t start. Try again or use the keyboard.")
        }
    }

    // The render callback runs on the audio thread, outside the UI actor.
    nonisolated private static func connect(_ node: AVAudioInputNode, _ format: AVAudioFormat,
                                            _ input: SFSpeechAudioBufferRecognitionRequest) {
        node.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            input.append(buffer)
        }
    }

    func stop() {
        generation += 1
        timeout?.cancel()
        timeout = nil
        if speaker.isSpeaking { speaker.stopSpeaking(at: .immediate) }
        if let engine {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
            input?.endAudio()
            transcription?.cancel()
            self.engine = nil
            input = nil
            transcription = nil
            recognizer = nil
            let session = AVAudioSession.sharedInstance()
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            try? session.setCategory(.ambient)
        }
        state = .idle
    }

    func discard() {
        stop()
        words = ""
    }

    func speak(_ text: String) {
        guard state == .idle else { return }
        if speaker.isSpeaking { speaker.stopSpeaking(at: .immediate) }
        let message = AVSpeechUtterance(string: text)
        message.voice = AVSpeechSynthesisVoice(language: "en-US")
        message.rate = AVSpeechUtteranceDefaultSpeechRate * 0.92
        speaker.speak(message)
    }
}
