import SwiftUI

struct ConversationRoot: View {
    @EnvironmentObject private var desk: ChatDesk
    var body: some View {
        ZStack(alignment: .top) {
            if desk.history {
                ConversationLibrary().transition(.move(edge: .leading))
            } else if let thread = desk.book.active {
                ConversationPage(thread: thread).id(thread.id)
            }
            if let notice = desk.notice {
                HStack(spacing: 11) {
                    Image(systemName: "list.clipboard").font(.system(size: 17))
                    Text(notice).font(.system(size: 14, weight: .medium)).accessibilityIdentifier("chat.notice")
                    Spacer()
                    Button { desk.notice = nil } label: {
                        Image(systemName: "xmark").frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                        .accessibilityLabel("Dismiss message").accessibilityIdentifier("notice.close")
                }.padding(.leading, 16).padding(.trailing, 5).padding(.vertical, 5)
                    .background(Clay.card.opacity(0.50), in: RoundedRectangle(cornerRadius: 15))
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 15))
                    .shadow(color: .black.opacity(0.09), radius: 18, y: 5)
                    .frame(maxWidth: 820)
                    .padding(.horizontal, 13).padding(.top, 1).transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Clay.ink).background(Clay.paper.ignoresSafeArea()).buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.24), value: desk.history)
        .animation(.easeInOut(duration: 0.20), value: desk.notice)
        .sheet(item: $desk.panel) { panel in
            switch panel {
            case .models: EnginePanel()
            case .prompt(let id): ExpandedPrompt(threadID: id)
            case .attachments: AttachmentPanel()
            case .file(let file): FilePreview(file: file)
            case .project: MoveChatPanel()
            case .tools: ToolsPanel()
            case .voice: VoicePanel()
            case .settings: LocalPreferences()
            case .artifact(let id): ArtifactPanel(messageID: id)
            case .sources(let id): ChatSources(messageID: id)
            case .proposal(let text): ProposalPanel(text: text)
            case .link(let link): LinkPanel(url: link)
            }
        }
    }
}

struct ClayCircle: View {
    let image: String
    var body: some View {
        Image(systemName: image).font(.system(size: 18, weight: .medium)).frame(width: 46, height: 46)
            .background(Clay.card, in: Circle())
            .shadow(color: .black.opacity(0.065), radius: 14, y: 6)
            .overlay(Circle().stroke(.white.opacity(0.20)))
    }
}

/// Each retry stays reachable from its original prompt. The newest attempt
/// opens first, including after a background reply or an app relaunch.
private struct ResponseHistory: View {
    let turn: ChatTurn
    let latest: Bool
    @State private var selection: UUID?

    var body: some View {
        let replies = turn.attempts
        if let last = replies.last {
            let index = selection.flatMap { id in replies.firstIndex { $0.id == id } } ?? (replies.count - 1)
            let message = replies[index]
            VStack(alignment: .leading, spacing: 6) {
                AssistantResponse(message: message, latest: latest && message.id == last.id)
                    .id(message.id)
                if replies.count > 1 && last.state != .streaming {
                    let scope = latest ? "answer.attempt" : "history.attempt." + turn.id.uuidString
                    HStack(spacing: 2) {
                        Button {
                            if index > 0 { selection = replies[index - 1].id }
                        } label: {
                            Image(systemName: "chevron.left").frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .disabled(index == 0)
                        .accessibilityLabel("Show previous response").accessibilityIdentifier(scope + ".previous")
                        Text("\(index + 1) / \(replies.count)")
                            .monospacedDigit()
                            .accessibilityLabel("Response \(index + 1) of \(replies.count)")
                            .accessibilityIdentifier(scope + ".count")
                        Button {
                            if index + 1 < replies.count { selection = replies[index + 1].id }
                        } label: {
                            Image(systemName: "chevron.right").frame(width: 44, height: 44).contentShape(Rectangle())
                        }
                        .disabled(index + 1 == replies.count)
                        .accessibilityLabel("Show next response").accessibilityIdentifier(scope + ".next")
                    }
                    .buttonStyle(.plain)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Clay.quiet)
                }
            }
            .onChange(of: last.id) { _, _ in selection = nil }
        }
    }
}

private struct ConversationPage: View {
    @EnvironmentObject private var desk: ChatDesk
    let thread: ChatThread
    @State private var rename = false
    @State private var deleting = false
    @State private var title = ""
    @FocusState private var typing: Bool
    @State private var follow = true
    @State private var cursor: TextSelection?

    var body: some View {
        VStack(spacing: 0) {
            if thread.messages.isEmpty {
                header
                greeting
            } else {
                transcript.safeAreaInset(edge: .top, spacing: 0) {
                    header.background {
                        LinearGradient(colors: [Clay.paper.opacity(0.91), Clay.paper.opacity(0.65), Clay.paper.opacity(0)],
                                       startPoint: .top, endPoint: .bottom)
                            .ignoresSafeArea(edges: .top)
                            .allowsHitTesting(false)
                    }
                }
            }
            if thread.archived {
                Button("Restore chat") { desk.edit { $0.archived = false } }
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                    .background(Clay.card, in: Capsule()).padding(18)
            } else { composer }
        }
        .frame(maxWidth: 820)
        .alert("Rename chat", isPresented: $rename) {
            TextField("Title", text: $title)
            Button("Cancel", role: .cancel) {}
            Button("Save") { desk.edit { $0.title = title.trimmed } }.disabled(title.trimmed.isEmpty)
        }
        .alert("Delete this chat?", isPresented: $deleting) {
            Button("Cancel", role: .cancel) {}
            Button("Delete chat", role: .destructive) { desk.delete(thread.id) }
        } message: { Text("Its messages, attachments and artifact versions will be removed from this device.") }
    }

    private var header: some View {
        ZStack {
            HStack {
                Button { typing = false; desk.history = true } label: { ClayCircle(image: "line.3.horizontal.decrease") }
                    .accessibilityLabel("Chat history").accessibilityIdentifier("chat.history")
                    .keyboardShortcut("h", modifiers: .command)
                Spacer()
                if thread.messages.isEmpty && !thread.draft.canSend {
                    Button { desk.compose(temporary: !thread.temporary) } label: {
                        ClayCircle(image: thread.temporary ? "bubble.left.fill" : "theatermasks")
                    }.accessibilityLabel(thread.temporary ? "Leave temporary chat" : "Start temporary chat")
                        .accessibilityIdentifier("chat.private")
                } else {
                    HStack(spacing: 0) {
                        Button { desk.compose() } label: {
                            Image(systemName: "plus.bubble.fill").frame(width: 43, height: 44).contentShape(Rectangle())
                        }
                            .accessibilityLabel("New chat").accessibilityIdentifier("chat.new")
                            .keyboardShortcut("n", modifiers: .command)
                        Menu {
                            if !thread.temporary {
                                Button(thread.starred ? "Unstar" : "Star", systemImage: thread.starred ? "star.slash" : "star") {
                                    desk.edit { $0.starred.toggle() }
                                }
                                Button("Rename", systemImage: "pencil") { title = thread.title; rename = true }
                                Button("Move to project", systemImage: "folder") { desk.panel = .project }
                                Button(thread.archived ? "Restore" : "Archive", systemImage: "archivebox") {
                                    if thread.archived { desk.edit { $0.archived = false } }
                                    else { desk.archive(thread.id) }
                                }
                            }
                            Button("Settings", systemImage: "gearshape") { desk.panel = .settings }
                            Button("Delete", systemImage: "trash", role: .destructive) { deleting = true }
                        } label: { Image(systemName: "ellipsis").frame(width: 43, height: 44).contentShape(Rectangle()) }
                            .accessibilityLabel("Chat options").accessibilityIdentifier("chat.options")
                    }.font(.system(size: 17, weight: .medium)).padding(.horizontal, 3).frame(height: 45)
                        .background(Clay.card, in: Capsule()).shadow(color: .black.opacity(0.065), radius: 14, y: 6)
                }
            }
            if thread.messages.isEmpty {
                model.font(.system(size: 18, weight: .medium, design: .serif)).lineLimit(1).minimumScaleFactor(0.75)
                    .frame(maxWidth: thread.draft.canSend ? 142 : 178)
            } else if thread.temporary {
                Text("Temporary").font(.footnote.weight(.medium)).foregroundStyle(Clay.quiet)
            }
        }.padding(.horizontal, 16).padding(.bottom, 7).padding(.top, 1)
    }

    private var model: some View {
        Button { typing = false; desk.panel = .models } label: {
            HStack(spacing: 7) {
                Text(thread.engine.rawValue)
                Image(systemName: "chevron.down").font(.system(size: 12, weight: .medium))
            }.contentShape(Rectangle())
        }.accessibilityLabel(thread.engine.rawValue).accessibilityIdentifier("chat.model")
    }

    private var greeting: some View {
        VStack(spacing: 16) {
            Spacer()
            ClayBurst().frame(width: 45, height: 45)
            Text(thread.temporary ? "What’s on your mind?" : "How can I help you \(timeGreeting)?")
                .font(.system(size: 31, weight: .medium, design: .serif))
                .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.78).frame(maxWidth: 338)
                .accessibilityIdentifier("chat.welcome")
            if thread.temporary {
                Text("This chat disappears when you open another conversation.")
                    .multilineTextAlignment(.center).foregroundStyle(Clay.quiet).font(.footnote).padding(.horizontal)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity).padding(.horizontal, 16).contentShape(Rectangle())
        .onTapGesture { typing = false }
    }

    private var timeGreeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: "this morning"
        case 12..<17: "this afternoon"
        case 17..<22: "this evening"
        default: "tonight"
        }
    }

    private var transcript: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(thread.turns) { turn in
                        if let prompt = turn.prompt { userBubble(prompt).padding(.bottom, 26) }
                        if let last = turn.attempts.last {
                            let latest = thread.messages.last?.id == last.id
                            ResponseHistory(turn: turn, latest: latest)
                                .padding(.bottom, latest ? 5 : 26)
                        }
                    }
                    // Scrolling to the end should not add another message gap.
                    Color.clear.frame(height: 1).id("end")
                }.padding(.horizontal, 17).padding(.top, 15)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.containerSize.height + 74 >= geometry.contentSize.height
            } action: { _, atBottom in follow = atBottom }
            .onAppear { reader.scrollTo("end", anchor: .bottom) }
            .onChange(of: thread.messages.count) { _, _ in
                follow = true
                reader.scrollTo("end", anchor: .bottom)
            }
            .onChange(of: thread.messages.last) { _, _ in
                if follow { reader.scrollTo("end", anchor: .bottom) }
            }
            .overlay(alignment: .bottom) {
                if !follow {
                    Button { withAnimation { reader.scrollTo("end", anchor: .bottom) }; follow = true } label: {
                        ClayCircle(image: "arrow.down")
                    }.accessibilityLabel("Jump to latest").accessibilityIdentifier("chat.latest")
                }
            }
        }
    }

    private func userBubble(_ message: ChatMessage) -> some View {
        VStack(alignment: .trailing, spacing: 7) {
            ForEach(message.files) { item in AttachmentChip(item: item, removable: false) }
            if !message.text.isEmpty {
                Text(message.text).font(.system(size: 17)).textSelection(.enabled)
                    .padding(.horizontal, 16).padding(.vertical, 13)
                    .background(Clay.bubble, in: RoundedRectangle(cornerRadius: 21))
                    .contextMenu {
                        Button("Copy", systemImage: "doc.on.doc") { desk.copy(message.text) }
                        Button("Use as draft", systemImage: "pencil") {
                            desk.edit { $0.draft = .init(text: message.text, files: message.files) }
                        }
                    }
            }
        }.padding(.leading, 45).frame(maxWidth: .infinity, alignment: .trailing)
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 13) {
            if !thread.draft.files.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(thread.draft.files) { file in AttachmentChip(item: file, removable: true) }
                    }
                }
            }
            HStack(alignment: .top, spacing: 6) {
                let hint = thread.messages.isEmpty ? "Chat with OpenClaude" : "Reply to OpenClaude"
                TextField("", text: desk.promptText(thread.id), selection: $cursor, axis: .vertical)
                    .font(.system(size: 18)).lineLimit(1...7).focused($typing).autocorrectionDisabled()
                    .overlay(alignment: .leading) {
                        if thread.draft.text.isEmpty {
                            Text(hint).font(.system(size: 17)).foregroundStyle(Clay.quiet)
                                .lineLimit(1).minimumScaleFactor(0.85)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .accessibilityLabel(hint)
                    .accessibilityIdentifier("chat.prompt").padding(.horizontal, 4)
                    .onAppear { cursor = thread.draft.textSelection }
                    .onChange(of: cursor) { _, next in
                        if typing && desk.panel == nil { desk.remember(next, for: thread.id) }
                    }
                    .onChange(of: thread.draft.selection) { _, _ in
                        if !typing { cursor = thread.draft.textSelection }
                    }
                if !thread.draft.text.isEmpty {
                    Button {
                        typing = false
                        desk.flush()
                        desk.panel = .prompt(thread.id)
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 14, weight: .medium)).foregroundStyle(Clay.quiet)
                            .frame(width: 32, height: 30).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Expand prompt").accessibilityIdentifier("chat.expand")
                }
            }
            HStack(spacing: 9) {
                Button { typing = false; desk.panel = .attachments } label: {
                    Image(systemName: "plus").font(.system(size: 20)).frame(width: 38, height: 38)
                        .background(Clay.bubble.opacity(thread.messages.isEmpty ? 0 : 0.8), in: Circle())
                }.accessibilityLabel("Add files and tools").accessibilityIdentifier("chat.plus")
                if !thread.messages.isEmpty {
                    model.font(.system(size: 14, weight: .medium)).lineLimit(1).minimumScaleFactor(0.8)
                        .padding(.horizontal, 13).frame(height: 36).background(Clay.bubble, in: Capsule())
                }
                Spacer(minLength: 0)
                Button { typing = false; desk.panel = .voice } label: {
                    Image(systemName: "mic").font(.system(size: 19)).frame(width: 38, height: 38)
                        .background(Clay.bubble.opacity(thread.messages.isEmpty ? 0 : 0.8), in: Circle())
                }.accessibilityLabel("Dictate").accessibilityIdentifier("chat.mic")
                if thread.streaming {
                    Button { desk.stop(thread.id) } label: {
                        Image(systemName: "stop.fill").font(.system(size: 14)).frame(width: 40, height: 40)
                            .foregroundStyle(Clay.paper).background(Clay.inverted, in: Circle())
                    }.accessibilityIdentifier("chat.stop").accessibilityLabel("Stop response")
                } else if thread.draft.canSend {
                    Button { typing = false; desk.send() } label: {
                        Image(systemName: "arrow.up").font(.system(size: 20, weight: .semibold)).frame(width: 40, height: 40)
                            .foregroundStyle(.white).background(Clay.coral, in: Circle())
                    }.accessibilityLabel("Send").accessibilityIdentifier("chat.send")
                        .keyboardShortcut(.return, modifiers: .command)
                } else {
                    Button { typing = false; desk.panel = .voice } label: {
                        Image(systemName: "waveform").font(.system(size: 20)).frame(width: 40, height: 40)
                            .foregroundStyle(Clay.paper).background(Clay.inverted, in: Circle())
                    }.accessibilityLabel("Voice mode").accessibilityIdentifier("chat.voice")
                }
            }
        }
        .padding(.horizontal, 10).padding(.top, 16).padding(.bottom, 7)
        .background(Clay.card, in: RoundedRectangle(cornerRadius: 25))
        .overlay(RoundedRectangle(cornerRadius: 25).stroke(.primary.opacity(0.04)))
        .shadow(color: .black.opacity(0.075), radius: 16, y: 5)
        .padding(.horizontal, thread.messages.isEmpty ? 13 : 18).padding(.top, 16).padding(.bottom, 1)
    }
}
