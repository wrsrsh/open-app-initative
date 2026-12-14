import SwiftUI

private extension ReaderMode {
    var appearanceIcon: String {
        switch self {
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        case .system: "circle.lefthalf.filled"
        case .surroundings: "sun.min"
        }
    }
}

struct ThemePanel: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var system
    let text: String
    let updating: Bool
    @State private var customize = false
    var body: some View {
        @Bindable var shelf = shelf
        let preferences = shelf.data.preferences
        VStack(spacing: 16) {
            HStack {
                Text("Themes & Settings").font(.title2.bold())
                Spacer()
                Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly).buttonStyle(.glass)
                    .accessibilityIdentifier("theme.close")
            }
            HStack(spacing: 10) {
                HStack(spacing: 0) {
                    Button("A") { shelf.data.preferences.points -= 1 }.font(.body.bold())
                        .disabled(preferences.points <= 13).frame(maxWidth: .infinity).accessibilityLabel("Decrease Text Size")
                        .accessibilityIdentifier("theme.smaller")
                    Divider().frame(height: 25)
                    Button("A") { shelf.data.preferences.points += 1 }.font(.title2.bold())
                        .disabled(preferences.points >= 36).frame(maxWidth: .infinity).accessibilityLabel("Increase Text Size")
                        .accessibilityIdentifier("theme.larger")
                        .accessibilityValue(String(format: "%.1f pt", preferences.points))
                }
                .frame(height: 47).background(.quaternary, in: Capsule())
                HStack(spacing: 0) {
                    Menu {
                        Picker("Page Turn", selection: $shelf.data.preferences.turn) {
                            ForEach(PageTurn.allCases, id: \.self) { turn in
                                Label(turn.rawValue, systemImage: turn.icon).tag(turn)
                            }
                        }
                    } label: { Image(systemName: preferences.turn.icon).frame(width: 55, height: 47) }
                        .accessibilityLabel("Page Turn").accessibilityIdentifier("theme.turn")
                        .accessibilityValue(preferences.turn.rawValue)
                    Divider().frame(height: 25)
                    Menu {
                        Picker("Appearance", selection: $shelf.data.preferences.mode) {
                            ForEach(ReaderMode.allCases, id: \.self) { mode in
                                Label(mode.rawValue, systemImage: mode.appearanceIcon).tag(mode)
                            }
                        }
                    } label: { Image(systemName: preferences.mode.appearanceIcon).frame(width: 55, height: 47) }
                        .accessibilityLabel("Appearance").accessibilityIdentifier("theme.mode")
                        .accessibilityValue(preferences.mode.rawValue)
                }.background(.quaternary, in: Capsule())
            }
            HStack {
                Image(systemName: "sun.min.fill")
                Slider(value: $shelf.data.preferences.brightness, in: 0.1...1)
                    .accessibilityLabel("Page Brightness").accessibilityIdentifier("theme.brightness")
                Image(systemName: "sun.max.fill")
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 11), count: 3), spacing: 14) {
                ForEach(ReaderTheme.allCases) { theme in
                    let active = theme == preferences.theme
                    let style = active ? preferences : shelf.data.themeSettings?[theme.rawValue]
                    let modified = style?.modified == true
                    Button {
                        shelf.chooseTheme(theme)
                    } label: {
                        VStack(spacing: 3) {
                            if let style {
                                Text("Aa").font(Font(style.uiFont.withSize(27)))
                            } else {
                                Text("Aa").font(.system(size: 27, weight: theme == .bold ? .heavy : .medium,
                                                       design: [.bold, .focus].contains(theme) ? .default : .serif))
                            }
                            Text(theme.rawValue).font(.system(size: 13, weight: .medium))
                                .foregroundStyle(system == .dark || theme == .quiet ? Color.white.opacity(0.82) : Color.black.opacity(0.80))
                        }
                        .frame(maxWidth: .infinity).frame(height: 88)
                        .foregroundStyle(theme == .quiet || system == .dark ? Color.white : .black)
                        .background(system == .dark ? Color(rgb: theme == .paper ? 0x28262A : theme == .calm ? 0x292113 : 0x09090A) : theme.paper, in: .rect(cornerRadius: 18))
                        .overlay {
                            if active {
                                RoundedRectangle(cornerRadius: 18)
                                    .stroke(system == .dark ? Color.white : Color.black, lineWidth: 3)
                            }
                        }
                        .overlay(alignment: .topTrailing) {
                            if modified { Circle().fill(.secondary).frame(width: 6, height: 6).padding(11) }
                        }
                    }
                    .buttonStyle(.plain).accessibilityLabel(theme.rawValue)
                    .accessibilityValue(Text(modified ? "Customized" : "Default"))
                    .accessibilityAddTraits(active ? [.isSelected] : [])
                    .accessibilityIdentifier("theme.\(theme.rawValue)")
                }
            }
            Button { customize = true } label: {
                Label("Customise", systemImage: "gearshape").font(.headline).frame(maxWidth: .infinity, minHeight: 46)
                    .background(.quaternary, in: Capsule())
            }.accessibilityIdentifier("theme.customize")
                .accessibilityValue(Text(updating ? "Updating" : "Ready"))
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .tint(system == .dark ? Color.white : Color.black)
        // The page can use its own theme even when the device is in Light
        // appearance. Resolve the sheet background with that same contrast.
        .presentationBackground {
            if system == .dark { Color(rgb: 0x2D2C2F) }
            else { Rectangle().fill(.regularMaterial) }
        }
        .preferredColorScheme(system)
        .sheet(isPresented: $customize) {
            CustomizeTheme(settings: $shelf.data.preferences, text: text)
                .preferredColorScheme(system)
        }
    }
}

private struct TypographyPreview: UIViewRepresentable {
    let settings: ReaderPreferences
    let text: String

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView(usingTextLayoutManager: false)
        view.isEditable = false
        view.isSelectable = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.showsVerticalScrollIndicator = true
        view.accessibilityIdentifier = "theme.preview"
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let next = settings.typeset(text, ink: .label)
        guard !next.isEqual(to: view.attributedText) else { return }
        let offset = view.contentOffset.y
        view.attributedText = next
        view.layoutIfNeeded()
        let y = min(offset, max(0, view.contentSize.height - view.bounds.height))
        view.setContentOffset(CGPoint(x: 0, y: y), animated: false)
    }
}

private struct CustomizeTheme: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var settings: ReaderPreferences
    @State private var draft: ReaderPreferences
    @State private var resetting = false
    @State private var showingFaces = false
    let text: String

    init(settings: Binding<ReaderPreferences>, text: String) {
        _settings = settings
        _draft = State(initialValue: settings.wrappedValue)
        self.text = text
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Aa").font(Font(draft.uiFont.withSize(30)))
                    TypographyPreview(settings: draft, text: text)
                        .frame(height: 112)
                        .accessibilityIdentifier("theme.preview")
                }.padding(.horizontal, draft.sideInset).padding(.vertical, 18)
                Form {
                    Section("Text") {
                        fontChoices
                        Toggle(isOn: $draft.bold) { Label("Bold Text", systemImage: "bold") }
                            .accessibilityIdentifier("theme.bold")
                    }
                    Section("Accessibility & Layout Options") {
                        Toggle("Customise", isOn: $draft.advanced).accessibilityIdentifier("theme.advanced")
                        if draft.advanced {
                            adjustment("Line Spacing", "line", "arrow.up.and.down", $draft.lineHeight, range: 0.9...1.8, scale: 0.01, suffix: "")
                            adjustment("Character Spacing", "character", "character.textbox", $draft.kerning, range: -2...12, scale: 1)
                            adjustment("Word Spacing", "word", "text.alignleft", $draft.words, range: -5...25, scale: 1)
                            adjustment("Margins", "margins", "rectangle.inset.filled", $draft.margin, range: -15...35, scale: 1, suffix: " pt")
                            Toggle("Justify Text", isOn: $draft.justify).accessibilityIdentifier("theme.justify")
                        }
                    }
                    Button("Reset Theme", role: .destructive) { resetting = true }.frame(maxWidth: .infinity)
                        .accessibilityIdentifier("theme.reset")
                        .disabled(!draft.modified && draft.points == ReaderPreferences().points)
                }
            }
            .navigationTitle("Customise Theme").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { settings = draft; dismiss() }.accessibilityIdentifier("theme.apply")
                }
            }
            .alert("Reset theme options?", isPresented: $resetting) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    var reset = ReaderPreferences()
                    reset.theme = draft.theme
                    if reset.theme == .paper { reset.face = "Iowan Old Style" }
                    reset.turn = draft.turn
                    reset.mode = draft.mode
                    reset.bothMargins = draft.bothMargins
                    reset.brightness = draft.brightness
                    reset.guideDimming = draft.guideDimming
                    draft = reset
                }
            }
        }
    }

    @ViewBuilder private var fontChoices: some View {
        Button {
            withAnimation(.snappy(duration: 0.18)) { showingFaces.toggle() }
        } label: {
            HStack {
                Label("Font", systemImage: "textformat")
                Spacer()
                Text(draft.face).foregroundStyle(.secondary)
                Image(systemName: showingFaces ? "chevron.up" : "chevron.right")
                    .font(.caption.bold()).foregroundStyle(.tertiary)
            }.contentShape(Rectangle())
        }
        .foregroundStyle(.primary).accessibilityLabel("Font").accessibilityValue(draft.face)
        .accessibilityIdentifier("theme.font")

        if showingFaces {
            ForEach(ReaderPreferences.fonts, id: \.self) { font in
                Button { draft.face = font } label: {
                    HStack {
                        Text(font).font(sampleFont(font))
                        Spacer()
                        if font == draft.face { Image(systemName: "checkmark").font(.headline) }
                    }.contentShape(Rectangle())
                }
                .foregroundStyle(.primary)
                .accessibilityLabel(font)
                .accessibilityAddTraits(font == draft.face ? .isSelected : [])
                .accessibilityIdentifier("theme.font.\(font)")
            }
        }
    }

    private func sampleFont(_ name: String) -> Font {
        var option = draft
        option.face = name
        option.bold = false
        return Font(option.uiFont.withSize(17))
    }

    private func adjustment(_ label: String, _ id: String, _ icon: String,
                            _ binding: Binding<Double>, range: ClosedRange<Double>,
                            scale: Double, suffix: String = "%") -> some View {
        VStack(alignment: .leading) {
            Text(label.uppercased()).font(.caption).foregroundStyle(.secondary)
            HStack {
                Image(systemName: icon).frame(width: 24).accessibilityHidden(true)
                Slider(value: binding, in: range, step: scale).accessibilityLabel(label)
                    .accessibilityIdentifier("theme.\(id)")
                Text(String(format: scale < 1 ? "%.2f" : "%.0f", binding.wrappedValue) + suffix)
                    .font(.caption).monospacedDigit().frame(width: 43)
                    .accessibilityIdentifier("theme.\(id).value")
            }
        }
    }
}

struct ContentsPanel: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book
    let pages: Pagination
    let index: Int
    let initialNotes: Bool
    let jump: (Int) -> Void
    @State private var edit: Annotation?
    var body: some View {
        let saved = shelf.state(book)
        NavigationStack {
            VStack(spacing: 4) {
                HStack {
                    Cover(book: book, width: 45)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(book.title).font(.headline).lineLimit(2)
                        Text("Page \(index + 1) of \(pages.pages.count)").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly)
                        .buttonStyle(.glass).accessibilityIdentifier("contents.close")
                }.padding(.horizontal, 22).padding(.vertical, 15)
                if initialNotes {
                    List {
                        if !saved.bookmarks.isEmpty {
                            Section("Bookmarks") {
                                ForEach(saved.bookmarks, id: \.self) { location in
                                    let target = pages.index(containing: location)
                                    Button { select(target) } label: {
                                        HStack {
                                            Image(systemName: "bookmark.fill").foregroundStyle(.red)
                                            Text("Page \(target + 1)")
                                            Spacer()
                                            Text(String(pages.pages[target].text.prefix(38))).lineLimit(1).foregroundStyle(.secondary)
                                        }
                                    }.accessibilityIdentifier("contents.bookmark.\(target)")
                                        .swipeActions { Button("Delete", role: .destructive) { shelf.bookmark(book, at: location) } }
                                }
                            }
                        }
                        if !saved.annotations.isEmpty {
                            Section("Highlights") {
                                ForEach(saved.annotations) { entry in
                                    HStack(alignment: .top) {
                                        Button { select(pages.index(containing: entry.location)) } label: {
                                            VStack(alignment: .leading, spacing: 8) {
                                                Text(entry.excerpt).font(.system(.body, design: .serif))
                                                    .background(annotationColors[entry.color].opacity(0.4))
                                                if !entry.note.isEmpty { Text(entry.note).font(.subheadline) }
                                            }
                                        }.buttonStyle(.plain)
                                        Spacer()
                                        Button("Edit") { edit = entry }.buttonStyle(.borderless)
                                    }.swipeActions { Button("Delete", role: .destructive) { shelf.annotate(book, entry, remove: true) } }
                                }
                            }
                        }
                    }
                    .overlay {
                        if saved.annotations.isEmpty && saved.bookmarks.isEmpty {
                            ContentUnavailableView("No Bookmarks or Highlights", systemImage: "bookmark")
                        }
                    }
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(pages.chapterNames.indices, id: \.self) { chapter in
                                    let selected = pages.pages[index].chapter == chapter
                                    Button { select(pages.chapterPage[chapter]) } label: {
                                        HStack {
                                            Text(pages.chapterNames[chapter]).font(.subheadline.bold()).multilineTextAlignment(.leading)
                                            Spacer()
                                            Text("\(pages.chapterPage[chapter] + 1)").font(.subheadline).foregroundStyle(.secondary)
                                        }
                                        .padding(.horizontal, 16).frame(minHeight: 50)
                                        .background(selected ? Color.primary.opacity(0.10) : .clear, in: .rect(cornerRadius: 16))
                                        .contentShape(Rectangle())
                                    }.buttonStyle(.plain).id(chapter).accessibilityIdentifier("contents.chapter.\(chapter)")
                                    if !selected { Divider().padding(.horizontal, 15) }
                                }
                            }.padding(.horizontal, 8)
                        }.onAppear { proxy.scrollTo(pages.pages[index].chapter, anchor: .center) }
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $edit) { entry in NoteEditor(book: book, entry: entry) }
            .presentationBackground(.regularMaterial)
        }
    }
    private func select(_ next: Int) { dismiss(); jump(next) }
}

struct NoteEditor: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book
    @State var entry: Annotation
    var body: some View {
        NavigationStack {
            Form {
                Text(entry.excerpt).font(.system(.body, design: .serif)).background(annotationColors[entry.color].opacity(0.42))
                HStack {
                    ForEach(annotationColors.indices, id: \.self) { index in
                        Button { entry.color = index } label: {
                            Circle().fill(annotationColors[index]).frame(width: 34, height: 34)
                                .overlay { if entry.color == index { Image(systemName: "checkmark").foregroundStyle(.black) } }
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain).accessibilityLabel(["Yellow", "Green", "Blue", "Pink", "Purple"][index])
                    }
                }
                Section("Note") { TextEditor(text: $entry.note).frame(minHeight: 120) }
                if shelf.state(book).annotations.contains(where: { $0.id == entry.id }) {
                    Button("Delete Highlight", role: .destructive) { shelf.annotate(book, entry, remove: true); dismiss() }
                }
            }
            .navigationTitle("Highlight & Note").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { shelf.annotate(book, entry); dismiss() } }
            }
        }.presentationDetents([.medium, .large])
    }
}

struct BookSearch: View {
    struct Result: Identifiable {
        var id: Int { location.location }
        let location: NSRange
        let context: String
    }
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book
    let pages: Pagination
    let jump: (Int, NSRange?) -> Void
    @State private var query = ""
    @State private var results = [Result]()
    @State private var searching = false
    private var history: [String] { shelf.state(book).searchHistory ?? [] }

    private func record() {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        let updated = [term] + Array(history.filter { $0.caseInsensitiveCompare(term) != .orderedSame }.prefix(9))
        shelf.data.reads[book.id, default: ReadingState()].searchHistory = updated
    }

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    if !history.isEmpty {
                        Section {
                            ForEach(history, id: \.self) { term in
                                Button { query = term } label: { Label(term, systemImage: "magnifyingglass") }
                                    .accessibilityIdentifier("reader.history.\(term)")
                            }
                        } header: {
                            HStack {
                                Text("Recent Searches").bookHeading()
                                Spacer()
                                Button("Clear") { shelf.data.reads[book.id, default: ReadingState()].searchHistory = nil }
                                    .accessibilityIdentifier("reader.historyClear")
                            }
                        }
                    }
                } else {
                    if let number = Int(query), (1...max(pages.pages.count, 1)).contains(number) {
                        Button("Go to Page \(number)") { dismiss(); jump(number - 1, nil) }
                    } else if !searching && results.isEmpty {
                        ContentUnavailableView.search(text: query)
                    }
                    ForEach(results) { entry in
                        let target = pages.index(containing: entry.location.location)
                        Button {
                            record()
                            dismiss()
                            jump(target, entry.location)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(pages.chapterNames[pages.pages[target].chapter]).font(.headline)
                                    Spacer()
                                    Text("\(target + 1)").foregroundStyle(.secondary)
                                }
                                Text(emphasized(entry.context)).font(.system(.body, design: .serif)).lineLimit(4)
                            }.padding(.vertical, 6)
                        }.buttonStyle(.plain)
                            .accessibilityIdentifier(results.first?.id == entry.id ? "reader.firstResult" : "reader.result.\(entry.id)")
                    }
                }
            }
            .listStyle(.plain).navigationTitle("Search Book").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "In this book")
            .onSubmit(of: .search) { record() }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
            .task(id: query) {
                let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
                searching = !term.isEmpty
                results = []
                guard !term.isEmpty else { return }
                do { try await Task.sleep(for: .milliseconds(130)) } catch { return }
                let found = await Task.detached(priority: .userInitiated) { () -> [Result] in
                    var output = [Result]()
                    for page in pages.pages {
                        let source = page.text as NSString
                        var range = NSRange(location: 0, length: source.length)
                        while range.length > 0, output.count < 300 {
                            let hit = source.range(of: term, options: [.caseInsensitive, .diacriticInsensitive], range: range)
                            guard hit.location != NSNotFound, hit.length > 0 else { break }
                            let low = max(0, hit.location - 59)
                            let high = min(source.length, NSMaxRange(hit) + 78)
                            let bounds = source.rangeOfComposedCharacterSequences(for: NSRange(location: low, length: high - low))
                            let context = source.substring(with: bounds)
                            output.append(Result(location: NSRange(location: hit.location + page.start, length: hit.length), context: context))
                            range = NSRange(location: NSMaxRange(hit), length: source.length - NSMaxRange(hit))
                        }
                        if output.count >= 300 { break }
                    }
                    return output
                }.value
                if !Task.isCancelled { results = found; searching = false }
            }
        }
    }

    private func emphasized(_ source: String) -> AttributedString {
        var text = AttributedString(source)
        if let range = text.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) {
            text[range].inlinePresentationIntent = .stronglyEmphasized
        }
        return text
    }
}
