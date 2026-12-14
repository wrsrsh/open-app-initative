import SwiftUI
import UniformTypeIdentifiers

struct WriterPreview: View {
    @EnvironmentObject private var store: WriterStore
    @Binding var file: Manuscript
    @Binding var sourceEdit: WriterSourceEdit?
    @State private var conflict = false
    let template: WriterTemplate
    var follow: (String, UUID?) -> Void
    private var design: Font.Design {
        switch template {
        case .classic: .serif
        case .modern: .default
        case .manuscript: .monospaced
        }
    }

    private var assembly: WriterAssembly {
        var copy = store.library
        if let sourceEdit { copy.put(sourceEdit.working) }
        return copy.assemble(file)
    }

    var body: some View {
        let compiled = assembly
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                ForEach(Markdown.blocks(compiled.document.text)) { block in
                    let origin = compiled.origins[block.range.location]
                    row(block, origin: origin)
                        .allowsHitTesting(sourceEdit == nil)
                        .environment(\.openURL, OpenURLAction { url in
                            if url.scheme != "writer-wiki" {
                                return ["http", "https", "mailto"].contains(url.scheme ?? "") ? .systemAction : .discarded
                            }
                            guard let parts = URLComponents(url: url, resolvingAgainstBaseURL: false),
                                  let name = parts.queryItems?.first(where: { $0.name == "document" })?.value
                            else { return .discarded }
                            follow(name, origin?.id)
                            return .handled
                        })
                }
            }
            .frame(maxWidth: 625, alignment: .leading)
            .font(.system(size: 19, design: design))
            .lineSpacing(5).padding(.horizontal, 23).padding(.vertical, 27)
            .frame(maxWidth: .infinity)
            .textSelection(.enabled)
        }.accessibilityIdentifier("writer.previewBody")
        .safeAreaInset(edge: .top, spacing: 0) {
            // Source actions belong to Preview, outside the lazy text rows.
            // Keep the menu in place as the dock consumes and releases space.
            if !compiled.includedIDs.isEmpty { sourceMenu(compiled.includedIDs) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let edit = sourceEdit {
                WriterSourceDock(edit: binding(for: edit), host: file, library: store.library,
                                 problems: compiled.problems, cancel: {
                    if sourceEdit?.sessionID == edit.sessionID { sourceEdit = nil }
                }, apply: { apply(edit.sessionID) })
                .id(edit.sessionID)
            }
        }
        .alert("Source Changed", isPresented: $conflict) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The saved document changed while you were editing. Copy your text before closing this edit.")
        }
    }

    private func sourceMenu(_ ids: [UUID]) -> some View {
        Menu {
            ForEach(ids, id: \.self) { id in
                if let source = store.library.file(id), source.deleted == nil {
                    Button(store.library.contentPath(source), systemImage: "pencil") {
                        sourceEdit = WriterSourceEdit(source)
                    }
                    .accessibilityIdentifier("writer.editContent." + source.name)
                }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "doc.on.doc")
                Text("Content Blocks")
                Text("\(ids.count)").monospacedDigit()
                Image(systemName: "chevron.down").font(.caption2)
                Spacer()
            }
            .font(.subheadline).frame(maxWidth: 625, minHeight: 44)
            .contentShape(Rectangle())
        }
        .disabled(sourceEdit != nil)
        .accessibilityLabel("Content Blocks")
        .accessibilityIdentifier("writer.contentBlocks")
        .padding(.horizontal, 23)
        .frame(maxWidth: .infinity)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
    }

    private func binding(for snapshot: WriterSourceEdit) -> Binding<WriterSourceEdit> {
        Binding(get: {
            guard let current = sourceEdit, current.sessionID == snapshot.sessionID else { return snapshot }
            return current
        }, set: { replacement in
            guard sourceEdit?.sessionID == snapshot.sessionID else { return }
            sourceEdit = replacement
        })
    }

    private func apply(_ session: UUID) {
        guard let sourceEdit, sourceEdit.sessionID == session else { return }
        guard let current = store.library.file(sourceEdit.original.id),
              let changed = sourceEdit.saved(over: current) else {
            conflict = true
            return
        }
        if store.edit({ $0.put(changed) }) { self.sourceEdit = nil }
    }

    @ViewBuilder private func row(_ block: MarkdownBlock, origin: WriterAssembly.Origin?) -> some View {
        switch block.kind {
        case .title(let n):
            Text(inline(block.value))
                .font(.system(size: max(19, 36 - CGFloat(n - 1) * 6), weight: .bold, design: design))
                .tracking(-0.7).padding(.top, n == 1 ? 2 : 14)
                .accessibilityAddTraits(.isHeader)
        case .separator: Divider().padding(.vertical)
        case .code:
            Text(block.value).font(.system(size: 15, design: .monospaced)).padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 6))
        case .quote:
            Text(inline(block.value)).italic().foregroundStyle(.secondary).padding(.leading, 15)
                .overlay(alignment: .leading) { Rectangle().fill(.tertiary).frame(width: 3) }
        case .bullet:
            HStack(alignment: .firstTextBaseline) { Text("•"); Text(inline(block.value)) }
        case .ordered(let value):
            HStack(alignment: .firstTextBaseline) { Text(value); Text(inline(block.value)) }
        case .task(let checked):
            Button {
                guard let origin, var original = origin.id == file.id ? file : store.library.file(origin.id) else { return }
                let span = NSRange(location: origin.offset, length: block.range.length)
                guard NSMaxRange(span) <= original.text.utf16.count else { return }
                let line = (original.text as NSString).substring(with: span)
                let marker = (line as NSString).range(of: checked ? "[x]" : "[ ]", options: .caseInsensitive)
                guard marker.location != NSNotFound else { return }
                original.replace(NSRange(location: span.location + marker.location, length: 3),
                                 with: checked ? "[ ]" : "[x]")
                if original.id == file.id { file = original }
                else { store.edit { $0.put(original) } }
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: checked ? "checkmark.square.fill" : "square")
                    Text(inline(block.value)).strikethrough(checked).foregroundStyle(.primary)
                }
            }.accessibilityIdentifier("writer.task." + block.value)
        case .paragraph:
            if let picture = WriterImageReference(line: block.value),
               let image = WriterImageLoader.read(picture, from: store.images) {
                WriterImageBlock(reference: picture, image: image)
            } else if let missing = WriterImageReference(line: block.value),
                      block.value.hasPrefix("Images/") || block.value.hasPrefix("/Images/") || block.value.hasPrefix("![") {
                Label("Image unavailable · " + missing.name, systemImage: "photo.badge.exclamationmark")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .accessibilityIdentifier("writer.missingImage")
            } else if let link = Markdown.wikilinks(block.value).first, link.range.length == block.value.utf16.count {
                Button(link.label) { follow(link.destination, origin?.id) }
                    .accessibilityIdentifier("writer.link." + link.destination)
            } else {
                Text(inline(block.value))
            }
        }
    }

    private func inline(_ source: String) -> AttributedString {
        let links = Markdown.wikilinks(source)
        func plain(_ string: String) -> AttributedString {
            (try? AttributedString(markdown: string, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
                ?? AttributedString(string)
        }
        if links.isEmpty { return plain(source) }
        let value = source as NSString
        var result = AttributedString()
        var index = 0
        for match in links {
            result += plain(value.substring(with: NSRange(location: index, length: match.range.location - index)))
            var label = AttributedString(match.label)
            var url = URLComponents()
            url.scheme = "writer-wiki"
            url.host = "open"
            url.queryItems = [URLQueryItem(name: "document", value: match.destination)]
            label.link = url.url
            label.foregroundColor = Color.accentColor
            result += label
            index = NSMaxRange(match.range)
        }
        result += plain(value.substring(from: index))
        return result
    }
}

struct StatisticsPane: View {
    let file: Manuscript

    var body: some View {
        let stats = WriterStats(file.text, rendered: true)
        Form {
            Section {
                LabeledContent("Words", value: "\(stats.words)")
                LabeledContent("Characters", value: "\(stats.characters)")
                LabeledContent("Sentences", value: "\(stats.sentences)")
                LabeledContent("Paragraphs", value: "\(stats.paragraphs)")
                LabeledContent("Tasks", value: "\(stats.checked) of \(stats.tasks)")
            }
            Section {
                LabeledContent("Reading Time", value: "\(stats.reading) min")
                LabeledContent("Speaking Time", value: "\(stats.speaking) min")
            }
            Section("Authorship") {
                ForEach(WriterAuthor.allCases, id: \.self) { author in
                    LabeledContent(author.rawValue, value: percent(author))
                }
            }
        }
    }

    private func percent(_ author: WriterAuthor) -> String {
        guard !file.text.isEmpty else { return "0%" }
        let length = file.text.utf16.count
        let attributed = file.sources.filter { author == .human || $0.author == author }
            .reduce(0) { $0 + $1.range.length }
        let share = author == .human ? length - attributed : attributed
        return (Double(share) / Double(length)).formatted(.percent.precision(.fractionLength(0)))
    }
}

struct WriterControls: View {
    @EnvironmentObject private var store: WriterStore
    var source = ""
    var reveal: ((NSRange) -> Void)? = nil
    var body: some View {
        Form {
            Section("Focus Mode") {
                ForEach(WriterFocus.allCases, id: \.self) { value in
                    Button {
                        store.edit { $0.options.focus = value }
                    } label: {
                        HStack {
                            Text(value.rawValue).foregroundStyle(.primary)
                            Spacer()
                            if store.library.options.focus == value {
                                Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                            }
                        }.contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("focus." + value.rawValue)
                    .accessibilityValue(store.library.options.focus == value ? "Selected" : "")
                }
            }
            Section("Editor") {
                Toggle("Syntax", isOn: Binding(get: { store.library.options.syntax }, set: { on in
                    store.edit {
                        $0.options.syntax = on
                        if on && $0.options.parts.isEmpty { $0.options.parts = Set(WriterPart.allCases) }
                    }
                })).accessibilityIdentifier("writer.syntax")
                Toggle("Style Check", isOn: Binding(get: { store.library.options.style }, set: { on in
                    store.edit {
                        $0.options.style = on
                        if on && $0.options.checks.isEmpty { $0.options.checks = Set(WriterWarning.allCases) }
                    }
                })).accessibilityIdentifier("writer.style")
                Toggle("Authors", isOn: store.setting(\.authors)).accessibilityIdentifier("writer.authors")
                NavigationLink {
                    WritingTools(source: source, reveal: reveal)
                } label: {
                    Label("Syntax and Style", systemImage: "text.magnifyingglass")
                }.accessibilityIdentifier("writer.writingTools")
            }
            Section("Typography") {
                Picker("Typeface", selection: store.setting(\.typeface)) {
                    ForEach(WriterTypeface.allCases, id: \.self) { value in Text(value.rawValue).tag(value) }
                }
                Stepper("Text Size  \(Int(store.library.options.fontSize))",
                        value: store.setting(\.fontSize), in: 12...30, step: 1)
            }
            Section("Preview") {
                Picker("Template", selection: store.setting(\.template)) {
                    ForEach(WriterTemplate.allCases, id: \.self) { value in Text(value.rawValue).tag(value) }
                }
            }
        }
    }
}

struct WriterSettings: View {
    @EnvironmentObject private var store: WriterStore
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Appearance", selection: store.setting(\.appearance)) {
                        ForEach(["System", "Light", "Dark"], id: \.self) { value in Text(value).tag(value) }
                    }.pickerStyle(.segmented)
                }
                Section("Library") {
                    Toggle("Show File Extensions", isOn: store.setting(\.extensions))
                    Toggle("Show Text Excerpts", isOn: store.setting(\.excerpts))
                    Picker("Sort By", selection: store.setting(\.sort)) {
                        ForEach(WriterSort.allCases, id: \.self) { value in Text(value.rawValue).tag(value) }
                    }
                }
                NavigationLink("Editor and Preview") {
                    WriterControls().navigationTitle("Editor and Preview").navigationBarTitleDisplayMode(.inline)
                }
                Section {
                    LabeledContent("Documents", value: "\(store.library.files.filter { $0.deleted == nil }.count)")
                    LabeledContent("Folders", value: "\(store.library.folders.count)")
                } footer: { Text("Your writing and revision history stay on this iPhone.") }
            }
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

struct ExportFile: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText, .html, .pdf, .data] }
    var data: Data
    init(_ data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct ExportPane: View {
    @EnvironmentObject private var store: WriterStore
    @State private var localCopy: URL?
    let file: Manuscript
    @State private var ready = false
    @State private var document: ExportFile?
    @State private var type: UTType = .plainText
    @State private var name = ""
    @State private var message = ""

    var body: some View {
        List {
            Section("Save to Files") {
                if let exchange = store.exchange {
                    Button("Save to Exports", systemImage: "folder.badge.plus") {
                        do {
                            let copy = try exchange.save(name: file.name, text: file.text)
                            localCopy = copy
                            message = "Saved " + copy.lastPathComponent
                        } catch { message = error.localizedDescription }
                    }.accessibilityIdentifier("exports.save")
                    if let localCopy {
                        ShareLink(item: localCopy) { Label("Share " + localCopy.lastPathComponent, systemImage: "square.and.arrow.up") }
                            .accessibilityIdentifier("exports.share")
                    }
                }
                Button("Markdown", systemImage: "doc.plaintext") {
                    prepare(Data(file.text.utf8), type: UTType(filenameExtension: "md") ?? .plainText, ext: "md")
                }
                Button("Plain Text", systemImage: "text.alignleft") {
                    prepare(Data(file.text.utf8), type: .plainText, ext: "txt")
                }
                Button("HTML", systemImage: "chevron.left.forwardslash.chevron.right") {
                    prepare(Data(Markdown.html(file).utf8), type: .html, ext: "html")
                }
                NavigationLink {
                    WriterPrintPreview(file: file)
                } label: {
                    Label("PDF", systemImage: "doc.richtext")
                }.accessibilityIdentifier("exports.pdf")
            }
            Section {
                ShareLink(item: file.text) { Label("Share Text", systemImage: "square.and.arrow.up") }
                Button("Copy Markdown", systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = file.text
                    message = "Markdown copied"
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if !message.isEmpty {
                HStack(spacing: 9) {
                    Image(systemName: "info.circle").foregroundStyle(Color.accentColor)
                    Text(message).font(.subheadline).accessibilityIdentifier("export.result")
                    Spacer()
                }
                .padding(.vertical, 11).padding(.horizontal, 22)
                .background(Color(uiColor: .secondarySystemGroupedBackground))
                .accessibilityElement(children: .contain)
            }
        }
        .fileExporter(isPresented: $ready, document: document, contentType: type, defaultFilename: name) { result in
            switch result {
            case .success(let url): message = "Saved " + url.lastPathComponent
            case .failure(let error): message = error.localizedDescription
            }
        }
    }

    private func prepare(_ data: Data, type: UTType, ext: String) {
        document = ExportFile(data)
        name = file.stem + "." + ext
        self.type = type
        ready = true
    }

}
