import SwiftUI

struct ThemePanel: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var system
    let text: String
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
                    Divider().frame(height: 25)
                    Menu {
                        Picker("Appearance", selection: $shelf.data.preferences.mode) {
                            ForEach(ReaderMode.allCases, id: \.self) { mode in Text(mode.rawValue).tag(mode) }
                        }
                    } label: { Image(systemName: "circle.lefthalf.filled").frame(width: 55, height: 47) }
                        .accessibilityLabel("Appearance").accessibilityIdentifier("theme.mode")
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
                    Button {
                        shelf.chooseTheme(theme)
                    } label: {
                        VStack(spacing: 3) {
                            Text("Aa").font(.system(size: 27, weight: theme == .bold ? .heavy : .medium,
                                                   design: [.bold, .focus].contains(theme) ? .default : .serif))
                            Text(theme.rawValue).font(.system(size: 13, weight: .medium))
                        }
                        .frame(maxWidth: .infinity).frame(height: 88)
                        .foregroundStyle(theme == .quiet || system == .dark ? Color.white : .black)
                        .background(system == .dark ? Color(rgb: theme == .paper ? 0x28262A : theme == .calm ? 0x292113 : 0x09090A) : theme.paper, in: .rect(cornerRadius: 18))
                        .overlay { if active { RoundedRectangle(cornerRadius: 18).stroke(.primary, lineWidth: 3) } }
                    }
                    .buttonStyle(.plain).accessibilityLabel(theme.rawValue)
                    .accessibilityAddTraits(active ? [.isSelected] : [])
                    .accessibilityIdentifier("theme.\(theme.rawValue)")
                }
            }
            Button { customize = true } label: {
                Label("Customise", systemImage: "gearshape").font(.headline).frame(maxWidth: .infinity, minHeight: 46)
                    .background(.quaternary, in: Capsule())
            }.accessibilityIdentifier("theme.customize")
        }
        .padding(.horizontal, 18).padding(.vertical, 14)
        .presentationBackground(.regularMaterial)
        .sheet(isPresented: $customize) { CustomizeTheme(settings: $shelf.data.preferences, text: text) }
    }
}

private struct CustomizeTheme: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var settings: ReaderPreferences
    @State private var draft: ReaderPreferences
    @State private var resetting = false
    let text: String

    init(settings: Binding<ReaderPreferences>, text: String) {
        _settings = settings
        _draft = State(initialValue: settings.wrappedValue)
        self.text = text
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Aa").font(Font(draft.uiFont.withSize(30)))
                    Text(String(text.prefix(320))).font(Font(draft.uiFont))
                        .lineSpacing(draft.advanced ? (draft.lineHeight - 1) * draft.points : 0)
                        .tracking(draft.advanced ? draft.kerning * draft.points / 100 : 0)
                        .lineLimit(5).frame(maxWidth: .infinity, alignment: .leading)
                }.padding(.horizontal, draft.sideInset).padding(.vertical, 16)
                Form {
                    Section("Text") {
                        Picker("Font", selection: $draft.face) {
                            ForEach(ReaderPreferences.fonts, id: \.self) { font in Text(font).tag(font) }
                        }
                        Toggle("Bold Text", isOn: $draft.bold).accessibilityIdentifier("theme.bold")
                    }
                    Section("Accessibility & Layout Options") {
                        Toggle("Customise", isOn: $draft.advanced).accessibilityIdentifier("theme.advanced")
                        if draft.advanced {
                            adjustment("Line Spacing", $draft.lineHeight, range: 0.9...1.8, scale: 0.05, suffix: "")
                            adjustment("Character Spacing", $draft.kerning, range: -2...12, scale: 1)
                            adjustment("Word Spacing", $draft.words, range: -5...25, scale: 1)
                            adjustment("Margins", $draft.margin, range: -15...35, scale: 1, suffix: " pt")
                            Toggle("Justify Text", isOn: $draft.justify).accessibilityIdentifier("theme.justify")
                        }
                    }
                    Button("Reset Theme", role: .destructive) { resetting = true }.frame(maxWidth: .infinity)
                        .accessibilityIdentifier("theme.reset")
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

    private func adjustment(_ label: String, _ binding: Binding<Double>, range: ClosedRange<Double>,
                            scale: Double, suffix: String = "%") -> some View {
        VStack(alignment: .leading) {
            Text(label.uppercased()).font(.caption).foregroundStyle(.secondary)
            HStack {
                Slider(value: binding, in: range, step: scale).accessibilityLabel(label)
                Text(String(format: scale < 1 ? "%.2f" : "%.0f", binding.wrappedValue) + suffix)
                    .font(.caption).monospacedDigit().frame(width: 43)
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
        let page: Int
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
                        Button {
                            record()
                            dismiss()
                            jump(entry.page, entry.location)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(pages.chapterNames[pages.pages[entry.page].chapter]).font(.headline)
                                    Spacer()
                                    Text("\(entry.page + 1)").foregroundStyle(.secondary)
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
                            output.append(Result(page: page.id, location: NSRange(location: hit.location + page.start, length: hit.length), context: context))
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
