import SwiftUI

enum WriterPanel: String, Identifiable {
    case outline = "Quick Search", stats = "Statistics", settings = "Settings", focus = "Focus"
    case commands = "Command Palette", history = "Versions", links = "Wikilinks", find = "Find and Replace"
    case matches = "Choose a Document", images = "Images"
    case export = "Export", author = "Mark As", include = "Content Blocks"
    var id: String { rawValue }
}

struct DraftEditor: View {
    @EnvironmentObject private var store: WriterStore
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var appearance
    @State var draft: Manuscript
    @StateObject private var selection = WriterSelection()
    @State private var preview = false
    @State private var barsHidden = false
    @State private var sourceEdit: WriterSourceEdit?
    @State private var panel: WriterPanel?
    @State private var editingName = false
    @State private var insertingURL = false
    @State private var address = ""
    @State private var linkLabel = ""
    @State private var missing: String?
    @State private var missingParent: UUID?
    @State private var candidates: [Manuscript] = []
    @State private var name = ""
    @State private var baseline: WriterRevision?
    @State private var pending: Task<Void, Never>?
    @State private var dirty = false
    @State private var query = ""
    @State private var replacement = ""
    @State private var selectedRange = NSRange(location: 0, length: 0)
    private var options: WriterOptions { store.library.options }
    private var built: Manuscript { store.library.assemble(draft).document }
    private var stats: WriterStats { WriterStats(preview ? built.text : draft.text, rendered: preview) }

    var body: some View {
        VStack(spacing: 0) {
            if preview {
                WriterPreview(file: $draft, sourceEdit: $sourceEdit, template: options.template, follow: follow)
            } else {
                WriterTextView(file: $draft, options: options, selection: selection,
                               focusOnOpen: draft.text.isEmpty)
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in
                        Task { @MainActor in
                            await Task.yield()
                            selection.adaptToSizeChange()
                        }
                    }
            }
        }
        .background(Color(white: appearance == .dark ? 0.10 : 0.99).ignoresSafeArea())
        .overlay(alignment: .topTrailing) {
            if barsHidden {
                Button {
                    barsHidden = false
                } label: {
                    Image(systemName: "arrow.down.right.and.arrow.up.left")
                        .font(.system(size: 14, weight: .medium))
                        .frame(width: 30, height: 30)
                        .background(.thinMaterial, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("Show Toolbars")
                .accessibilityIdentifier("writer.showBars")
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .padding(.trailing, 4)
            }
        }
        .statusBarHidden(barsHidden)
        .toolbar(barsHidden ? .hidden : .visible, for: .navigationBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.editing && !preview {
                VStack(spacing: 0) {
                    completionBar
                    if !barsHidden { keyboardBar }
                }
            }
            else if sourceEdit == nil && !barsHidden { bottomBar }
        }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(sourceEdit != nil)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Button {
                    show(.outline)
                } label: {
                    Text(draft.stem).font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.primary).lineLimit(1)
                }.buttonStyle(.plain).disabled(sourceEdit != nil).accessibilityIdentifier("writer.outline")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Rename", systemImage: "pencil") { name = draft.name; editingName = true }
                    Button(draft.starred ? "Remove Favorite" : "Favorite", systemImage: "star") { draft.starred.toggle() }
                    if !preview, let target = currentLink {
                        Button("Open Wikilink", systemImage: "arrow.up.forward") { follow(target) }
                            .keyboardShortcut(.return, modifiers: .command)
                    }
                    if !preview {
                        Button("Insert Image", systemImage: "photo") { show(.images) }
                            .keyboardShortcut("i", modifiers: [.shift, .command])
                    }
                    if !barsHidden {
                        Button("Hide Toolbars", systemImage: "arrow.up.left.and.arrow.down.right") {
                            barsHidden = true
                        }
                        .keyboardShortcut("f", modifiers: [.command, .shift])
                        .accessibilityIdentifier("writer.hideBars")
                    }
                    Button("Quick Search", systemImage: "magnifyingglass") { show(.outline) }
                    Button("Find and Replace", systemImage: "text.magnifyingglass") { show(.find) }
                        .keyboardShortcut("f", modifiers: .command)
                    Button("Command Palette", systemImage: "bolt") { show(.commands) }
                    Button("Versions", systemImage: "clock.arrow.circlepath") { show(.history) }
                    Button("Settings", systemImage: "gearshape") { show(.settings) }
                    Button("Export", systemImage: "square.and.arrow.up") { show(.export) }
                } label: { Image(systemName: "ellipsis") }
                    .disabled(sourceEdit != nil)
                    .accessibilityLabel("Document Options").accessibilityIdentifier("writer.more")
            }
        }
        .alert("Insert Link", isPresented: $insertingURL) {
            TextField("Link Text", text: $linkLabel)
            TextField("https://", text: $address).keyboardType(.URL)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            Button("Insert") { if let linkEdit { selection.apply(linkEdit) } }.disabled(linkEdit == nil)
            Button("Cancel", role: .cancel) { selection.reveal(selectedRange) }
        } message: {
            Text("Use a web address starting with https:// or http://, or an email link starting with mailto:.")
        }
        .alert("Rename", isPresented: $editingName) {
            TextField("Filename", text: $name)
            Button("Save") {
                draft.name = store.library.uniqueName(name, in: draft.parent, except: draft.id)
            }.disabled(name.isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .alert("Create a Document?", isPresented: Binding(
            get: { missing != nil }, set: { if !$0 { missing = nil } }
        ), presenting: missing) { name in
            Button("Cancel", role: .cancel) {}
            Button("Create") { store.create(name, parent: missingParent) }
        } message: { name in
            Text("No document matches “\(name)”. Create it alongside this draft?")
        }
        .sheet(item: $panel) { value in
            if value == .settings { WriterSettings() }
            else {
                NavigationStack {
                    contents(value)
                        .navigationTitle(value.rawValue)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .confirmationAction) {
                                Button("Done") { panel = nil }.accessibilityIdentifier("writer.panelDone")
                            }
                        }
                }
                .presentationDetents(value == .focus || value == .export || value == .images ? [.large] : [.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
        .onAppear {
            if !dirty, let item = store.library.file(draft.id) {
                if draft != item { draft = item }
                baseline = item.revision
            }
        }
        .onChange(of: draft) { _, _ in queueSave() }
        .onChange(of: phase) { _, updated in if updated != .active { save() } }
        .onDisappear { save() }
    }

    private var bottomBar: some View {
        HStack {
            Button { show(.focus) } label: {
                Text("AA").font(.system(size: 17, weight: .medium))
                    .foregroundStyle(options.focus == .off ? Color.primary : Color.accentColor)
            }.accessibilityLabel("Focus and Formatting").accessibilityIdentifier("writer.focus")
            Spacer()
            Button { show(.stats) } label: {
                Text("\(stats.words) words").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
            }.buttonStyle(.plain).accessibilityIdentifier("writer.stats")
            Spacer()
            Button {
                selection.view?.resignFirstResponder()
                preview.toggle()
            } label: {
                Image(systemName: preview ? "pencil" : "eye").font(.system(size: 20, weight: .regular))
            }
            .accessibilityLabel(preview ? "Editor" : "Preview")
            .accessibilityIdentifier("writer.preview").keyboardShortcut("r", modifiers: .command)
            Button { show(.export) } label: { Image(systemName: "square.and.arrow.up") }
                .padding(.leading, 18).accessibilityLabel("Export").accessibilityIdentifier("writer.export")
        }.padding(.horizontal, 24).frame(height: 50).background(.bar)
    }

    private var linkEdit: WriterTextEdit? {
        WriterTextEdit.link(draft.text, selection: selectedRange, label: linkLabel, address: address)
    }

    private func addWebLink() {
        selectedRange = selection.range
        address = ""
        if let match = Range(selectedRange, in: draft.text) { linkLabel = String(draft.text[match]) }
        else { linkLabel = "" }
        insertingURL = true
    }

    private var selectionActions: some View {
        Menu {
            Button("Undo", systemImage: "arrow.uturn.backward") { selection.view?.undoManager?.undo() }
                .disabled(selection.view?.undoManager?.canUndo != true).accessibilityIdentifier("writer.undo")
            Button("Redo", systemImage: "arrow.uturn.forward") { selection.view?.undoManager?.redo() }
                .disabled(selection.view?.undoManager?.canRedo != true).accessibilityIdentifier("writer.redo")
            Divider()
            Button("Previous Paragraph", systemImage: "chevron.up") { selection.adjacentParagraph(next: false) }
                .accessibilityIdentifier("writer.previousParagraph")
            Button("Next Paragraph", systemImage: "chevron.down") { selection.adjacentParagraph(next: true) }
                .accessibilityIdentifier("writer.nextParagraph")
            Button("Select Paragraph", systemImage: "paragraphsign") { selection.paragraph() }
                .accessibilityIdentifier("writer.selectParagraph")
            Button("End of Paragraph", systemImage: "arrow.right.to.line") { selection.paragraph(end: true) }
                .accessibilityIdentifier("writer.endParagraph")
            Divider()
            Button("Insert Link", systemImage: "link") { addWebLink() }
                .keyboardShortcut("k", modifiers: .command).accessibilityIdentifier("writer.webLink")
            Button("Task List", systemImage: "checklist") { selection.prefix("- [ ] ") }
                .accessibilityIdentifier("writer.taskList")
        } label: {
            Image(systemName: "text.cursor").foregroundStyle(.primary).frame(width: 31, height: 40)
        }.accessibilityLabel("Editing Actions").accessibilityIdentifier("writer.editingActions")
    }

    private var keyboardBar: some View {
        HStack(spacing: 10) {
            Button { show(.commands) } label: {
                Image(systemName: "bolt.fill").foregroundStyle(.white).frame(width: 34, height: 34)
                    .background(Color.accentColor, in: Circle())
            }.accessibilityLabel("Command Palette").accessibilityIdentifier("writer.commands")
            selectionActions
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 21) {
                    Button { selection.prefix("# ") } label: { Image(systemName: "number") }
                        .accessibilityLabel("Heading").accessibilityIdentifier("writer.heading")
                    Button { selection.insert("**", closing: "**") } label: { Image(systemName: "bold") }
                        .accessibilityLabel("Bold").accessibilityIdentifier("writer.bold")
                        .keyboardShortcut("b", modifiers: .command)
                    Button { selection.insert("*", closing: "*") } label: { Image(systemName: "italic") }
                        .accessibilityLabel("Italic").accessibilityIdentifier("writer.italic")
                        .keyboardShortcut("i", modifiers: .command)
                    Button { selection.prefix("- ") } label: { Image(systemName: "list.bullet") }
                        .accessibilityLabel("Bullet List")
                    Button { selection.prefix("- [ ] ") } label: { Image(systemName: "checklist") }
                        .accessibilityLabel("Task")
                    Button { show(.links) } label: { Image(systemName: "link") }.accessibilityLabel("Wikilink")
                    Button { selection.prefix("> ") } label: { Image(systemName: "text.quote") }
                        .accessibilityLabel("Quote")
                    Button { show(.focus) } label: { Text("AA") }.accessibilityLabel("Focus")
                }.font(.system(size: 17)).foregroundStyle(.primary).frame(height: 42)
            }
            Button { selection.view?.resignFirstResponder() } label: {
                Image(systemName: "keyboard.chevron.compact.down")
            }.accessibilityLabel("Hide Keyboard").accessibilityIdentifier("writer.hideKeyboard")
        }.frame(height: 47).padding(.horizontal, 12).background(.bar)
    }

    @ViewBuilder private func contents(_ value: WriterPanel) -> some View {
        switch value {
        case .focus: WriterControls(source: draft.text, reveal: go)
        case .stats: StatisticsPane(file: built)
        case .history: history
        case .links: links
        case .matches: choices
        case .include: includes
        case .images:
            WriterImagePanel { image in
                guard let edit = image.edit(in: draft.text, selection: selectedRange) else { return }
                panel = nil
                selection.apply(edit)
            }
        case .commands: commands
        case .outline: outline
        case .find: finder
        case .author: authors
        case .export: ExportPane(file: built)
        case .settings: EmptyView()
        }
    }

    private var commands: some View {
        List {
            Section("Format") {
                action("Heading", "number") { selection.prefix("# ") }
                action("Bold", "bold") { selection.insert("**", closing: "**") }
                action("Italic", "italic") { selection.insert("*", closing: "*") }
                action("Highlight", "highlighter") { selection.insert("==", closing: "==") }
                action("Code", "chevron.left.forwardslash.chevron.right") { selection.insert("\u{60}", closing: "\u{60}") }
                action("Task", "checklist") { selection.prefix("- [ ] ") }
                action("Ordered List", "list.number") { selection.prefix("1. ") }
                action("Block Quote", "text.quote") { selection.prefix("> ") }
                action("Horizontal Rule", "minus") { selection.insert("\n\n---\n\n") }
            }
            Section {
                Button("Wikilink", systemImage: "link") { panel = .links }
                Button("Add Content Block", systemImage: "doc.badge.plus") { panel = .include }.disabled(preview)
                Button("Insert Image", systemImage: "photo") { panel = .images }.disabled(preview)
                Button("Mark As", systemImage: "person.2") { panel = .author }
                Button("Find and Replace", systemImage: "magnifyingglass") { panel = .find }
                Button("Focus", systemImage: "scope") { panel = .focus }
            }
        }
    }

    private func action(_ title: String, _ glyph: String, run: @escaping () -> Void) -> some View {
        Button(title, systemImage: glyph) {
            panel = nil
            selection.reveal(selectedRange, focus: false)
            run()
        }.disabled(preview)
    }

    private var outline: some View {
        List {
            TextField("Search Documents and Headings", text: $query).accessibilityIdentifier("writer.search")
            Section("Document Outline") {
                ForEach(Markdown.blocks(draft.text).filter { item in
                    if case .title = item.kind { return query.isEmpty || item.value.localizedCaseInsensitiveContains(query) }
                    return false
                }) { item in
                    Button(item.value) { go(to: item.range) }
                        .accessibilityIdentifier("writer.outline." + item.value)
                }
            }
            if !query.isEmpty {
                Section("In This Document") {
                    let matches = Markdown.ranges("(?i)" + NSRegularExpression.escapedPattern(for: query), in: draft.text)
                    ForEach(Array(matches.prefix(50)), id: \.location) { span in
                        let range = (draft.text as NSString).lineRange(for: span)
                        Button((draft.text as NSString).substring(with: range)) { go(to: span) }
                    }
                }
            }
            Section("Documents") {
                ForEach(store.library.files.filter { $0.id != draft.id && $0.deleted == nil && $0.matches(query) }) { file in
                    Button(file.name) { panel = nil; save(); store.open(file.id) }
                }
            }
        }.listStyle(.plain)
    }

    private var history: some View {
        List {
            Button("Save Current Version", systemImage: "plus") { draft.snapshot() }
            ForEach(draft.versions) { item in
                VStack(alignment: .leading, spacing: 7) {
                    Text(item.created.formatted()).font(.subheadline.bold())
                    Text(item.text).lineLimit(5).foregroundStyle(.secondary)
                    Button("Restore") { draft.restore(item); panel = nil }
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    private var links: some View {
        List {
            TextField("Search or Create a Link", text: $query)
            if !query.isEmpty { Button("Insert [[\(query)]]") { insertLink(query) } }
            ForEach(store.library.files.filter { $0.deleted == nil && $0.id != draft.id && $0.matches(query) }) { file in
                let name = store.library.shortestLink(to: file, from: draft.parent)
                Button(name, systemImage: "doc") { insertLink(name) }
                    .accessibilityIdentifier("writer.linkOption." + file.name)
            }
        }
    }

    private var includes: some View {
        List {
            TextField("Search Documents", text: $query)
            ForEach(store.library.files.filter { $0.deleted == nil && $0.id != draft.id && $0.matches(query) }) { file in
                Button(file.name, systemImage: "doc") {
                    let path = store.library.contentPath(file)
                    panel = nil
                    selection.insert("\n\n" + path + "\n\n", replacing: selectedRange)
                }.accessibilityIdentifier("include." + file.name)
            }
        }
    }

    private var authors: some View {
        List {
            Section(selectedRange.length == 0 ? "Mark Entire Document" : "Mark Selection") {
                ForEach(WriterAuthor.allCases, id: \.self) { author in
                    Button(author.rawValue) {
                        let range = selectedRange.length > 0 ? selectedRange : NSRange(location: 0, length: draft.text.utf16.count)
                        draft.annotate(range, as: author)
                        store.edit { $0.options.authors = true }
                        panel = nil
                    }
                }
            }
        }
    }

    private var finder: some View {
        Form {
            TextField("Find", text: $query).accessibilityIdentifier("writer.find")
            TextField("Replace With", text: $replacement).accessibilityIdentifier("writer.replace")
            let count = query.isEmpty ? 0 : Markdown.ranges("(?i)" + NSRegularExpression.escapedPattern(for: query), in: draft.text).count
            Text("\(count) matches").foregroundStyle(.secondary)
            Button("Find Next") {
                panel = nil
                preview = false
                let value = query
                Task { @MainActor in
                    await Task.yield()
                    selection.find(value, after: selectedRange)
                }
            }.disabled(count == 0)
            Button("Replace All") {
                let matches = Markdown.ranges("(?i)" + NSRegularExpression.escapedPattern(for: query), in: draft.text)
                var changed = draft
                for range in matches.reversed() { changed.replace(range, with: replacement) }
                draft = changed
                panel = nil
            }.disabled(count == 0).accessibilityIdentifier("writer.replaceAll")
        }
    }

    private func show(_ panel: WriterPanel) {
        selectedRange = selection.range
        if panel != .find { query = "" }
        self.panel = panel
    }

    private func insertLink(_ name: String) {
        panel = nil
        selection.insert("[[" + name + "]]", replacing: selectedRange)
    }

    @ViewBuilder private var completionBar: some View {
        if let completion = Markdown.unfinishedLink(draft.text, caret: selection.range) {
            let matches = store.library.files.filter {
                $0.deleted == nil && $0.id != draft.id &&
                (completion.query.isEmpty || $0.name.localizedCaseInsensitiveContains(completion.query))
            }
            if !matches.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 20) {
                        ForEach(matches.prefix(12)) { file in
                            let target = store.library.shortestLink(to: file, from: draft.parent)
                            Button {
                                selection.insert("[[" + target + "]]", replacing: completion.span)
                            } label: {
                                Label(target, systemImage: "doc.text").font(.subheadline).lineLimit(1)
                            }.accessibilityIdentifier("writer.suggest." + file.name)
                        }
                    }.padding(.horizontal, 14)
                }
                .frame(height: 40).background(Color(uiColor: .secondarySystemBackground))
                Divider()
            }
        } else if let pending = WriterLibrary.pendingContent(in: draft.text, caret: selection.range) {
            let suggestions = store.library.files.filter { file in
                file.deleted == nil && file.id != draft.id &&
                (pending.query.isEmpty || store.library.contentPath(file).localizedCaseInsensitiveContains(pending.query))
            }
            if !suggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 20) {
                        ForEach(suggestions.prefix(12)) { file in
                            let path = store.library.contentPath(file)
                            Button {
                                selection.insert(path, replacing: pending.span)
                            } label: {
                                Label(path, systemImage: "doc.badge.plus").font(.subheadline).lineLimit(1)
                            }.accessibilityIdentifier("writer.contentSuggestion." + file.name)
                        }
                    }.padding(.horizontal, 14)
                }
                .frame(height: 40).background(Color(uiColor: .secondarySystemBackground))
                Divider()
            }
        }
    }

    private var choices: some View {
        List {
            Section("Several documents match the link") {
                ForEach(candidates) { item in
                    Button {
                        panel = nil
                        if item.id != draft.id { store.open(item.id) }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.name)
                            Text((["On My iPhone"] + store.library.folderPath(item.parent)).joined(separator: " / "))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var currentLink: String? {
        let location = selection.range.location
        return Markdown.wikilinks(draft.text).first {
            $0.range.location <= location && NSMaxRange($0.range) >= location
        }?.destination
    }

    private func follow(_ name: String, sourceID: UUID? = nil) {
        save()
        guard !dirty else { return }
        let origin = sourceID.flatMap(store.library.file) ?? draft
        let matches = store.library.linkCandidates(name, from: origin.parent)
        if matches.count > 1 {
            candidates = matches
            panel = .matches
        } else if let match = matches.first {
            if match.id != draft.id { store.open(match.id) }
        } else {
            let label = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !label.isEmpty, label != ".", label != "..", !label.contains("/"), !label.contains(":") else {
                store.error = "This location or path is unavailable. Choose a document in the library or use a filename to create one."
                return
            }
            missingParent = origin.parent
            missing = label
        }
    }

    private func go(to range: NSRange) {
        panel = nil
        preview = false
        Task { @MainActor in
            await Task.yield()
            selection.reveal(range)
        }
    }

    private func queueSave() {
        dirty = true
        pending?.cancel()
        pending = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(250))
            if !Task.isCancelled { save() }
        }
    }

    private func save() {
        pending?.cancel()
        guard dirty || store.library.file(draft.id) != draft else { return }
        var value = draft
        if let baseline, baseline.text != draft.text, !baseline.text.isEmpty,
           value.versions.first?.text != baseline.text {
            value.versions.insert(baseline, at: 0)
            value.versions = Array(value.versions.prefix(12))
        }
        if store.edit({ $0.put(value) }) { dirty = false }
    }
}
