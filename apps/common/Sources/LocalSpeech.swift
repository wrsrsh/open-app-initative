import Foundation
import AVFoundation
import Speech
import Combine

/// Recognition is opt-in and refused when the device cannot transcribe locally.
/// Recording stops before leaving the foreground. The caller decides whether to retain any text.
@MainActor
final class LocalSpeech: ObservableObject {
    @Published private(set) var listening = false
    @Published private(set) var connecting = false
    @Published private(set) var muted = false
    @Published var message: String?
    @Published var draft = ""
    private let synthesizer = AVSpeechSynthesizer()
    private let engine = AVAudioEngine()
    private var tapInstalled = false
    private var ownsSession = false
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var sessionID = UUID()

    #if DEBUG
    private var example = false

    /// UI test transport. No transcription request, audio samples, or device permissions.
    func startExample() async {
        stop()
        message = nil
        let token = sessionID
        example = true
        connecting = true
        do { try await Task.sleep(for: .seconds(3)) } catch {
            if token == sessionID { stop() }
            return
        }
        guard token == sessionID else { return }
        connecting = false
        listening = true
    }
    #endif

    func speak(_ text: String, voice: Int) {
        stop()
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = voice == 0 ? 0.43 : (voice == 1 ? 0.51 : 0.46)
        utterance.pitchMultiplier = voice == 1 ? 1.08 : 0.95
        utterance.voice = AVSpeechSynthesisVoice(language: ["en-US", "en-GB", "en-AU"][voice])
        synthesizer.speak(utterance)
    }

    func start() async {
        stop()
        message = nil
        let token = sessionID
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US")),
              recognizer.supportsOnDeviceRecognition else {
            message = "On-device English speech recognition is unavailable here. You can type instead."
            return
        }
        connecting = true
        defer { if sessionID == token { connecting = false } }
        let status = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { answer in continuation.resume(returning: answer) }
        }
        guard sessionID == token && !Task.isCancelled else { return }
        guard status == .authorized, await AVCaptureDevice.requestAccess(for: .audio) else {
            message = "Voice input requires microphone and speech access. You can use the keyboard or allow access in Settings."
            return
        }
        guard sessionID == token && !Task.isCancelled else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement)
            try session.setActive(true)
            ownsSession = true
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.channelCount > 0 && format.sampleRate > 0 else { throw CocoaError(.fileReadUnknown) }
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.requiresOnDeviceRecognition = true
            request.shouldReportPartialResults = true
            self.request = request
            Self.attach(input, format, request)
            tapInstalled = true
            task = recognizer.recognitionTask(with: request) { [weak self] result, error in
                let transcript = result?.bestTranscription.formattedString
                let final = result?.isFinal ?? false
                Task { @MainActor in
                    guard let self, self.sessionID == token else { return }
                    if let transcript { self.draft = transcript }
                    if final || error != nil {
                        self.stop()
                        if error != nil && self.draft.isEmpty {
                            self.message = "No speech was transcribed. You can try again or type instead."
                        }
                    }
                }
            }
            engine.prepare()
            try engine.start()
            listening = true
        } catch {
            stop()
            message = "Voice input isn’t available. You can type instead."
        }
    }

    nonisolated private static func attach(_ input: AVAudioInputNode, _ format: AVAudioFormat,
                                          _ request: SFSpeechAudioBufferRecognitionRequest) {
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in request.append(buffer) }
    }

    func toggleMute() {
        guard listening else { return }
        #if DEBUG
        if example { muted.toggle(); return }
        #endif
        if muted {
            do {
                try engine.start()
                muted = false
            } catch {
                stop()
                message = "The microphone couldn’t restart. You can type or try again."
            }
        } else {
            engine.pause()
            muted = true
        }
    }

    func stop() {
        sessionID = UUID()
        #if DEBUG
        example = false
        #endif
        synthesizer.stopSpeaking(at: .immediate)
        if engine.isRunning { engine.stop() }
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        request?.endAudio()
        task?.cancel()
        task = nil
        request = nil
        muted = false
        listening = false
        connecting = false
        if ownsSession {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            ownsSession = false
        }
    }
}
