import SwiftUI

struct EditionGrid: View {
    let books: [Book]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading), count: 2),
                  alignment: .leading, spacing: 19) {
            ForEach(books) { book in
                EditionTile(book: book)
            }
        }
        .padding(.horizontal, 30)
    }
}

/// A square listen and a tall printed edition use the same title and action
/// baselines. Let each jacket use its column instead of fixing the image size.
struct EditionTile: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    var namespace = "editorial"

    private var ratio: CGFloat {
        if book.kind == .audio { return 1 }
        return book.id == "frankenstein" ? 1 / 1.56 : 1 / 1.48
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            NavigationLink(value: Destination.details(book)) {
                VStack(alignment: .leading, spacing: 0) {
                    GeometryReader { bounds in
                        Cover(book: book, width: max(1, bounds.size.width))
                    }
                    .aspectRatio(ratio, contentMode: .fit)
                    Text(book.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                        .padding(.top, 11)
                    Text(book.narrator.map { "Read by \($0)" } ?? book.author)
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(book.credit)
            .accessibilityIdentifier("\(namespace).book.\(book.id)")
            Button {
                if shelf.owns(book) { shelf.open(book) }
                else { shelf.acquire(book) }
            } label: {
                Text(shelf.owns(book) ? book.button.uppercased() : "GET")
                    .font(.caption2.bold()).padding(.horizontal, 10).padding(.vertical, 2)
                    .overlay(Capsule().stroke(.tertiary))
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(shelf.owns(book) ? book.button : "Get") \(book.title)")
            .accessibilityIdentifier("\(namespace).get.\(book.id)")
        }
        .contextMenu { BookMenu(book: book) }
    }
}

struct CatalogGridPage: View {
    @Environment(Bookshelf.self) private var shelf
    let title: String
    let books: [Book]
    var body: some View {
        let visible = books.filter { shelf.state($0).hidden != true }
        ScrollView {
            if visible.isEmpty {
                ContentUnavailableView("No Titles", systemImage: "books.vertical")
            } else {
                EditionGrid(books: visible).padding(.vertical, 22)
            }
        }
        .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
    }
}

struct StoreGenrePage: View {
    @Environment(Bookshelf.self) private var shelf
    let genre: String
    let audio: Bool

    private var books: [Book] {
        (audio ? shelf.audio : shelf.ebooks).filter { $0.genre == genre && shelf.state($0).hidden != true }
    }
    private var related: [Book] {
        if audio { return shelf.audio.filter { $0.genre != genre && shelf.state($0).hidden != true } }
        return shelf.visibleBooks(["pride", "gatsby", "dorian", "dalloway", "frankenstein", "garden", "treasure", "gulliver"])
    }
    private var subcategory: String { audio ? "Short Listens" : "Book Club Picks" }

    /// Saved editions lead the rail and the rest keep their catalog order.
    /// An already finished or hidden title shouldn't return as an unread pick.
    private var stillToRead: [Book] {
        let saved = Set(shelf.data.want)
        let candidates = starters.filter { shelf.state($0).completed == nil && shelf.state($0).hidden != true }
        return candidates.filter { saved.contains($0.id) } + candidates.filter { !saved.contains($0.id) }
    }

    private var starters: [Book] {
        if audio || genre != "Fiction & Literature" { return books }
        return books + related.filter { !books.contains($0) }
    }

    private var discovery: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(genre).font(.system(.largeTitle, design: .serif, weight: .bold))
                .padding(.horizontal, 30).padding(.top, 18)
                .accessibilityAddTraits(.isHeader)
            sectionLink("Start Here", .grid(genre, starters))
                .padding(.horizontal, 30).padding(.top, 26)
                .accessibilityIdentifier("shelf.Start Here")
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 15) {
                    if let lead = starters.first { coverLink(lead, width: 155) }
                    ForEach(Array(stride(from: 1, to: starters.count, by: 2)), id: \.self) { index in
                        VStack(spacing: 13) {
                            coverLink(starters[index], width: 73)
                            if starters.indices.contains(index + 1) {
                                coverLink(starters[index + 1], width: 73)
                            }
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(.top, 26).padding(.bottom, 37)
            }
            .contentMargins(.horizontal, 30, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
        }
        .background(LinearGradient(colors: [Color(.systemBackground), Color(.secondarySystemBackground)],
                                   startPoint: .top, endPoint: .bottom))
    }

    private func coverLink(_ book: Book, width: CGFloat) -> some View {
        NavigationLink(value: Destination.details(book)) {
            Cover(book: book, width: width)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(book.credit)
        .accessibilityIdentifier("cover." + book.id)
        .contextMenu { BookMenu(book: book) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if books.isEmpty {
                    ContentUnavailableView("No Titles", systemImage: "books.vertical")
                } else {
                    if audio {
                        CoverShelf(title: "Start Here", books: books, destination: .grid(genre, books),
                                   jacketWidth: 134)
                    } else { discovery }
                    StoreRibbon(title: "Reader Favorites", note: "A selection from the free catalog.",
                                books: Array(books.reversed()), background: 0x792345)
                    VStack(alignment: .leading, spacing: 10) {
                        sectionLink("Top \(genre)", .grid(genre, books))
                            .accessibilityIdentifier("genre.top")
                        ForEach(Array(books.prefix(3).enumerated()), id: \.element.id) { rank, book in
                            CatalogRow(book: book, rank: rank + 1)
                            Divider()
                        }
                    }.padding(27)
                    if genre == "Fiction & Literature" && !audio {
                        let pending = stillToRead
                        CoverShelf(title: "Still to Read", books: pending,
                                   destination: .grid("Still to Read", pending),
                                   subtitle: "Your saved titles come first.", jacketWidth: 159)
                    }
                    StoreRibbon(title: audio ? "Listen Next" : "Our Favorite Fiction",
                                note: "Editors’ picks for your next free hour.", books: related, background: 0x38516E)
                }
                Text("More in \(genre)").bookHeading().padding(.horizontal, 30).padding(.top, 28)
                    .accessibilityIdentifier("genre.more")
                CoverShelf(title: subcategory, books: related, destination: .grid(subcategory, related),
                           jacketWidth: audio ? 98 : 78)
                if !audio {
                    let adaptations = shelf.visibleBooks(["garden", "styles", "pride", "gatsby", "holmes"])
                    CoverShelf(title: "Books on Screen", books: adaptations,
                               destination: .grid("Books on Screen", adaptations), jacketWidth: 78)
                    let early = related.filter { ($0.year ?? 0) < 1900 }
                    CoverShelf(title: "Nineteenth-Century Novels", books: early,
                               destination: .grid("Nineteenth-Century Novels", early), jacketWidth: 78)
                }
            }
        }
        .navigationTitle(audio ? genre : "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
    }
}

struct StoreRibbon: View {
    let title: String
    let note: String
    let books: [Book]
    let background: UInt32
    var compact = false

    var body: some View {
        if !books.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                sectionLink(title, .grid(title, books), compact: compact)
                    .padding(.horizontal, 30).accessibilityIdentifier("ribbon." + title)
                if !compact { Text(note).font(.subheadline).opacity(0.82).padding(.horizontal, 30) }
                ScrollView(.horizontal) {
                    HStack(spacing: 16) {
                        ForEach(books) { item in
                            NavigationLink(value: Destination.details(item)) {
                                Cover(book: item, width: compact ? 162 : item.kind == .audio ? 164 : 156)
                            }.buttonStyle(.plain).accessibilityLabel(item.credit)
                        }
                    }.padding(.top, 18).padding(.bottom, 12).scrollTargetLayout()
                }.scrollTargetBehavior(.viewAligned).scrollIndicators(.hidden)
                    .contentMargins(.horizontal, 30, for: .scrollContent)
            }
            .padding(.vertical, 25).foregroundStyle(.white)
            .background {
                if compact { Color(rgb: background) }
                else { Rectangle().fill(Color(rgb: background).gradient) }
            }
        }
    }
}

struct ExploreBanner: View {
    let audio: Bool
    private var title: String { audio ? "Poetry" : "Romance" }
    var body: some View {
        NavigationLink(value: Destination.storeGenre(title, audio)) {
            ZStack(alignment: .bottomLeading) {
                Color(rgb: audio ? 0xD0E2EA : 0xFFD1D8)
                Image(systemName: audio ? "waveform" : "heart.fill")
                    .font(.system(size: 94, weight: .bold))
                    .foregroundStyle(audio ? Color(rgb: 0x224A61) : Color(rgb: 0xE0525C))
                    .rotationEffect(.degrees(audio ? -15 : 12)).offset(x: 180, y: -42)
                Text(title).font(.system(.title, design: .serif, weight: .black))
                    .foregroundStyle(Color(rgb: audio ? 0x124558 : 0x8E2733)).padding(22)
            }.frame(width: 300, height: 166).clipShape(.rect(cornerRadius: 15))
        }.buttonStyle(.plain).accessibilityIdentifier("store.exploreGenre")
    }
}
