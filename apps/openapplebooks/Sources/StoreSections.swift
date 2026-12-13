import SwiftUI

struct EditionGrid: View {
    @Environment(Bookshelf.self) private var shelf
    let books: [Book]

    var body: some View {
        LazyVGrid(columns: [.init(.flexible(), alignment: .top), .init(.flexible(), alignment: .top)], spacing: 24) {
            ForEach(books) { book in
                VStack(alignment: .leading, spacing: 4) {
                    NavigationLink(value: Destination.details(book)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Cover(book: book, width: 137)
                            Text(book.title).font(.subheadline.bold()).lineLimit(2).padding(.top, 5)
                            Text(book.narrator.map { "Read by \($0)" } ?? book.author)
                                .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }.multilineTextAlignment(.leading)
                    }.buttonStyle(.plain).accessibilityIdentifier("editorial.book.\(book.id)")
                    Button {
                        if shelf.owns(book) { shelf.open(book) }
                        else { shelf.acquire(book) }
                    } label: {
                        Text(shelf.owns(book) ? book.button.uppercased() : "GET")
                            .font(.caption.bold()).padding(.horizontal, 14).padding(.vertical, 5)
                            .overlay(Capsule().stroke(.tertiary)).frame(minHeight: 44)
                    }.buttonStyle(.plain)
                        .accessibilityLabel("\(shelf.owns(book) ? book.button : "Get") \(book.title)")
                        .accessibilityIdentifier("editorial.get.\(book.id)")
                }.contextMenu { BookMenu(book: book) }
            }
        }.padding(.horizontal, 23)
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if books.isEmpty {
                    ContentUnavailableView("No Titles", systemImage: "books.vertical")
                } else {
                    CoverShelf(title: "Start Here", books: books, destination: .grid(genre, books),
                               jacketWidth: audio ? 134 : 118)
                    StoreRibbon(title: "Reader Favorites", note: "A selection from the free catalog.",
                                books: Array(books.reversed()), background: 0x98253D)
                    VStack(alignment: .leading, spacing: 10) {
                        sectionLink("Top \(genre)", .grid(genre, books))
                            .accessibilityIdentifier("genre.top")
                        ForEach(Array(books.prefix(3).enumerated()), id: \.element.id) { rank, book in
                            CatalogRow(book: book, rank: rank + 1)
                            Divider()
                        }
                    }.padding(27)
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
        }.navigationTitle(genre)
    }
}

struct StoreRibbon: View {
    let title: String
    let note: String
    let books: [Book]
    let background: UInt32

    var body: some View {
        if !books.isEmpty {
            VStack(alignment: .leading, spacing: 5) {
                sectionLink(title, .grid(title, books))
                    .padding(.horizontal, 30).accessibilityIdentifier("ribbon." + title)
                Text(note).font(.subheadline).opacity(0.82).padding(.horizontal, 30)
                ScrollView(.horizontal) {
                    HStack(spacing: 16) {
                        ForEach(books) { item in
                            NavigationLink(value: Destination.details(item)) {
                                Cover(book: item, width: item.kind == .audio ? 170 : 142)
                            }.buttonStyle(.plain).accessibilityLabel(item.credit)
                        }
                    }.padding(.top, 18).padding(.bottom, 12).scrollTargetLayout()
                }.scrollTargetBehavior(.viewAligned).scrollIndicators(.hidden)
                    .contentMargins(.horizontal, 30, for: .scrollContent)
            }
            .padding(.vertical, 25).foregroundStyle(.white)
            .background(Color(rgb: background).gradient)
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
