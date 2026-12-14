import SwiftUI

struct CatalogRow: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    var rank: Int?
    var query = ""
    var body: some View {
        HStack(spacing: 10) {
            NavigationLink(value: Destination.details(book)) {
                HStack(spacing: 12) {
                    Cover(book: book, width: 52)
                    if let rank { Text(String(rank)).font(.headline.bold()).frame(minWidth: 17) }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.title).font(.subheadline.bold()).lineLimit(2)
                        Text(book.author).font(.subheadline).lineLimit(1)
                        HStack(spacing: 4) {
                            Text(book.kind.rawValue)
                            Text("·")
                            let stars = shelf.state(book).rating
                            if stars > 0 {
                                Image(systemName: "star.fill").font(.caption)
                                Text("\(stars).0")
                            } else { Text(book.publisher) }
                        }.lineLimit(1).font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 1)
                }
                .multilineTextAlignment(.leading).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("row.\(book.id)")
                .simultaneousGesture(TapGesture().onEnded { shelf.recordQuery(query) })
            Button {
                shelf.recordQuery(query)
                if shelf.owns(book) { shelf.open(book) }
                else { shelf.acquire(book) }
            } label: {
                Text(shelf.owns(book) ? book.button.uppercased() : "GET")
                    .font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.75)
                    .frame(width: 78, height: 31)
                    .background(Color(.secondarySystemBackground), in: Capsule())
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(shelf.owns(book) ? book.button : "Get") \(book.title)")
            .accessibilityIdentifier("action.\(book.id)")
        }
        .padding(.vertical, 10)
        .contextMenu { BookMenu(book: book) }
    }
}

struct FilterBar: View {
    let values: [String]
    @Binding var selection: String
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(values, id: \.self) { value in
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { selection = value }
                    } label: {
                        Text(value).font(.subheadline.bold())
                            .foregroundStyle(selection == value ? Color(.systemBackground) : Color.primary)
                            .padding(.horizontal, 13).padding(.vertical, 8)
                            .background(selection == value ? Color.primary : Color.clear, in: Capsule())
                            .frame(minHeight: 44)
                    }.buttonStyle(.plain)
                        .accessibilityAddTraits(value == selection ? .isSelected : [])
                        .accessibilityIdentifier("filter.\(value)")
                }
            }
        }.scrollIndicators(.hidden)
    }
}

struct SearchView: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var query = ""
    @State private var scope = "All"
    @State private var submitted = ""
    @FocusState private var focused: Bool
    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var searching: Bool { !trimmed.isEmpty }
    private var showingResults: Bool { searching && submitted == trimmed }
    private var discover: [Book] { Array(shelf.visibleBooks(["styles", "walden", "dalloway", "garden", "dorian"]).prefix(3)) }

    private var matches: [Book] {
        shelf.all.filter { book in
            guard shelf.state(book).hidden != true else { return false }
            let values = [book.title, book.author, book.genre, book.narrator ?? "", book.publisher]
            let accepts = scope == "All" || scope == "Series" || (scope == "Library" ? shelf.owns(book) : scope == "Audiobooks" ? book.kind == .audio : book.kind != .audio)
            return accepts && values.contains { $0.localizedStandardContains(trimmed) }
        }.sorted {
            if $0.title == $1.title { return $0.kind == .audio && $1.kind != .audio }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    private var completions: [String] {
        var choices = [String]()
        let needle = trimmed.lowercased()
        for book in matches {
            for candidate in [book.title, book.author, book.narrator ?? "", book.genre] {
                let lower = candidate.lowercased()
                guard lower.contains(needle) else { continue }
                if !choices.contains(lower) { choices.append(lower) }
                if lower.hasPrefix(needle) {
                    let words = lower.split(separator: " ")
                    for count in 1..<max(1, words.count) {
                        let prefix = words.prefix(count).joined(separator: " ")
                        if prefix.hasPrefix(needle) && !choices.contains(prefix) { choices.append(prefix) }
                    }
                }
            }
        }
        return Array(choices.prefix(4))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if !searching {
                    if focused { history }
                    if !focused || (shelf.data.searches.isEmpty && shelf.viewed.isEmpty) { discovery }
                } else if !showingResults {
                    if !completions.isEmpty {
                        heading("Suggestions")
                        forTerms(completions, source: "suggestion")
                    }
                    heading("Top Results")
                    forBooks(Array(matches.prefix(5)))
                    if matches.isEmpty { ContentUnavailableView.search(text: trimmed) }
                } else {
                    FilterBar(values: ["All", "Books", "Audiobooks", "Series", "Library"], selection: $scope)
                        .padding(.horizontal, -15).padding(.bottom, 6)
                    Divider()
                    if scope == "Series" {
                        let books = matches.filter { $0.imported == nil }
                        if let first = books.first {
                            NavigationLink(value: Destination.series(first.kind == .audio)) {
                                HStack(spacing: 14) {
                                    Cover(book: first, width: 53)
                                    VStack(alignment: .leading) {
                                        Text("Open Books Classics").font(.subheadline.bold())
                                        Text("Multiple Authors")
                                        Text("\(books.count) matching editions").foregroundStyle(.secondary)
                                    }.font(.subheadline)
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
                                }.padding(.vertical, 12)
                            }.buttonStyle(.plain).accessibilityIdentifier("search.series")
                        } else { ContentUnavailableView.search(text: trimmed) }
                    } else if matches.isEmpty {
                        ContentUnavailableView.search(text: trimmed)
                    } else { forBooks(matches) }
                }
            }.padding(.horizontal, 32).padding(.bottom, 30)
        }
        .navigationTitle(focused || searching ? "" : "Search")
        .toolbarTitleDisplayMode(focused || searching ? .inline : .inlineLarge)
        .searchable(text: $query, prompt: "Open Books")
        .autocorrectionDisabled().textInputAutocapitalization(.never)
        .searchFocused($focused)
        .onSubmit(of: .search) { submit(trimmed) }
        .onChange(of: query) { _, new in
            if new.trimmingCharacters(in: .whitespacesAndNewlines) != submitted { submitted = ""; scope = "All" }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var discovery: some View {
        Group {
            if !discover.isEmpty {
                heading("Discover")
                forBooks(discover)
            }
            heading("Trending")
            forTerms(["jane austen", "the great gatsby", "sherlock holmes", "mary shelley", "the secret garden", "edgar allan poe", "horror", "short stories"], source: "trending")
            heading("Browse Categories")
            ForEach(Array(Set(Book.catalog.map(\.genre))).sorted(), id: \.self) { genre in
                NavigationLink(value: Destination.genre(genre)) {
                    HStack {
                        Text(genre); Spacer(); Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }.frame(minHeight: 47).contentShape(Rectangle())
                }.buttonStyle(.plain)
                Divider()
            }
        }
    }

    @ViewBuilder private var history: some View {
        if !shelf.data.searches.isEmpty {
            heading("Recently Searched") { shelf.data.searches = [] }
            forTerms(shelf.data.searches, source: "history")
        }
        if !shelf.viewed.isEmpty {
            heading("Recently Viewed") { shelf.data.viewed = [] }
            forBooks(shelf.viewed)
        }
    }

    private func heading(_ title: String, clear: (() -> Void)? = nil) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).bookHeading()
                Spacer()
                if let clear {
                    Button("Clear", action: clear).font(.subheadline)
                        .accessibilityLabel("Clear \(title)")
                        .accessibilityIdentifier("search.clear." + title)
                }
            }
            Divider()
        }.padding(.top, 27)
    }

    private func forTerms(_ items: [String], source: String) -> some View {
        ForEach(Array(items.enumerated()), id: \.element) { index, term in
            Button { submit(term) } label: {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    if searching && term.lowercased().hasPrefix(trimmed.lowercased()) {
                        let start = String(term.prefix(trimmed.count))
                        let end = String(term.dropFirst(trimmed.count))
                        Text("\(Text(start))\(Text(end).foregroundStyle(.secondary))")
                    } else { Text(term) }
                    Spacer()
                }.frame(minHeight: 51).contentShape(Rectangle()).padding(.leading, 7)
            }.buttonStyle(.plain)
                .accessibilityLabel(term)
                .accessibilityIdentifier(source + "." + String(index))
            Divider()
        }
    }

    private func forBooks(_ books: [Book]) -> some View {
        ForEach(books) { book in
            CatalogRow(book: book, query: trimmed)
            Divider().padding(.leading, 65)
        }
    }
    private func submit(_ value: String) {
        guard !value.isEmpty else { return }
        query = value
        submitted = value
        scope = "All"
        shelf.recordQuery(value)
        focused = false
    }
}

struct AuthorPage: View {
    @Environment(Bookshelf.self) private var shelf
    let name: String
    var body: some View {
        let titles = shelf.all.filter { $0.author == name && shelf.state($0).hidden != true }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                CoverShelf(title: "Books", books: titles.filter { $0.kind != .audio })
                CoverShelf(title: "Audiobooks", books: titles.filter { $0.kind == .audio })
                if let genre = titles.first?.genre {
                    CoverShelf(title: "More in \(genre)", books: Book.catalog.filter { $0.genre == genre && $0.author != name })
                }
            }
        }.navigationTitle(name).navigationBarTitleDisplayMode(.inline)
    }
}

struct SeriesPage: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var format: String
    @State private var filter = "All in Series"
    @State private var order = "Popular"
    @State private var ranks = [String: Int]()
    @State private var sorting = false
    @State private var condensed = false
    init(initialAudio: Bool) { _format = State(initialValue: initialAudio ? "Audiobooks" : "Books") }

    private var audio: Bool { format == "Audiobooks" }
    private var all: [Book] {
        (audio ? shelf.audio : shelf.ebooks).filter { shelf.state($0).hidden != true }
    }
    private var books: [Book] {
        var filtered = all.filter { book in
            filter == "All in Series" || (filter == "In Library" ? shelf.owns(book) && shelf.state(book).hidden != true : shelf.state(book).completed == nil)
        }
        if !ranks.isEmpty {
            filtered.sort { ranks[$0.id, default: .max] < ranks[$1.id, default: .max] }
        }
        return filtered
    }

    private func updateRanks() async {
        let requested = order
        guard requested != "Popular" else { ranks = [:]; sorting = false; return }
        sorting = true
        let records = (shelf.ebooks + shelf.audio).map { (id: $0.id, title: $0.title, year: $0.year ?? 0) }
        let ordered = await Task.detached(priority: .userInitiated) {
            records.sorted { lhs, rhs in
                if requested == "Release Date", lhs.year != rhs.year { return lhs.year > rhs.year }
                return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
            }.map(\.id)
        }.value
        if Bookshelf.isStudying && ProcessInfo.processInfo.arguments.contains("-SlowBookNetwork") {
            try? await Task.sleep(for: .seconds(2))
        }
        guard !Task.isCancelled else { return }
        ranks = Dictionary(uniqueKeysWithValues: ordered.enumerated().map { ($1, $0) })
        sorting = false
    }

    private var placeholders: some View {
        VStack(spacing: 0) {
            ForEach(0..<max(books.count, 1), id: \.self) { index in
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 3).frame(width: audio ? 76 : 52, height: 76)
                    VStack(alignment: .leading, spacing: 9) {
                        Capsule().frame(width: index.isMultiple(of: 2) ? 130 : 111, height: 13)
                        Capsule().frame(width: 82, height: 10)
                    }
                    Spacer()
                    Capsule().frame(width: 52, height: 27)
                }.foregroundStyle(.quaternary).padding(.vertical, 12)
                Divider()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sorting by \(order)")
        .accessibilityIdentifier("series.sorting")
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: 11) {
                    ZStack {
                        ForEach(Array(all.prefix(5).enumerated().reversed()), id: \.element.id) { i, book in
                            let shift = i.isMultiple(of: 2) ? -(i / 2) : (i + 1) / 2
                            Cover(book: book, width: audio ? 188 : 142, classics: true)
                                .scaleEffect(1 - 0.105 * CGFloat(abs(shift)))
                                .offset(x: CGFloat(shift) * 45, y: CGFloat(abs(shift)) * 5)
                        }
                    }.frame(height: 224)
                    Text("Open Books Classics").font(.system(.title, design: .serif, weight: .bold))
                        .accessibilityIdentifier("series.heading")
                    Text("Multiple Authors").font(.body)
                    Text("Series · \(all.count) \(format)").foregroundStyle(.white.opacity(0.8)).font(.subheadline)
                    if let first = books.first {
                        NavigationLink(value: Destination.details(first)) {
                            VStack(spacing: 1) {
                                Text(shelf.owns(first) ? "View Your Copy" : (audio ? "Get a Free Audiobook" : "Get a Free Book")).font(.headline)
                                Text(first.title).font(.caption).lineLimit(1)
                            }.frame(maxWidth: .infinity, minHeight: 52).background(.white.opacity(0.14), in: Capsule())
                        }.padding(.top, 5)
                    }
                }
                .frame(maxWidth: .infinity).padding(28).foregroundStyle(.white).multilineTextAlignment(.center)
                .background {
                    LinearGradient(colors: audio ? [Color(rgb: 0x029974), Color(rgb: 0x044A38)] : [Color(rgb: 0xB34B1A), Color(rgb: 0x74300C)],
                                   startPoint: .top, endPoint: .bottom).padding(.top, -300)
                }
                VStack(spacing: 0) {
                    FilterBar(values: ["Books", "Audiobooks"], selection: $format).padding(.vertical, 13)
                    if books.isEmpty {
                        ContentUnavailableView {
                            Label("No matching editions", systemImage: "books.vertical")
                        } actions: { Button("Show All") { filter = "All in Series" } }
                    }
                    if sorting {
                        placeholders
                    } else {
                        ForEach(books) { book in
                            CatalogRow(book: book)
                            Divider()
                        }
                    }
                }.padding(.horizontal, 29)
                .task(id: order) { await updateRanks() }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 325
        } action: { _, compact in condensed = compact }
        .toolbarBackground(condensed ? .visible : .hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                if condensed, let first = books.first {
                    NavigationLink(value: Destination.details(first)) {
                        VStack(spacing: 1) {
                            Text(shelf.owns(first) ? "View Your Copy" : audio ? "Get a Free Audiobook" : "Get a Free Book")
                                .font(.caption.bold())
                            Text(first.title).font(.caption2).lineLimit(1)
                        }.frame(maxWidth: 210)
                    }.buttonStyle(.plain).accessibilityIdentifier("series.compactEdition")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    ShareLink(item: "Open Books Classics")
                    Divider()
                    Picker("View", selection: $filter) {
                        ForEach(["All in Series", "In Library", "Not Finished"], id: \.self) { Text($0) }
                    }.pickerStyle(.inline)
                    Divider()
                    Picker("Sort by", selection: $order) {
                        ForEach(["Popular", "Title", "Release Date"], id: \.self) { Text($0) }
                    }.pickerStyle(.inline)
                } label: { Image(systemName: "ellipsis") }
                .accessibilityIdentifier("series.options").accessibilityLabel("Series Options")
            }
        }
    }
}
