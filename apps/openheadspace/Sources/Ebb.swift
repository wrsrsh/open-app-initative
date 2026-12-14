import SwiftUI
import Combine

private struct PendingVoiceOrb: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expanding = false

    var body: some View {
        Circle().fill(LinearGradient(colors: [Color(hex: 0xff817d), Color(hex: 0xff962c)],
                                     startPoint: .top, endPoint: .bottom))
            .opacity(expanding ? 0.87 : 0.69)
            .scaleEffect(reduceMotion || expanding ? 1 : 0.93)
            .task(id: reduceMotion) {
                expanding = false
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.35).repeatForever(autoreverses: true)) {
                    expanding = true
                }
            }
    }
}

struct EbbView: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var audio = LocalSpeech()
    var existing: UUID?
    @State private var entry = Conversation()
    @State private var options = false
    @State private var voiceSheet = false
    @State private var openVoiceAfterDismiss = false
    @State private var openAboutAfterDismiss = false
    @State private var micDialog = false
    @State private var tour = false
    @State private var showFeedback = false
    @State private var rateVoice = false
    @State private var beginAfterDismiss = false
    @State private var about = false
    @State private var selectedVoice = 0
    @FocusState private var composing: Bool

    private var name: String { store.journal.name.isEmpty ? "there" : store.journal.name }
    private var ready: Bool { entry.answers.count == Conversation.prompts.count }
    private var voiceStage: Bool { audio.connecting || audio.listening }
    private var prompt: String {
        if entry.answers.isEmpty { return "Hey \(name). What’s on your mind today?" }
        if ready { return "Thank you for taking a moment to reflect. Here’s a session you can try." }
        return Conversation.prompts[entry.answers.count]
    }

    var body: some View {
        Group {
            if !store.journal.ebbIntro && existing == nil { introduction }
            else if existing != nil { archived }
            else { conversation }
        }
        .onAppear {
            if let existing, let saved = store.journal.conversations.first(where: { $0.id == existing }) { entry = saved }
        }
        .onDisappear { audio.stop() }
        .onChange(of: scenePhase) { _, state in
            // The OS authorization sheet makes the app inactive before it
            // returns the result. Do not discard that pending request.
            if state == .background || (state == .inactive && !audio.connecting) { audio.stop() }
        }
        .onChange(of: store.journal.conversations.map(\.id)) { _, ids in
            if existing == nil, !entry.answers.isEmpty, !ids.contains(entry.id) { newConversation() }
        }
        .sheet(isPresented: $options, onDismiss: {
            if openVoiceAfterDismiss { openVoiceAfterDismiss = false; voiceSheet = true }
            if openAboutAfterDismiss { openAboutAfterDismiss = false; about = true }
        }) { optionsSheet }
        .sheet(isPresented: $voiceSheet) { speakerSheet }
        .sheet(isPresented: $micDialog, onDismiss: {
            tour = false
            guard beginAfterDismiss else { return }
            beginAfterDismiss = false
            guard scenePhase == .active else { return }
            store.player.pause()
            composing = false
            showFeedback = false
            rateVoice = false
            Task {
                #if DEBUG
                if store.isTest { await audio.startExample(); return }
                #endif
                await audio.start()
            }
        }) {
            if tour {
                VoiceWalkthrough {
                    tour = false
                }.presentationDetents([.large])
            } else {
                micSheet
            }
        }
        .alert("About these reflections", isPresented: $about) {
            Button("Okay") {}
        } message: {
            Text("Prompts are written in advance. A few keywords in your answers select a related practice. No therapist or AI reads them, and this feature cannot provide emergency assistance.")
        }
    }

    private var introduction: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    ZStack(alignment: .bottom) {
                        LinearGradient(colors: [Color(hex: 0xff9ec9), .sunshine], startPoint: .top, endPoint: .bottom)
                        Ellipse().fill(.white).frame(height: 82).scaleEffect(x: 1.5, y: 1).offset(y: 50)
                        EbbFace().frame(width: 81, height: 81).offset(y: 6)
                    }.frame(height: 147).frame(maxWidth: .infinity).clipped()
                    Text("Get started with Ebb").font(.display(24)).tracking(-0.5)
                    Text("Pause for a guided reflection using prompts stored on your device.")
                        .font(.display(17, weight: .regular)).lineSpacing(4).multilineTextAlignment(.center).padding(.horizontal, 30)
                    VStack(spacing: 25) {
                        note("heart.fill", "A place to reflect", "This journal uses fixed prompts. It can’t provide professional care or respond to an emergency.")
                        note("lock.fill", "Your words stay with you", "Reflections are saved on this device. You can review and delete them from Reflection history.")
                    }.padding(.horizontal, 28).padding(.vertical, 20)
                }.frame(maxWidth: .infinity)
            }
            Divider()
            Text("This independent version offers an offline journal with suggested activities.")
                .font(.display(14, weight: .regular)).foregroundStyle(.secondary).padding(.horizontal, 24).padding(.vertical, 13)
            PrimaryButton("Continue") { store.journal.ebbIntro = true }.padding(.horizontal, 24).accessibilityIdentifier("ebb-start")
            OutlineButton("Maybe later") { store.choose(.today) }.padding(.horizontal, 24).padding(.vertical, 10)
        }
    }

    private func note(_ symbol: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 17) {
            Image(systemName: symbol).font(.system(size: 22)).foregroundStyle(.pink).frame(width: 33)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.display(16))
                Text(text).font(.display(14, weight: .regular)).lineSpacing(4).foregroundStyle(.secondary)
            }
        }
    }

    private var conversation: some View {
        VStack(spacing: 0) {
            HStack {
                SymbolButton("ellipsis", "Reflection options") { audio.stop(); options = true }.accessibilityIdentifier("ebb-options")
                Spacer()
                if !entry.answers.isEmpty {
                    SymbolButton("square.and.pencil", "New reflection", filled: false) { newConversation() }
                }
            }.overlay {
                if voiceStage {
                    Text(store.isTest ? "Example · Mic off" : "On device")
                        .font(.display(12)).foregroundStyle(Color.action).padding(.horizontal, 9).padding(.vertical, 5)
                        .background(.white, in: Capsule())
                } else {
                    EbbFace(voice: store.journal.ebbVoice).frame(width: 42, height: 42).shadow(color: .orange.opacity(0.25), radius: 6)
                }
            }
                .padding(.horizontal, 20).padding(.top, 8)
            if voiceStage {
                Spacer(minLength: 12)
                ZStack {
                    if audio.connecting {
                        PendingVoiceOrb()
                    } else {
                        EbbFace(voice: store.journal.ebbVoice).opacity(audio.muted ? 0.56 : 1)
                            .shadow(color: .orange.opacity(audio.muted ? 0 : 0.61), radius: 19)
                    }
                }.aspectRatio(1, contentMode: .fit).frame(maxWidth: 254, maxHeight: 254)
                    .accessibilityHidden(true)
                Spacer(minLength: 12)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            ForEach(entry.answers.indices, id: \.self) { i in
                                Text(Conversation.prompts[i]).font(.display(17, weight: .regular)).lineSpacing(5)
                                Text(entry.answers[i]).font(.display(16, weight: .regular)).lineSpacing(4)
                                    .padding(17).background(Color.milk, in: .rect(cornerRadius: 17))
                                    .frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 46)
                            }
                            VStack(alignment: .leading, spacing: 8) {
                                Text(prompt).font(.display(17, weight: .regular)).lineSpacing(6)
                                HStack {
                                    ForEach(["hand.thumbsup", "hand.thumbsdown"], id: \.self) { icon in
                                        Button {
                                            entry.feedback = icon == "hand.thumbsup"
                                            if !entry.answers.isEmpty { save() }
                                            rateVoice = false
                                            showFeedback = true
                                        } label: {
                                            let selected = entry.feedback == (icon == "hand.thumbsup")
                                            Image(systemName: selected ? icon + ".fill" : icon)
                                                .font(.system(size: 17)).foregroundStyle(.secondary).frame(width: 33, height: 33)
                                        }.buttonStyle(.plain).accessibilityLabel(icon == "hand.thumbsup" ? "Helpful" : "Not helpful")
                                    }
                                }
                                if ready, let item = Library.find(entry.recommendation) {
                                    CompactActivity(item: item).padding(.vertical, 10)
                                    OutlineButton("New reflection") { newConversation() }
                                }
                            }.id("latest")
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(24)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: entry.answers.count) { _, _ in withAnimation { proxy.scrollTo("latest", anchor: .bottom) } }
                }
            }
            if rateVoice && !voiceStage { voiceRating }
            if showFeedback && !voiceStage {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    Text("Thank you for your feedback").font(.display(14, weight: .medium)).foregroundStyle(.white)
                    Spacer()
                }.padding(15).background(Color.midnight, in: .rect(cornerRadius: 12))
                    .accessibilityElement(children: .combine).accessibilityIdentifier("ebb-feedback-saved")
                    .padding(.horizontal, 14).task {
                        do { try await Task.sleep(for: .seconds(3)) } catch { return }
                        showFeedback = false
                    }
            }
            if let message = audio.message {
                Text(message).font(.display(14, weight: .regular)).padding(.horizontal, 24).padding(.vertical, 8)
            }
            if entry.answers.isEmpty && !composing && !audio.connecting && !rateVoice && !showFeedback {
                VStack(alignment: .leading, spacing: 9) {
                    Text("Explore more with Ebb").font(.display(14)).padding(.horizontal, 22)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 11) {
                            ForEach(["Afternoon check-in", "Still sitting with that?", "Make time for rest"], id: \.self) { idea in
                                Button { audio.stop(); audio.draft = idea; composing = true } label: {
                                    Text(idea).font(.display(15, weight: .regular)).lineSpacing(4)
                                        .frame(width: 119, height: 55, alignment: .topLeading)
                                        .multilineTextAlignment(.leading).padding(14)
                                        .background(Color.milk, in: .rect(cornerRadius: 15))
                                        .shadow(color: .black.opacity(0.13), radius: 5, y: 3)
                                }.buttonStyle(.plain)
                            }
                        }.padding(.horizontal, 22).padding(.bottom, 13)
                    }
                }.padding(.bottom, 13)
            }
            if voiceStage {
                let status = audio.connecting ? "Connecting…" : audio.muted ? "Your microphone is muted" : "Listening on device"
                Text(status).font(.display(14)).foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 5)
                    .background(.black.opacity(0.47), in: .rect(cornerRadius: 9)).padding(.bottom, 9)
                    .opacity(audio.listening && !audio.muted ? 0 : 1)
                    .accessibilityIdentifier(audio.connecting ? "voice-connecting" : audio.muted ? "voice-muted" : "voice-listening")
            }
            if !ready { inputRow }
        }
        .background(LinearGradient(colors: voiceStage ? [Color(hex: 0xff9fcd), Color(hex: 0xffac7e), Color(hex: 0xffbf75), .white] :
            [Color(hex: 0xffa4ce), .white], startPoint: .top,
                                   endPoint: voiceStage ? .bottom : UnitPoint(x: 0.5, y: 0.17)).ignoresSafeArea())
    }

    private var voiceRating: some View {
        HStack(spacing: 4) {
            Text("How was voice input?").font(.display(14, weight: .medium)).foregroundStyle(.white)
            Spacer(minLength: 0)
            ForEach([true, false], id: \.self) { useful in
                Button {
                    store.journal.voiceHelpful = useful
                    rateVoice = false
                    showFeedback = true
                } label: {
                    Image(systemName: useful ? "hand.thumbsup.fill" : "hand.thumbsdown.fill").foregroundStyle(.white)
                        .frame(width: 37, height: 37).background(.white.opacity(0.09), in: Circle())
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(useful ? "Voice was helpful" : "Voice was unhelpful")
                    .accessibilityIdentifier(useful ? "rate-voice-up" : "rate-voice-down")
            }
            Button { rateVoice = false } label: {
                Image(systemName: "xmark").font(.caption.bold()).foregroundStyle(.white).frame(width: 35, height: 44)
            }.accessibilityLabel("Skip feedback")
        }.padding(.leading, 15).padding(.trailing, 5).padding(.vertical, 9)
            .background(Color.midnight, in: .rect(cornerRadius: 14)).padding(.horizontal, 13).padding(.bottom, 9)
    }

    private var inputRow: some View {
        HStack(alignment: .center, spacing: 10) {
            TextField(voiceStage ? "Talk or tap to text…" : "Share your thoughts…", text: $audio.draft, axis: .vertical)
                .font(.display(16, weight: .regular)).lineLimit(1...4)
                .focused($composing).accessibilityIdentifier("ebb-input")
                .onChange(of: composing) { _, typing in if typing && voiceStage { audio.stop() } }
            if audio.listening || audio.connecting {
                if audio.listening {
                    Button {
                        audio.toggleMute()
                    } label: {
                        Image(systemName: audio.muted ? "mic.slash.fill" : "mic.fill")
                            .foregroundStyle(audio.muted ? .white : Color.ink).frame(width: 37, height: 37)
                            .background(audio.muted ? .red : Color.milk, in: Circle()).frame(width: 44, height: 44)
                    }.buttonStyle(.plain).accessibilityLabel(audio.muted ? "Unmute microphone" : "Mute microphone")
                        .accessibilityIdentifier("voice-mute")
                } else {
                    Image(systemName: "mic.slash.fill").font(.body).foregroundStyle(.secondary)
                        .frame(width: 36, height: 36).background(Color.milk, in: Circle())
                        .accessibilityLabel("Microphone inactive")
                }
                Button {
                    rateVoice = audio.listening
                    audio.stop()
                } label: {
                    HStack(spacing: 5) {
                        if audio.connecting {
                            ProgressView().controlSize(.small).tint(.primary).accessibilityHidden(true)
                        } else {
                            Image(systemName: "waveform").foregroundStyle(Color.zest).accessibilityHidden(true)
                        }
                        Text(audio.connecting ? "Cancel" : "Stop")
                    }
                    .padding(.horizontal, 12).frame(minHeight: 40).background(Color.milk, in: Capsule())
                }.buttonStyle(.plain).font(.display(15))
                    .accessibilityLabel(audio.connecting ? "Cancel" : "Stop")
                    .accessibilityIdentifier("voice-stop")
            } else if audio.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button { micDialog = true } label: {
                    Label("Talk", systemImage: "waveform").font(.display(14, weight: .medium))
                        .foregroundStyle(.white).padding(.horizontal, 15).frame(height: 40).background(Color.ink, in: Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("ebb-talk")
            } else {
                Button { submit() } label: {
                    Image(systemName: "arrow.up").font(.system(size: 20, weight: .medium))
                        .foregroundStyle(.white).frame(width: 41, height: 41).background(Color.ink, in: Circle())
                }.buttonStyle(.plain).accessibilityLabel("Save response").accessibilityIdentifier("ebb-send")
            }
        }
        .padding(.horizontal, 24).padding(.vertical, 19)
        .background(.white, in: .rect(topLeadingRadius: 20, topTrailingRadius: 20))
        .overlay { UnevenRoundedRectangle(topLeadingRadius: 20, topTrailingRadius: 20).stroke(.black.opacity(0.1)) }
    }

    private var archived: some View {
        VStack(spacing: 0) {
            TopBar()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(spacing: 7) {
                        Text(entry.date.formatted(date: .long, time: .omitted)).font(.display(14, weight: .regular))
                        Text("Process thoughts and emotions").font(.display(23)).multilineTextAlignment(.center)
                    }.frame(maxWidth: .infinity).padding(.bottom, 28)
                    ForEach(entry.answers.indices, id: \.self) { i in
                        Label("Ebb", systemImage: "circle.fill").font(.display(15)).foregroundStyle(Color.zest)
                        Text(Conversation.prompts[i]).lineSpacing(4)
                        Label("You", systemImage: "circle.fill").font(.display(15)).foregroundStyle(Color.action)
                        Text(entry.answers[i]).lineSpacing(4).textSelection(.enabled)
                    }
                }.padding(24)
            }
        }.background(LinearGradient(colors: [Color(hex: 0xffebca), .white], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.23)))
    }

    private var optionsSheet: some View {
        VStack(spacing: 10) {
            LinkRow("text.book.closed", "Reflection history") { options = false; store.open(.reflections) }
                .accessibilityIdentifier("ebb-history")
            Divider()
            LinkRow("waveform", "Voice", value: voiceNames[store.journal.ebbVoice]) {
                selectedVoice = store.journal.ebbVoice
                openVoiceAfterDismiss = true
                options = false
            }.accessibilityIdentifier("ebb-voice")
            Toggle("Read prompts aloud", isOn: $store.journal.spokenPrompts).font(.display(16)).tint(.action)
                .padding(.vertical, 10)
            LinkRow("info.circle", "About Ebb") { openAboutAfterDismiss = true; options = false }
            LinkRow("questionmark.circle", "Support") { options = false; store.open(.contact) }
        }.padding(24).presentationDetents([.height(406), .large]).presentationDragIndicator(.visible)
    }

    private let voiceNames = ["Smooth and sweet", "Bright and energetic", "Relaxed and steady"]

    private var speakerSheet: some View {
        VStack(spacing: 17) {
            HStack {
                Spacer()
                SymbolButton("xmark", "Close") { voiceSheet = false }
            }.overlay { Text("Change Ebb’s voice").font(.display(19)) }
            TabView(selection: $selectedVoice) {
                ForEach(voiceNames.indices, id: \.self) { index in
                    VStack(spacing: 20) {
                        EbbFace(voice: index).frame(width: 185, height: 185)
                        Text(voiceNames[index]).font(.display(18))
                        Button("Preview voice") {
                            store.player.pause()
                            audio.speak("What’s on your mind today?", voice: index)
                        }.font(.display(15, weight: .medium)).accessibilityIdentifier("voice-preview")
                    }.padding(.bottom, 42).tag(index)
                }
            }.tabViewStyle(.page(indexDisplayMode: .always)).indexViewStyle(.page(backgroundDisplayMode: .always))
            PrimaryButton("Select voice") {
                store.journal.ebbVoice = selectedVoice
                voiceSheet = false
            }.accessibilityIdentifier("voice-select")
        }.padding(22).presentationDetents([.height(565), .large]).onDisappear { audio.stop() }
    }

    private var micSheet: some View {
        ZStack {
            Color.black.opacity(0.34).ignoresSafeArea()
            ViewThatFits(in: .vertical) {
                micInvitation
                ScrollView { micInvitation }
            }
            .frame(maxWidth: 402)
            .background(.white, in: .rect(cornerRadius: 23))
            .clipShape(.rect(cornerRadius: 23))
            .padding(.horizontal, 24).padding(.vertical, 10)
        }
        .presentationDetents([.large])
        .presentationBackground(.clear)
        .presentationDragIndicator(.hidden)
    }

    private var micInvitation: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                LinearGradient(colors: [Color(hex: 0xff7c26), Color(hex: 0xff9db5)],
                               startPoint: .top, endPoint: .bottom)
                EbbFace(voice: store.journal.ebbVoice)
                    .frame(width: 203, height: 203).offset(y: 78)
                Label("Let me think out loud.", systemImage: "waveform")
                    .font(.display(16, weight: .medium)).symbolRenderingMode(.multicolor)
                    .padding(.horizontal, 21).padding(.vertical, 14)
                    .background(.white, in: .rect(cornerRadius: 16)).shadow(radius: 6, y: 3)
                    .frame(maxHeight: .infinity, alignment: .top).padding(.top, 25)
            }.frame(height: 194).clipped().accessibilityHidden(true)
            VStack(spacing: 13) {
                Text("Talk it out with Ebb").font(.display(22))
                Text("Speak in English and review the transcript before saving. You can change your words or switch to typing at any time.")
                    .font(.display(16, weight: .regular)).lineSpacing(3)
                Text(store.isTest ? "This preview uses a sample. The microphone stays off." :
                     "Speech needs on-device recognition. If it’s unavailable, you can type instead.")
                    .font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                Button("See how voice works") { tour = true }
                    .buttonStyle(.plain).underline().font(.display(15, weight: .medium)).frame(minHeight: 39)
                    .accessibilityIdentifier("voice-tour")
                PrimaryButton(store.isTest ? "Start sample session" : "Enable mic access") {
                    beginAfterDismiss = true
                    micDialog = false
                }.accessibilityIdentifier("voice-start")
                OutlineButton("Text instead") { micDialog = false; composing = true }.accessibilityIdentifier("ebb-text")
            }
            .multilineTextAlignment(.center).padding(20)
        }
    }

    private func submit() {
        let text = audio.draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !ready else { return }
        audio.stop()
        rateVoice = false
        entry.answers.append(text)
        entry.recommendation = Conversation.suggest(entry.answers.joined(separator: " "))
        audio.draft = ""
        composing = false
        save()
        if store.journal.spokenPrompts {
            store.player.pause()
            audio.speak(prompt, voice: store.journal.ebbVoice)
        }
    }

    private func save() {
        var conversations = store.journal.conversations
        conversations.removeAll { $0.id == entry.id }
        conversations.insert(entry, at: 0)
        store.journal.conversations = conversations
    }

    private func newConversation() {
        audio.stop()
        rateVoice = false
        showFeedback = false
        entry = Conversation()
        audio.draft = ""
        audio.message = nil
    }
}

private struct VoiceWalkthrough: View {
    @EnvironmentObject private var store: PracticeStore
    var end: () -> Void
    @State private var step = 0
    private let tips = [
        ("Need a pause?", "Use the microphone button to mute or resume. Stop ends transcription and leaves the words in your draft."),
        ("Review your words", "Change the draft before sending. Nothing is recorded to a file. Only answers you choose to save appear in history."),
        ("Find your options", "Open the menu to choose a prompt voice, review past reflections, or learn how the local journal works.")
    ]

    private var dim: Color { Color(white: step == 3 ? 0.63 : 0.31) }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0xfe95ca), Color(hex: 0xffb477), .white],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            EbbFace(voice: store.journal.ebbVoice).frame(width: 244, height: 244)
                .accessibilityHidden(true)
            Color.black.opacity(step == 3 ? 0.36 : 0.70).ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: 13) {
                HStack {
                    Image(systemName: "ellipsis").frame(width: 42, height: 42).background(.white, in: Circle())
                        .colorMultiply(step == 2 ? .white : dim)
                        .accessibilityHidden(true)
                    Spacer()
                    Text("Preview · Microphone off").font(.display(13)).foregroundStyle(.white)
                    Spacer()
                    SymbolButton("xmark", "Close walkthrough", dark: true, filled: false) { end() }
                        .accessibilityIdentifier("voice-tour-close")
                }
                if step == 2 { tip }
                Spacer(minLength: 0)
                if step < 2 { tip }
                if step == 3 {
                    VStack(spacing: 14) {
                        Text("Read future prompts aloud?").font(.display(20))
                        Text("You’ll still decide when to turn on the microphone.")
                            .font(.display(15, weight: .regular)).multilineTextAlignment(.center)
                        PrimaryButton("Read prompts aloud") {
                            store.journal.spokenPrompts = true
                            end()
                        }.accessibilityIdentifier("voice-tour-enable")
                        OutlineButton("I’ll decide later") { end() }.accessibilityIdentifier("voice-tour-later")
                    }.padding(19).background(.white, in: .rect(cornerRadius: 20))
                } else {
                    HStack(spacing: 12) {
                        Text("Talk or type").font(.display(15, weight: .regular))
                            .padding(.horizontal, 10).frame(height: 42)
                            .background(.white, in: Capsule()).colorMultiply(step == 1 ? .white : dim)
                        Spacer()
                        Image(systemName: "mic.fill").frame(width: 42, height: 42).background(Color.milk, in: Circle())
                            .colorMultiply(step == 0 ? .white : dim)
                        Text("Stop").font(.display(15)).padding(.horizontal, 20).frame(height: 42)
                            .background(Color.milk, in: Capsule()).colorMultiply(dim)
                    }.padding(14).background(dim, in: .rect(cornerRadius: 18)).accessibilityHidden(true)
                }
            }.padding(16)
        }.foregroundStyle(Color.ink)
    }

    private var tip: some View {
        let content = tips[min(step, tips.count - 1)]
        return VStack(alignment: .leading, spacing: 10) {
            Text(content.0).font(.display(18))
            Text(content.1).font(.display(15, weight: .regular)).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Text("\(step + 1) of 3").font(.display(14, weight: .medium))
                    .accessibilityIdentifier("voice-tip-number")
                if step > 0 {
                    SymbolButton("chevron.left", "Previous tip", dark: true, filled: false) { step -= 1 }
                }
                Spacer()
                Button(step == 2 ? "Get started" : "Next") { step += 1 }
                    .buttonStyle(.plain).font(.display(16)).padding(.horizontal, 24)
                    .frame(minWidth: 109, minHeight: 46).background(Color.action, in: Capsule())
                    .accessibilityIdentifier("voice-tip-next")
            }
        }
        .padding(17).foregroundStyle(.white).background(Color.midnight, in: .rect(cornerRadius: 18))
    }
}

struct ReflectionsView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var pending: UUID?
    @State private var confirm = false

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Reflection history")
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if store.journal.conversations.isEmpty && store.journal.reflections.isEmpty {
                        EmptyShelf(art: .orbit, title: "Reflect at your own pace", message: "Your saved notes and guided reflections appear here.")
                    }
                    ForEach(store.journal.conversations) { entry in
                        tile("Process thoughts and emotions", entry.answers.first ?? "", entry.date, entry.id) {
                            store.open(.conversation(entry.id))
                        }
                    }
                    ForEach(store.journal.reflections) { entry in
                        tile(Reflection.labels[entry.mood], entry.note, entry.date, entry.id, tap: nil)
                    }
                    PrimaryButton("New check-in") { store.open(.checkIn) }.accessibilityIdentifier("new-note")
                }.padding(24)
            }
        }
        .background(LinearGradient(colors: [.milk, Color(hex: 0xffc8d8), Color(hex: 0xffb488)], startPoint: .top, endPoint: .bottom))
        .fullScreenCover(isPresented: $confirm, onDismiss: { pending = nil }) {
            PracticeDecision(title: "Delete this reflection?",
                             detail: "This removes the saved text from this device. You won’t be able to reopen it or refer back to it later.",
                             primary: "Delete reflection", removesItem: true) {
                guard let pending else { return }
                store.journal.conversations.removeAll { $0.id == pending }
                store.journal.reflections.removeAll { $0.id == pending }
            }
        }
    }

    private func tile(_ title: String, _ message: String, _ date: Date, _ id: UUID, tap: (() -> Void)?) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(title).font(.display(16))
                Spacer()
                Menu {
                    Button("Delete", systemImage: "trash", role: .destructive) { pending = id; confirm = true }
                } label: { Image(systemName: "ellipsis").font(.headline).frame(width: 44, height: 36) }
                    .buttonStyle(.plain).accessibilityLabel("Reflection actions").accessibilityIdentifier("reflection-options")
            }
            if let tap {
                Button(action: tap) {
                    Text(message).multilineTextAlignment(.leading).lineLimit(6).lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("reflection-open")
            } else if !message.isEmpty { Text(message).lineSpacing(4).textSelection(.enabled) }
            Label(date.formatted(date: .abbreviated, time: .omitted), systemImage: "calendar").font(.display(13, weight: .regular))
        }
        .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 17)
        .background(.white, in: .rect(cornerRadius: 17)).shadow(color: .black.opacity(0.08), radius: 3, y: 2)
    }
}
