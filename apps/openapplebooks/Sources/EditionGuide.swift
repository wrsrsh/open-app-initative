import SwiftUI

struct ListenersNote: View {
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Rectangle().frame(height: 0.6)
                Image(systemName: "book.pages.fill")
                Rectangle().frame(height: 0.6)
            }.foregroundStyle(.secondary).frame(width: 112)
            Text("Open Books Review").font(.system(.headline, design: .serif, weight: .bold))
            Text("Listen to the pauses between Mr. and Mrs. Bennet’s opening volleys. Elizabeth Klett gives each a different rhythm. A few lines in, we can already tell who has been rehearsing this conversation and who is making it up as he goes.")
                .font(.system(.body, design: .serif)).lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
            Divider().padding(.top, 16)
        }
        .padding(.horizontal, 32).padding(.top, 22)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("books.listenersNote")
    }
}

struct RelatedEditions: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book

    private var audio: Bool { book.kind == .audio }
    private var editions: [Book] {
        Book.catalog.filter { candidate in
            candidate != book && shelf.state(candidate).hidden != true && shelf.state(candidate).preference != -1
        }
    }

    var body: some View {
        let catalog = editions
        let series = catalog.filter { $0.kind == book.kind }
        let authorAudio = catalog.filter { $0.kind == .audio && $0.author == book.author }
        let neighbors = series.filter { $0.title != book.title && $0.genre == book.genre }
        let novels = catalog.filter { $0.genre == "Fiction & Literature" && $0.kind == .ebook }
        let like = neighbors.isEmpty ? (audio ? series : novels) : neighbors
        CoverShelf(title: "Other \(audio ? "Audiobooks" : "Books") in This Series",
                   books: Array(series.prefix(8)), destination: .series(audio))
        relatedShelf("More Audiobooks by \(book.author)", books: authorAudio, namespace: "author")
        relatedShelf(audio ? "More Audiobooks Like This" : "More Books Like This",
                     books: like, namespace: "related", identifier: "More Like This")
        if !neighbors.isEmpty {
            CoverShelf(title: "Fiction & Literature", books: novels, jacketWidth: 82)
        } else {
            let favorites = catalog.filter { $0.kind == .ebook && $0.genre != "Fiction & Literature" }
            CoverShelf(title: "More Free Classics", books: Array(favorites.prefix(8)), jacketWidth: 82)
        }
    }

    @ViewBuilder
    private func relatedShelf(_ title: String, books: [Book], namespace: String, identifier: String? = nil) -> some View {
        if !books.isEmpty {
            Divider().padding(.horizontal, 32)
            VStack(alignment: .leading, spacing: 0) {
                sectionLink(title, .list(title, books), compact: true)
                    .accessibilityIdentifier("shelf." + (identifier ?? title))
                    .padding(.horizontal, 32).padding(.top, 17)
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(books) { candidate in
                            EditionTile(book: candidate, namespace: namespace).frame(width: 156)
                        }
                    }
                    .scrollTargetLayout().padding(.top, 17).padding(.bottom, 12)
                }
                .contentMargins(.horizontal, 32, for: .scrollContent)
                .scrollIndicators(.hidden)
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }
}

struct ReadingRequirements: View {
    let book: Book
    private var system: String? { Bundle.main.object(forInfoDictionaryKey: "MinimumOSVersion") as? String }
    private var version: String? { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Requirements").bookHeading()
            if let system { Text("Requires iOS \(system) or later.").foregroundStyle(.secondary) }
            if book.id == "prideAudio" {
                Text("The opening tracks are on this device. Later chapters need an internet connection to download from the Internet Archive.")
                    .foregroundStyle(.secondary)
            } else {
                Text(book.kind == .audio ? "Listen offline with this copy." : "Read offline with this copy.")
                    .foregroundStyle(.secondary)
            }
            if let version {
                Divider().padding(.vertical, 12)
                Text("Version").bookHeading()
                Text("Open Books \(version)").foregroundStyle(.secondary)
            }
        }
        .font(.subheadline).lineSpacing(2).padding(.horizontal, 32)
    }
}
