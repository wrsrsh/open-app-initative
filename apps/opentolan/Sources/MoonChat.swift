import SwiftUI

struct MoonChat: View {
    @ObservedObject var orbit: Companion
    @ObservedObject var voice: VoiceDraft
    @State private var draft = ""
    @FocusState private var focused: Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.verticalSizeClass) private var verticalSize
    @State private var selected: OrbitNote?
    @State private var pendingDelete: OrbitNote?
    @State private var listPosition = 0

    private var visible: [OrbitNote] {
        orbit.diary.notes.filter { $0.thread == orbit.thread }
    }
    private var isLive: Bool { voice.state == .listening || voice.state == .requesting }
    private var canSend: Bool {
        !isLive && orbit.diary.waiting == nil && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && draft.count <= 1800
    }
    var body: some View {
        ZStack {
            MicaValley(habitat: orbit.diary.habitat)
            VStack(spacing: 6) {
                HStack {
                    CircleKey(icon: "chevron.left", label: "Return home", id: "leave") {
                        voice.discard()
                        orbit.backHome()
                    }
                    Spacer()
                    VStack(spacing: 3) {
                        Text("Mica").font(.title3.bold())
                        Text("Local replies").font(.caption)
                    }.foregroundStyle(Color.midnight)
                    Spacer()
                    CircleKey(icon: orbit.voiceMode ? "keyboard" : "mic.fill",
                              label: orbit.voiceMode ? "Type instead" : "Use voice", id: "mode") {
                        voice.stop()
                        orbit.voiceMode.toggle()
                        focused = !orbit.voiceMode
                    }
                }
                .padding(.horizontal, 15)
                .padding(.top, 3)
                if !focused && !textSize.isAccessibilitySize && verticalSize != .compact {
                    SkyClock { time in
                        Mica(time: time, speaking: orbit.diary.waiting != nil)
                    }.frame(maxHeight: orbit.voiceMode ? 243 : 158)
                }
                transcript
                if orbit.voiceMode { voiceBar }
                compose
            }
        }
        .sheet(item: $selected) { note in
            RememberDetail(orbit: orbit, note: note)
        }
        .confirmationDialog("Erase this message and its memory?", isPresented: Binding(
            get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }
        ), titleVisibility: .visible, presenting: pendingDelete) { note in
            Button("Delete message", role: .destructive) { orbit.diary.remove(note.id) }
            Button("Cancel", role: .cancel) {}
        }
        .task(id: orbit.diary.waiting) {
            guard let id = orbit.diary.waiting else { return }
            do {
                try await Task.sleep(for: .milliseconds(orbit.study ? 3700 : 1250))
                guard !Task.isCancelled && phase == .active else { orbit.diary.interrupt(); return }
                if let text = orbit.diary.finish(id), orbit.voiceMode && orbit.diary.voiceReplies {
                    voice.speak(text)
                }
            } catch { }
        }
        .onDisappear { voice.discard() }
        .onChange(of: voice.words) { _, value in
            if !value.isEmpty && orbit.voiceMode { draft = value }
        }
    }

    private var transcript: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 13) {
                    if orbit.thread != "chat" {
                        Text(SkyDiary.label(orbit.thread)).font(.headline)
                            .padding(16).frame(maxWidth: .infinity).background(Color.orbit(0xffe3e2), in: RoundedRectangle(cornerRadius: 23))
                            .accessibilityIdentifier("question.heading")
                    } else if visible.isEmpty {
                        HStack {
                            Text("Hi, \(orbit.diary.name). How’s today going?")
                                .padding(16).background(Color.ivory, in: RoundedRectangle(cornerRadius: 24))
                            Spacer(minLength: 28)
                        }
                    }
                    ForEach(visible) { note in
                        entry(note)
                    }
                    Color.clear.frame(height: 1).id("end")
                }.padding(.horizontal, 16).padding(.top, 7)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: visible, initial: true) { _, _ in reader.scrollTo("end", anchor: .bottom) }
            .onChange(of: focused) { _, _ in reader.scrollTo("end", anchor: .bottom) }
            .onChange(of: listPosition) { _, _ in reader.scrollTo("end", anchor: .bottom) }
        }.foregroundStyle(Color.midnight)
    }

    private func entry(_ note: OrbitNote) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 7) {
                Spacer(minLength: 27)
                if note.isPrivate {
                    Image(systemName: "lock.fill").accessibilityLabel("Private")
                } else if note.memory != nil {
                    Image(systemName: "sparkles").accessibilityLabel("Remembered")
                }
                Text(note.text).padding(.vertical, 13).padding(.horizontal, 15)
                    .background(Color.orbit(0xd5effd), in: RoundedRectangle(cornerRadius: 22))
                    .accessibilityIdentifier("sent")
                Menu {
                    if !note.isPrivate {
                        Button(note.memory == nil ? "Remember" : "Edit memory", systemImage: "sparkles") {
                            focused = false
                            selected = note
                        }
                    }
                    Button(note.isPrivate ? "Allow remembering" : "Mark private", systemImage: "lock") {
                        orbit.diary.setPrivate(note.id, !note.isPrivate)
                    }
                    Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = note }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 46, height: 46).contentShape(Rectangle())
                        .background(.ultraThinMaterial, in: Circle())
                }
                .accessibilityLabel("Message actions").accessibilityIdentifier("message.more")
            }
            HStack {
                Group {
                    switch note.state {
                    case .done:
                        Text(note.reply).accessibilityIdentifier("reply")
                    case .waiting:
                        HStack(spacing: 10) {
                            ProgressView().controlSize(.small)
                            Text("Thinking…")
                            Button { orbit.diary.interrupt() } label: {
                                Text("Stop").fontWeight(.semibold).frame(minWidth: 46, minHeight: 46)
                                    .contentShape(Rectangle())
                            }.accessibilityIdentifier("interrupt")
                        }
                    case .interrupted:
                        HStack {
                            Text("Reply interrupted").font(.subheadline)
                            if note.canRetry {
                                Button { orbit.diary.retry(note.id) } label: {
                                    Text("Retry").fontWeight(.semibold).frame(minWidth: 46, minHeight: 46)
                                        .contentShape(Rectangle())
                                }.disabled(orbit.diary.waiting != nil)
                                    .accessibilityIdentifier("retry")
                            }
                        }
                    }
                }
                .padding(.vertical, 13).padding(.horizontal, 15)
                .background(Color.ivory, in: RoundedRectangle(cornerRadius: 22))
                Spacer(minLength: 38)
            }
        }
    }

    private var compose: some View {
        HStack(alignment: .center) {
            TextField("Message Mica", text: $draft, axis: .vertical)
                .lineLimit(1...4).textFieldStyle(.plain).focused($focused)
                .autocorrectionDisabled(orbit.study)
                .frame(minHeight: 46)
                .contentShape(Rectangle())
                .onTapGesture { if !isLive { focused = true } }
                .accessibilityIdentifier("compose")
                .disabled(isLive)
                .onChange(of: draft) { _, newValue in
                    if newValue.count > 1800 { draft = String(newValue.prefix(1800)) }
                }
            Button {
                guard canSend else { return }
                if orbit.diary.send(draft, to: orbit.thread) != nil {
                    draft = ""
                    voice.discard()
                    listPosition += 1
                    focused = false
                }
            } label: {
                Image(systemName: "arrow.up").font(.title3.bold()).foregroundStyle(.white)
                    .frame(width: 46, height: 46).background(Color.midnight.opacity(canSend ? 1 : 0.3), in: Circle())
                    .contentShape(Rectangle())
            }.accessibilityLabel("Send").accessibilityIdentifier("send").disabled(!canSend)
        }
        .padding(.leading, 19).padding(8)
        .background(.white, in: RoundedRectangle(cornerRadius: 30))
        .padding(.horizontal, 16).padding(.bottom, 7)
    }

    private var voiceBar: some View {
        VStack(spacing: 12) {
            switch voice.state {
            case .idle:
                Text(draft.isEmpty ? "Speak, then review the words before sending." : "Review your message below.")
                    .font(.footnote).multilineTextAlignment(.center)
                Button {
                    focused = false
                    Task { await voice.start() }
                } label: {
                    Label("Start listening", systemImage: "mic.fill")
                }.buttonStyle(.borderedProminent).tint(Color.midnight)
                    .accessibilityIdentifier("listen").disabled(!draft.isEmpty || orbit.diary.waiting != nil)
            case .requesting:
                ProgressView("Waiting for permission")
                Button("Cancel") { voice.stop() }
            case .listening:
                Label("Listening on this device", systemImage: "waveform").foregroundStyle(.red)
                Button("Stop listening") { voice.stop() }
                    .buttonStyle(.borderedProminent).tint(.red).accessibilityIdentifier("end.mic")
            case .unavailable(let reason):
                Text(reason).font(.subheadline).multilineTextAlignment(.center)
                Button("Type instead") { voice.stop(); orbit.voiceMode = false; focused = true }
                    .buttonStyle(.borderedProminent).tint(Color.midnight).accessibilityIdentifier("type.instead")
            }
        }
        .controlSize(.large)
        .frame(maxWidth: .infinity).padding(13)
        .background(Color.ivory, in: RoundedRectangle(cornerRadius: 24)).padding(.horizontal, 16)
    }
}

struct RememberDetail: View {
    @ObservedObject var orbit: Companion
    var note: OrbitNote
    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    init(orbit: Companion, note: OrbitNote) {
        self.orbit = orbit
        self.note = note
        _text = State(initialValue: note.memory ?? String(note.text.prefix(280)))
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Memory", text: $text, axis: .vertical).lineLimit(2...7)
                        .accessibilityIdentifier("memory.text")
                    Text("\(text.count) of 280 characters").font(.caption).foregroundStyle(.secondary)
                } footer: {
                    Text("This note can appear on your home screen. It stays on this device until you remove it or clear the conversation history.")
                }
                if note.memory != nil {
                    Button("Forget this detail", role: .destructive) {
                        orbit.diary.forget(note.id)
                        dismiss()
                    }.accessibilityIdentifier("forget")
                }
            }
            .navigationTitle("Remember this?").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { if orbit.diary.remember(note.id, as: text) { dismiss() } }
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || text.count > 280)
                        .accessibilityIdentifier("memory.save")
                }
            }
        }.presentationDetents([.medium, .large])
    }
}
