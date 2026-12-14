import SwiftUI
import UniformTypeIdentifiers

struct AssistantResponse: View {
    @EnvironmentObject private var desk: ChatDesk
    let message: ChatMessage
    let latest: Bool
    @State private var copied = false
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !message.text.isEmpty { ReplyMarkdown(text: message.text) }
            if let links = message.references, !links.isEmpty {
                Button { desk.panel = .sources(message.id) } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "doc.text.magnifyingglass")
                        Text(links.count == 1 ? "1 source passage" : "\(links.count) source passages")
                        Image(systemName: "chevron.right").font(.caption2.bold())
                    }.font(.footnote.weight(.medium)).foregroundStyle(Clay.quiet)
                        .padding(.horizontal, 12).padding(.vertical, 9).background(Clay.bubble, in: Capsule())
                }
                .accessibilityIdentifier(latest ? "answer.sources" : "answer.previous-sources")
            }
            if let item = message.artifact {
                Button { desk.panel = .artifact(message.id) } label: {
                    HStack(spacing: 15) {
                        Image(systemName: item.title == "Study cards" ? "rectangle.on.rectangle" :
                              item.title == "Email draft" ? "envelope" : "doc.on.doc").font(.title3)
                            .frame(width: 45, height: 50).background(Clay.bubble, in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.title).font(.body.weight(.medium)).lineLimit(1)
                            Text(item.title == "Study cards" ? "Open practice deck" : "Artifact · Version \(item.revisions.count)")
                                .font(.footnote).foregroundStyle(Clay.quiet)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Clay.quiet)
                    }.padding(13).background(Clay.card, in: RoundedRectangle(cornerRadius: 15))
                        .overlay(RoundedRectangle(cornerRadius: 15).stroke(.primary.opacity(0.06)))
                        .shadow(color: .black.opacity(0.045), radius: 9, y: 4)
                }.accessibilityIdentifier("answer.artifact")
            }
            switch message.state {
            case .streaming:
                HStack(spacing: 9) {
                    ClayBurst().frame(width: 24, height: 24)
                    Text("Writing…").font(.footnote).foregroundStyle(Clay.quiet).accessibilityIdentifier("answer.streaming")
                }
            case .stopped: state("Response stopped", "stop.circle")
            case .interrupted: state("Response interrupted", "exclamationmark.circle")
            case .failed: state(message.failure ?? "Couldn’t complete the response", "exclamationmark.triangle")
            case .ready: EmptyView()
            }
            if message.state != .streaming {
                actions
                if latest {
                    HStack {
                        ClayBurst().frame(width: 29, height: 29)
                        Spacer()
                        Text("Answers can contain mistakes.\nPlease double-check results.")
                            .font(.footnote).foregroundStyle(Clay.ink.opacity(0.88)).lineSpacing(2).multilineTextAlignment(.trailing)
                    }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private func state(_ text: String, _ symbol: String) -> some View {
        Label(text, systemImage: symbol).font(.footnote).foregroundStyle(Clay.quiet)
            .accessibilityIdentifier("answer." + message.state.rawValue)
    }

    private var actions: some View {
        HStack(spacing: 0) {
            if !message.text.isEmpty {
                let copyDone = copied && desk.notice == "Message copied"
                control(copyDone ? "checkmark" : "doc.on.doc", "Copy", "copy", selected: copyDone) {
                    copied = true
                    desk.copy(message.text)
                }.onChange(of: desk.notice) { _, value in if value == nil { copied = false } }
                control("square.and.arrow.up", "Share", "share") { desk.panel = .proposal(message.text) }
                control("play", "Read aloud", "speak") { desk.speak(message.text) }
                control(message.reaction == true ? "hand.thumbsup.fill" : "hand.thumbsup", "Helpful", "positive",
                        selected: message.reaction == true) {
                    desk.changeMessage(message.id) { $0.reaction = $0.reaction == true ? nil : true }
                }
                control(message.reaction == false ? "hand.thumbsdown.fill" : "hand.thumbsdown", "Unhelpful", "negative",
                        selected: message.reaction == false) {
                    desk.changeMessage(message.id) { $0.reaction = $0.reaction == false ? nil : false }
                }
            }
            if latest && desk.book.active?.archived == false {
                control("arrow.clockwise", "Retry", "retry") { desk.send(retry: true) }
            }
            if message.state == .ready && message.artifact == nil && !message.text.isEmpty {
                control("doc.badge.plus", "Save artifact", "save") {
                    desk.changeMessage(message.id) { item in
                        item.artifact = ChatArtifact(title: "Response", revisions: [item.text])
                    }
                }
            }
        }
    }

    private func control(_ icon: String, _ label: String, _ key: String, selected: Bool = false,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16)).foregroundStyle(Clay.quiet).frame(width: 35, height: 42)
                .contentShape(Rectangle())
        }.accessibilityLabel(label).accessibilityIdentifier("answer." + key)
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct ReplyMarkdown: View {
    @EnvironmentObject private var desk: ChatDesk
    let text: String
    @ScaledMetric(relativeTo: .body) private var bodySize: CGFloat = 18

    var body: some View {
        VStack(alignment: .leading, spacing: 21) {
            ForEach(ReplyBlock.parse(text)) { part in
                switch part.kind {
                case .heading(let level):
                    inline(part.text).font(.system(size: level <= 1 ? 26 : level == 2 ? 22 : 20, weight: .semibold, design: .serif))
                        .accessibilityAddTraits(.isHeader)
                case .paragraph:
                    inline(part.text)
                case .bullet(let marker):
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        if marker == "•" {
                            Circle().fill(Clay.ink)
                                .frame(width: bodySize * 0.36, height: bodySize * 0.36)
                                .alignmentGuide(.firstTextBaseline) { size in size.height * 1.55 }
                                .accessibilityHidden(true)
                        } else {
                            Text(marker).monospacedDigit()
                        }
                        inline(part.text)
                    }
                    .padding(.leading, 10)
                case .quote:
                    HStack(spacing: 12) {
                        RoundedRectangle(cornerRadius: 2).fill(Clay.quiet.opacity(0.45)).frame(width: 3)
                        inline(part.text).italic()
                    }.fixedSize(horizontal: false, vertical: true)
                case .code(let language):
                    code(part.text, language: language)
                case .table(let data):
                    table(data, source: part.text)
                case .divider: Divider()
                }
            }
        }
        .font(.system(size: bodySize, design: .serif)).lineSpacing(5)
        .tint(Clay.coral)
        .environment(\.openURL, OpenURLAction { url in
            guard ReplyBlock.webLink(url) else { return .discarded }
            desk.panel = .link(url)
            return .handled
        })
    }

    private func inline(_ string: String) -> some View {
        let parsed = try? AttributedString(markdown: string, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))
        return Text(parsed ?? AttributedString(string)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
    }

    private func table(_ data: ReplyBlock.Table, source: String) -> some View {
        let widths = data.columns.indices.map { i -> CGFloat in
            let longest = data.rows.map { $0[i].count }.max() ?? 0
            return CGFloat(min(27, max(9, longest + 3))) * bodySize * 0.46
        }
        return VStack(spacing: 0) {
            HStack {
                Text("\(data.rows.count - 1) rows").foregroundStyle(Clay.quiet)
                Spacer()
                Button {
                    desk.copy(source, label: "Table copied")
                } label: {
                    Label("Copy table", systemImage: "doc.on.doc")
                }
                .accessibilityIdentifier("answer.copyTable")
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 13).padding(.vertical, 11)
            Divider()
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(data.rows.indices, id: \.self) { index in
                        if index > 0 { Divider() }
                        tableRow(data, index: index, widths: widths)
                    }
                }
                .frame(minWidth: widths.reduce(0, +) + CGFloat(widths.count) * 22, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Clay.bubble, in: RoundedRectangle(cornerRadius: 14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func tableRow(_ data: ReplyBlock.Table, index: Int, widths: [CGFloat]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(data.columns.indices, id: \.self) { column in
                let style = data.columns[column]
                let alignment: Alignment = style == .leading ? .leading : style == .center ? .center : .trailing
                let value = data.rows[index][column]
                inline(value.isEmpty ? "—" : value)
                    .font(.system(size: bodySize * 0.86, weight: index == 0 ? .semibold : .regular))
                    .monospacedDigit()
                    .multilineTextAlignment(style == .leading ? .leading : style == .center ? .center : .trailing)
                    .frame(width: widths[column], alignment: alignment)
                    .padding(.horizontal, 11).padding(.vertical, 9)
                    .accessibilityLabel(index == 0 ? value : data.rows[0][column] + ", " + (value.isEmpty ? "Empty" : value))
                    .accessibilityIdentifier("answer.cell.\(index).\(column)")
            }
        }
        .background(index == 0 ? Clay.quiet.opacity(0.08) : Color.clear)
    }

    private func code(_ text: String, language: String) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text(language.isEmpty ? "Code" : language).foregroundStyle(Clay.quiet).lineLimit(1)
                Spacer()
                Button { desk.copy(text, label: "Code copied") } label: { Label("Copy", systemImage: "doc.on.doc") }
                    .accessibilityIdentifier("answer.copyCode")
            }.font(.system(size: 13, weight: .medium)).padding(13)
            Divider()
            ScrollView(.horizontal) {
                Text(verbatim: text).font(.system(size: 14, design: .monospaced)).textSelection(.enabled)
                    .fixedSize(horizontal: true, vertical: true).padding(14)
            }
        }.frame(maxWidth: .infinity).background(Clay.bubble, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct MarkdownDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String
    init(_ text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents,
              let content = String(data: bytes, encoding: .utf8) else { throw ChatError.format }
        text = content
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

struct ArtifactPanel: View {
    @EnvironmentObject private var desk: ChatDesk
    @Environment(\.dismiss) private var dismiss
    let messageID: UUID
    @State private var draft = ""
    @State private var editing = false
    @FocusState private var editorFocused: Bool
    @State private var cursor: TextSelection?
    @State private var exporting = false
    @State private var version = 0
    @State private var concise = false
    private var visibleText: String {
        guard concise, let mail = EmailPreview(draft) else { return draft }
        return mail.value(short: true)
    }
    @State private var message: String?
    private var artifact: ChatArtifact? { desk.book.active?.messages.first { $0.id == messageID }?.artifact }

    var body: some View {
        NavigationStack {
            if let item = artifact {
                VStack(alignment: .leading, spacing: 9) {
                    if let message {
                        Text(message).font(.footnote).foregroundStyle(Clay.quiet).padding(.horizontal)
                            .accessibilityIdentifier("artifact.status")
                    }
                    if editing {
                        editor
                    } else {
                        actions(item)
                        ScrollView {
                            if item.title == "Study cards", let deck = StudyDeck(draft) {
                                StudyPractice(deck: deck).id(version)
                            } else if item.title == "Email draft", let mail = EmailPreview(draft) {
                                MailDraftPreview(mail: mail, use: save, short: $concise).id(version)
                            } else if item.title.hasPrefix("List ·") {
                                Text(verbatim: draft).font(.system(size: 15, design: .monospaced)).textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading).padding(19)
                            } else {
                                ReplyMarkdown(text: draft).frame(maxWidth: .infinity, alignment: .leading).padding(19)
                            }
                        }
                        .background(item.title == "Study cards" && StudyDeck(draft) != nil
                                    ? Color(red: 0.145, green: 0.144, blue: 0.14) : Clay.paper)
                    }
                }
                .onAppear { version = max(0, item.revisions.count - 1); draft = item.content }
                .onChange(of: version) { _, _ in concise = false; message = nil }
                .navigationTitle(item.title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(editing ? "Cancel" : "Close") {
                            if editing {
                                cursor = nil
                                draft = item.revisions.indices.contains(version) ? item.revisions[version] : item.content
                                editorFocused = false
                                editing = false
                            } else { dismiss() }
                        }.accessibilityIdentifier("artifact.close")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(editing ? "Save" : "Edit") {
                            cursor = nil
                            if editing {
                                editorFocused = false
                                save(draft)
                            } else {
                                draft = visibleText
                                concise = false
                                message = nil
                            }
                            editing.toggle()
                        }.disabled(editing && draft.trimmed.isEmpty).accessibilityIdentifier("artifact.edit")
                    }
                }
                .interactiveDismissDisabled(editing)
                .fileExporter(isPresented: $exporting, document: MarkdownDocument(visibleText), contentType: .plainText,
                              defaultFilename: item.title.replacingOccurrences(of: "/", with: "-")) { result in
                    switch result {
                    case .success: message = "Export complete"
                    case .failure(let error): message = error.localizedDescription
                    }
                }
            }
        }
    }

    private func moveCursor(toEnd: Bool) {
        cursor = TextSelection(insertionPoint: toEnd ? draft.endIndex : draft.startIndex)
        editorFocused = true
    }

    private var editor: some View {
        VStack(spacing: 0) {
            TextEditor(text: $draft, selection: $cursor)
                .font(.system(size: 16, design: .monospaced))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($editorFocused)
                .accessibilityLabel("Artifact text")
                .accessibilityIdentifier("artifact.editor")
                .padding(.horizontal, 12)
                .task {
                    await Task.yield()
                    if !Task.isCancelled && editing { moveCursor(toEnd: true) }
                }
            Divider()
            HStack(spacing: 4) {
                Button { moveCursor(toEnd: false) } label: {
                    Image(systemName: "arrow.up.to.line").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Go to beginning").accessibilityIdentifier("artifact.start")
                Button { moveCursor(toEnd: true) } label: {
                    Image(systemName: "arrow.down.to.line").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Go to end").accessibilityIdentifier("artifact.end")
                Spacer()
                Text("\(draft.count) characters").font(.footnote.monospacedDigit()).foregroundStyle(Clay.quiet)
                Spacer()
                if editorFocused {
                    Button { editorFocused = false } label: {
                        Image(systemName: "keyboard.chevron.compact.down").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Hide keyboard").accessibilityIdentifier("artifact.hideKeyboard")
                } else {
                    Button { editorFocused = true } label: {
                        Image(systemName: "keyboard").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Show keyboard").accessibilityIdentifier("artifact.showKeyboard")
                }
            }
            .font(.system(size: 17, weight: .medium))
            .padding(.horizontal, 12)
            .background(Clay.paper)
        }
    }

    private func save(_ text: String) {
        desk.changeMessage(messageID) { $0.artifact?.revise(text) }
        draft = text
        concise = false
        version = max(0, (artifact?.revisions.count ?? 1) - 1)
    }

    private func actions(_ item: ChatArtifact) -> some View {
        HStack(spacing: 20) {
            Menu {
                ForEach(item.revisions.indices.reversed(), id: \.self) { i in
                    Button("Version \(i + 1)") { version = i; draft = item.revisions[i]; concise = false; message = nil }
                }
            } label: { Label("Version \(version + 1)", systemImage: "clock.arrow.circlepath") }
                .accessibilityLabel("Version \(version + 1)")
                .accessibilityIdentifier("artifact.versions")
            Spacer()
            Button { UIPasteboard.general.string = visibleText; message = "Copied" } label: { Image(systemName: "doc.on.doc") }
                .accessibilityLabel("Copy artifact")
            if desk.book.active?.temporary == false {
                Button {
                    do {
                        let name = try desk.workspaceDisk().saveCopy(title: item.title, text: visibleText)
                        message = "Saved \(name) in Settings → Local exports."
                    } catch { message = error.localizedDescription }
                } label: { Image(systemName: "square.and.arrow.down") }
                    .accessibilityLabel("Save local copy").accessibilityIdentifier("artifact.local")
            }
            Button { exporting = true } label: { Image(systemName: "square.and.arrow.up") }
                .accessibilityLabel("Export artifact").accessibilityIdentifier("artifact.export")
        }.font(.system(size: 16, weight: .medium)).padding(.horizontal, 20).padding(.vertical, 11)
    }
}
