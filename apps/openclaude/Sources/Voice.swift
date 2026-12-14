import SwiftUI
import AVFoundation
@preconcurrency import Speech

/// The audio callback is not main-actor isolated. It only forwards the live
/// buffer to the active request, without retaining or saving the recording.
private final class LiveSpeechBuffer: @unchecked Sendable {
    let request = SFSpeechAudioBufferRecognitionRequest()
    func append(_ buffer: AVAudioPCMBuffer) { request.append(buffer) }
}

@MainActor
private final class VoiceRecorder: ObservableObject {
    @Published var transcript = ""
    @Published var status = "Ready for a voice draft"
    @Published var listening = false
    @Published var waiting = false
    @Published var problem = false
    private var capture: AVAudioEngine?
    private var request: LiveSpeechBuffer?
    private var recognition: SFSpeechRecognitionTask?
    private var token = UUID()
    private var sessionActive = false

    func start(simulateDenied: Bool) async {
        stop()
        let id = UUID()
        token = id
        waiting = true
        problem = false
        status = "Checking local speech recognition…"
        defer { if id == token { waiting = false } }
        if simulateDenied {
            fail("Microphone access is off. You can keep typing or enable access in Settings.")
            return
        }
        guard let recognizer = SFSpeechRecognizer(locale: Locale.current),
              recognizer.supportsOnDeviceRecognition, recognizer.isAvailable else {
            fail("On-device transcription is unavailable for this language. You can continue typing.")
            return
        }
        let speechAllowed = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            SFSpeechRecognizer.requestAuthorization { state in continuation.resume(returning: state == .authorized) }
        }
        guard id == token && !Task.isCancelled else { return }
        guard speechAllowed else {
            fail("Speech recognition access is off. Continue typing or enable it in Settings.")
            return
        }
        let allowed = await AVAudioApplication.requestRecordPermission()
        guard id == token && !Task.isCancelled else { return }
        guard allowed else {
            fail("Microphone access is off. You can keep typing or enable access in Settings.")
            return
        }
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.record, mode: .measurement)
            try audio.setActive(true)
            sessionActive = true
            let engine = AVAudioEngine()
            let node = engine.inputNode
            let format = node.outputFormat(forBus: 0)
            guard format.sampleRate > 0 && format.channelCount > 0 else {
                fail("No microphone is available. You can continue typing.")
                return
            }
            let stream = LiveSpeechBuffer()
            stream.request.requiresOnDeviceRecognition = true
            stream.request.shouldReportPartialResults = true
            request = stream
            let initial = transcript.trimmed
            recognition = recognizer.recognitionTask(with: stream.request) { @Sendable [weak self] result, error in
                let text = result?.bestTranscription.formattedString
                let done = result?.isFinal == true
                let failure = error?.localizedDescription
                Task { @MainActor in
                    guard let self, self.token == id else { return }
                    if let text { self.transcript = initial.isEmpty ? text : initial + " " + text }
                    if done { self.stop() }
                    else if let failure { self.fail(failure) }
                }
            }
            node.installTap(onBus: 0, bufferSize: 1024, format: format) { @Sendable buffer, _ in stream.append(buffer) }
            capture = engine
            engine.prepare()
            try engine.start()
            listening = true
            status = "Listening…"
        } catch { fail(error.localizedDescription) }
    }

    private func fail(_ text: String) {
        stop()
        status = text
        problem = true
    }

    func stop() {
        token = UUID()
        capture?.stop()
        capture?.inputNode.removeTap(onBus: 0)
        capture = nil
        request?.request.endAudio()
        request = nil
        recognition?.cancel()
        recognition = nil
        if sessionActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            sessionActive = false
        }
        if listening || waiting { status = "Recording stopped" }
        listening = false
        waiting = false
    }
}

struct VoicePanel: View {
    @StateObject private var recorder = VoiceRecorder()
    @EnvironmentObject private var desk: ChatDesk
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            VStack(spacing: 23) {
                Spacer()
                ClayBurst().frame(width: 58, height: 58)
                Text(recorder.status).font(.system(size: 24, design: .serif)).multilineTextAlignment(.center)
                    .accessibilityIdentifier(recorder.problem ? "voice.error" : "voice.status")
                if !recorder.transcript.isEmpty {
                    ScrollView { Text(recorder.transcript).font(.body).textSelection(.enabled) }.frame(maxHeight: 180)
                }
                Text("Speech stays on this device. Only the transcript you accept is added to your draft.")
                    .font(.footnote).multilineTextAlignment(.center).foregroundStyle(Clay.quiet)
                Spacer()
                if recorder.waiting { ProgressView() }
                Button {
                    if recorder.listening { recorder.stop() }
                    else {
                        let denied = desk.sample && ProcessInfo.processInfo.arguments.contains("--deny-voice")
                        Task { await recorder.start(simulateDenied: denied) }
                    }
                } label: {
                    Label(recorder.listening ? "Stop recording" : "Start recording",
                          systemImage: recorder.listening ? "stop.fill" : "waveform")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(Clay.paper).background(Clay.inverted, in: Capsule())
                }.disabled(recorder.waiting).accessibilityIdentifier("voice.record")
                Button(recorder.transcript.trimmed.isEmpty ? "Continue typing" : "Use transcript") {
                    recorder.stop()
                    let text = recorder.transcript.trimmed
                    if !text.isEmpty {
                        desk.edit { item in
                            if !item.draft.text.isEmpty { item.draft.text += " " }
                            item.draft.text += text
                        }
                    }
                    dismiss()
                }.accessibilityIdentifier("voice.use")
            }
            .padding(27).frame(maxWidth: .infinity, maxHeight: .infinity).background(Clay.paper.ignoresSafeArea())
            .navigationTitle("Voice draft").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { recorder.stop(); dismiss() } }
            .onDisappear { recorder.stop() }
            .onChange(of: scenePhase) { _, phase in if phase == .background { recorder.stop() } }
        }
    }
}
