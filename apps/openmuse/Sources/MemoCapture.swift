import SwiftUI
import AVFoundation
import Speech
import UniformTypeIdentifiers

struct VoiceMemo: View {
    let library: MuseLibrary
    let transcribe: Bool
    private struct Draft {
        let file: URL
        let example: Bool
        var imported: RecordingFile?
        var title: String {
            if let imported { return imported.title + (imported.fromWorkspace ? " copy" : "") }
            return example ? FieldExample.title : "Voice memo"
        }
        var type: UTType {
            if let imported { return UTType(imported.type) ?? .audio }
            return example ? .wav : .mpeg4Audio
        }
    }

    @Environment(\.scenePhase) private var phase
    @FocusState private var editing: Bool
    @State private var size: PresentationDetent = .medium
    @State private var visible = false
    @State private var started: Date?
    @State private var recorder: AVAudioRecorder?
    @State private var requesting = false
    @State private var openingRecording = false
    @State private var proposedText: String?
    @State private var recognizer: SFSpeechRecognizer?
    @State private var recognition: SFSpeechRecognitionTask?
    @State private var requestID: UUID?
    @State private var draft: Draft?
    @State private var transcript = ""
    @State private var level = 0.0
    @State private var error: String?

    private var accent: Color { .museAccent(library.workspace.dark) }
    private var note: String { transcript.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let error {
                        Label(error, systemImage: "exclamationmark.circle")
                            .font(.callout).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12).background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("memo-warning")
                    }
                    if requesting {
                        ProgressView("Checking microphone access")
                    } else if let started {
                        recording(started)
                    } else if let draft {
                        review(draft)
                    } else {
                        welcome
                    }
                }
                .frame(maxWidth: 460)
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(transcribe ? "Transcribe" : "Audio recording")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { library.sheet = nil }.accessibilityIdentifier("memo-cancel")
                }
                if editing {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { editing = false }.accessibilityIdentifier("memo-finish-editing")
                    }
                }
            }
        }
        .tint(accent)
        .presentationDetents([.medium, .large], selection: $size)
        .interactiveDismissDisabled(started != nil || draft != nil)
        .sheet(isPresented: $openingRecording) {
            RecordingPicker(library: library) { clip in
                replace(with: Draft(file: clip.url, example: false, imported: clip), text: clip.annotation)
            }.tint(accent)
        }
        .onAppear { visible = true }
        .onDisappear { visible = false; cleanup() }
        .onChange(of: phase) { _, next in
            if next == .background {
                stop(interrupted: true)
                cancelRecognition()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { event in
            let reason = event.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if reason == AVAudioSession.InterruptionType.began.rawValue { stop(interrupted: true) }
        }
        .task(id: started) {
            guard started != nil else { return }
            while let recorder, !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(90)) } catch { return }
                guard recorder.isRecording else { stop(); return }
                recorder.updateMeters()
                level = min(1, max(0, (Double(recorder.averagePower(forChannel: 0)) + 55) / 55))
            }
        }
    }

    private var welcome: some View {
        VStack(spacing: transcribe ? 10 : 14) {
            Image(systemName: transcribe ? "text.bubble" : "waveform")
                .font(.system(size: transcribe ? 38 : 53, weight: .light)).foregroundStyle(accent)
            Text(transcribe ? "Transcribe offline on supported devices." : "Audio stays in your workspace.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            HStack(spacing: 16) {
                Button("Record", systemImage: "mic.fill") { Task { await record() } }
                    .buttonStyle(.borderedProminent).accessibilityIdentifier("memo-record")
                Button("Write instead") {
                    if library.page == .outbox {
                        library.sheet = nil
                        library.composing = true
                    } else { library.sheet = .text(nil) }
                }.accessibilityIdentifier("memo-write")
            }
            if transcribe {
                Button("Open a recording", systemImage: "waveform.badge.plus") {
                    size = .large
                    openingRecording = true
                }.accessibilityIdentifier("memo-open-recording")
            }
            Divider().padding(.vertical, 4)
            Button { useExample() } label: {
                Label("Try an audio example", systemImage: "bird")
            }.accessibilityIdentifier("memo-example")
            Text("Synthesized bird calls with a written annotation.")
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
    }

    private func recording(_ date: Date) -> some View {
        VStack(spacing: 24) {
            Text(date, style: .timer).font(.system(size: 41, weight: .light, design: .monospaced))
                .multilineTextAlignment(.center).accessibilityIdentifier("memo-timer")
            ProgressView(value: level).tint(.red).padding(.horizontal, 18)
                .accessibilityLabel("Microphone level")
            Button("Stop", systemImage: "stop.fill") { stop() }
                .buttonStyle(.borderedProminent).tint(.red).accessibilityIdentifier("memo-stop")
            Text("Recording ends after ten minutes or if you leave the app.")
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }.padding(.top, 32)
    }

    @ViewBuilder private func review(_ draft: Draft) -> some View {
        VStack(spacing: 6) {
            Label(draft.title, systemImage: draft.example ? "bird" : "waveform").font(.headline)
                .accessibilityIdentifier("memo-file-title")
            if let clip = draft.imported {
                Text(clip.fromWorkspace ? "Keep a separate copy. The original stays unchanged." :
                        "The original file stays in Files.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            if draft.example {
                Text("Synthesized audio with a sample annotation")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        MemoPlayer(url: draft.file)
        if requestID != nil {
            ProgressView("Transcribing on this device")
            Button("Skip transcription") { cancelRecognition() }
                .accessibilityIdentifier("memo-skip-speech")
        } else {
            if let proposedText {
                VStack(alignment: .leading, spacing: 9) {
                    Label("Recognized words", systemImage: "text.bubble").font(.subheadline.bold())
                    Text(proposedText).textSelection(.enabled).accessibilityIdentifier("memo-proposal")
                    HStack {
                        Button("Use transcript") {
                            transcript = proposedText
                            self.proposedText = nil
                        }.accessibilityIdentifier("memo-use-transcript")
                        Spacer()
                        Button("Keep my text") { self.proposedText = nil }
                            .accessibilityIdentifier("memo-keep-annotation")
                    }.font(.subheadline)
                }
                .padding(15).background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 15))
            } else if transcribe && !draft.example {
                Button("Transcribe on device", systemImage: "text.bubble") {
                    startRecognition(draft.file)
                }.accessibilityIdentifier("memo-transcribe-file")
            }
            HStack {
                Text(draft.example || !transcribe ? "Annotation" : "Transcript").font(.headline)
                Spacer()
                Button("Clear") { transcript = ""; editing = true }
                    .disabled(transcript.isEmpty).accessibilityIdentifier("memo-clear")
            }
            TextEditor(text: $transcript)
                .lineSpacing(4).frame(height: 112).scrollContentBackground(.hidden)
                .padding(10).background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 15))
                .focused($editing).accessibilityLabel("Memo text").accessibilityIdentifier("memo-transcript")
            Button {
                accept(draft)
            } label: {
                Label(note.isEmpty ? "Keep audio" : "Keep audio and text", systemImage: "checkmark")
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.borderedProminent).accessibilityIdentifier("memo-save")
            Button("Keep text only") { library.submitText(note) }
                .disabled(note.isEmpty).accessibilityIdentifier("memo-text-only")
            Button("Record again", systemImage: "mic.fill") { Task { await record() } }
                .accessibilityIdentifier("memo-rerecord")
        }
    }

    private func useExample() {
        guard draft == nil, !requesting else { return }
        let file = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".wav")
        do {
            try FieldExample.wave().write(to: file, options: .atomic)
            replace(with: Draft(file: file, example: true), text: FieldExample.annotation)
        } catch {
            self.error = "The example couldn’t be prepared. You can still write a note."
            try? FileManager.default.removeItem(at: file)
            size = .large
        }
    }

    private func replace(with next: Draft, text: String) {
        cancelRecognition()
        proposedText = nil
        if let old = draft { try? FileManager.default.removeItem(at: old.file) }
        draft = next
        transcript = text
        error = nil
        size = .large
    }

    @MainActor private func record() async {
        guard visible, !requesting, started == nil, requestID == nil else { return }
        requesting = true
        defer { requesting = false }
        editing = false
        error = nil
        let allowed = await AVAudioApplication.requestRecordPermission()
        guard visible, phase != .background, !Task.isCancelled else { return }
        guard allowed else {
            size = .large
            error = "Microphone access is off. Allow it in Settings to record."
            return
        }

        // Retain the previous draft until the replacement has stopped and can
        // be decoded. A failed start, permission denial or empty take is safe.
        let url = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".m4a")
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
            guard session.isInputAvailable else { throw CocoaError(.fileReadNoSuchFile) }
            try session.setActive(true)
            let settings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 96_000
            ]
            let next = try AVAudioRecorder(url: url, settings: settings)
            next.isMeteringEnabled = true
            guard next.record(forDuration: 600) else { throw CocoaError(.fileWriteUnknown) }
            recorder = next
            level = 0
            started = Date()
        } catch {
            size = .large
            self.error = draft == nil
                ? "Recording is unavailable. Connect a microphone, write a note or try the example."
                : "Recording is unavailable. You can keep your current draft."
            try? FileManager.default.removeItem(at: url)
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func stop(interrupted: Bool = false) {
        guard let recording = recorder else { return }
        let file = recording.url
        recording.stop()
        recorder = nil
        started = nil
        size = .large
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        guard let preview = try? AVAudioPlayer(contentsOf: file), preview.duration > 0 else {
            try? FileManager.default.removeItem(at: file)
            error = "No audio was recorded. Try again or use a text note."
            return
        }
        replace(with: Draft(file: file, example: false), text: "")
        if interrupted {
            error = "Recording stopped when audio was interrupted. You can review the part already captured."
        } else if transcribe {
            startRecognition(file)
        }
    }

    private func startRecognition(_ file: URL) {
        guard visible, requestID == nil, !requesting, started == nil else { return }
        editing = false
        error = nil
        proposedText = nil
        let id = UUID()
        requestID = id
        Task { await recognize(file, id: id) }
    }

    private func readiness(_ speech: SFSpeechRecognizer?) -> OfflineSpeech {
        let permission: OfflineSpeech.Permission
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: permission = .allowed
        case .notDetermined: permission = .unknown
        default: permission = .denied
        }
        return OfflineSpeech(local: speech?.supportsOnDeviceRecognition == true,
                             available: speech?.isAvailable == true, permission: permission)
    }

    @MainActor private func recognize(_ file: URL, id: UUID) async {
        guard visible, requestID == id else { return }
        let speech = SFSpeechRecognizer()
        let support = readiness(speech)
        if let reason = support.explanation {
            error = reason + " You can still edit the text and keep the audio."
            requestID = nil
            return
        }
        if support == .ask {
            let access = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { value in continuation.resume(returning: value) }
            }
            guard visible, requestID == id, !Task.isCancelled else { return }
            guard access == .authorized else {
                error = "Speech access is off. You can enter text or keep just the audio."
                requestID = nil
                return
            }
        }
        // The permission dialog may outlive a change of locale, audio service
        // availability or app state. Recheck immediately before giving it a URL.
        let state = readiness(speech)
        guard state == .ready, let speech, phase != .background else {
            error = state.explanation ?? "Offline transcription is unavailable right now."
            requestID = nil
            return
        }
        let request = SFSpeechURLRecognitionRequest(url: file)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        recognizer = speech
        recognition = speech.recognitionTask(with: request) { result, failure in
            let text = result?.bestTranscription.formattedString
            let complete = result?.isFinal ?? false
            let failed = failure != nil
            guard complete || failed else { return }
            let words = OfflineSpeech.proposal(text, final: complete, failed: failed)
            Task { @MainActor in
                guard visible, requestID == id else { return }
                if let words {
                    if note.isEmpty { transcript = words }
                    else { proposedText = words }
                } else {
                    error = failed
                        ? "Transcription failed. You can edit the text or keep just the audio."
                        : "No spoken words were detected. You can still enter your own text."
                }
                requestID = nil
                recognition = nil
                recognizer = nil
            }
        }
    }

    private func cancelRecognition() {
        requestID = nil
        recognition?.cancel()
        recognition = nil
        recognizer = nil
    }

    private func accept(_ draft: Draft) {
        do {
            let bytes = try Data(contentsOf: draft.file)
            library.accept(MuseDelivery(kind: .audio, name: draft.title, text: note,
                                        type: draft.type.identifier, bytes: bytes))
        } catch { self.error = error.localizedDescription }
    }

    private func cleanup() {
        if let recorder {
            recorder.stop()
            try? FileManager.default.removeItem(at: recorder.url)
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        cancelRecognition()
        if let draft { try? FileManager.default.removeItem(at: draft.file) }
    }
}
