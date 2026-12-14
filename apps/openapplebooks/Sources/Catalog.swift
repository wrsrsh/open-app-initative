import SwiftUI

struct HomeView: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var terms = false

    private var startingLibrary: Bool {
        shelf.library.isEmpty && shelf.recent.isEmpty && shelf.wants.isEmpty
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if startingLibrary {
                    FirstLibraryGallery()
                    GoalsSummary(compact: true).padding(.top, 22).padding(.bottom, 28)
                }
                if !shelf.recent.isEmpty {
                    Text("Continue").bookHeading().padding(.horizontal, 32).padding(.top, 18)
                    ScrollView(.horizontal) {
                        HStack(spacing: 16) {
                            ForEach(shelf.recent) { book in ContinueCard(book: book) }
                        }.scrollTargetLayout().padding(.vertical, 14)
                    }
                    .contentMargins(.horizontal, 32, for: .scrollContent)
                    .scrollTargetBehavior(.viewAligned).scrollIndicators(.hidden)
                }
                let foregroundWants = !shelf.wants.isEmpty && shelf.recent.allSatisfy { shelf.state($0).completed != nil }
                if foregroundWants {
                    CoverShelf(title: "Want to Read", books: shelf.wants, destination: .shelf(.want),
                               subtitle: "Books you would like to read next.")
                }
                // A single unfinished title gets a Continue card. Start
                // recommendations when the reader has expressed another interest.
                if shelf.recent.count >= 2 || !shelf.wants.isEmpty {
                    Text("Top Picks").bookHeading().padding(.horizontal, 32).padding(.top, 14)
                    ScrollView(.horizontal) {
                        HStack(spacing: 16) {
                            ForEach(0..<2, id: \.self) { number in
                                let title = ["Current Bestsellers", "The Classics"][number]
                                let description = ["Explore popular books.", "Start a timeless favorite."][number]
                                let choices = Array(shelf.ebooks.dropFirst(number * 3).prefix(5))
                                NavigationLink(value: number == 0 ? Destination.bestsellers : Destination.series(false)) {
                                    VStack(alignment: .leading, spacing: 0) {
                                        HStack(spacing: 10) {
                                            if let first = choices.first { Cover(book: first, width: 128) }
                                            ForEach([1, 3], id: \.self) { offset in
                                                VStack(spacing: 10) {
                                                    ForEach(Array(choices.dropFirst(offset).prefix(2))) { book in
                                                        Cover(book: book, width: 60)
                                                    }
                                                }
                                            }
                                        }.padding(.leading, 15)
                                            .frame(width: 242, height: 258, alignment: .leading).clipped()
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(title).font(.subheadline.bold())
                                            Text(description).font(.subheadline).foregroundStyle(.secondary)
                                        }.padding(.horizontal, 16).padding(.bottom, 20)
                                    }
                                    .background(Color(.systemBackground), in: .rect(cornerRadius: 16))
                                    .clipShape(.rect(cornerRadius: 16)).shadow(color: .black.opacity(0.11), radius: 7, y: 2)
                                }.buttonStyle(.plain).accessibilityIdentifier("home.picks.\(number)")
                            }
                            ForEach([Feature.month, .staff, .club], id: \.self) { feature in FeatureCard(feature: feature) }
                        }.scrollTargetLayout().padding(.top, 15).padding(.bottom, 32)
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .contentMargins(.horizontal, 32, for: .scrollContent).scrollIndicators(.hidden)
                    .background(shelfGradient)
                    .accessibilityIdentifier("home.features")
                }
                CoverShelf(title: "Current Bestsellers", books: shelf.visibleBooks(["frankenstein", "pride", "styles", "gatsby", "dalloway", "garden"]), destination: .bestsellers, subtitle: "See what’s popular right now.")
                if shelf.data.displayAudio {
                    CoverShelf(title: "The Free Audio Collection", books: shelf.audio,
                               destination: .feature(.listen), subtitle: "Everyday listens from LibriVox.", jacketWidth: 156)
                }
                CoverShelf(title: "Start Reading for Free", books: shelf.visibleBooks(["holmes", "garden", "dorian", "walden", "dalloway"]),
                           jacketWidth: 156)
                if !foregroundWants && !shelf.wants.isEmpty {
                    CoverShelf(title: "Want to Read", books: shelf.wants, destination: .shelf(.want), subtitle: "Books you would like to read next.")
                }
                if !shelf.recommendations.isEmpty { CoverShelf(title: "You Might Like", books: shelf.recommendations) }
                CoverShelf(title: "Free in Mysteries & Thrillers", books: shelf.visibleBooks(["styles", "holmes", "dracula", "dorian", "frankenstein"]),
                           subtitle: "Follow a trail of clues.", jacketWidth: 71)
                CoverShelf(title: "Readers’ Favorites", books: shelf.visibleBooks(["dorian", "meditations", "time", "gatsby", "gulliver"]),
                           jacketWidth: 156)
                CoverShelf(title: "Love & Friendship", books: shelf.visibleBooks(["pride", "gatsby", "dalloway", "garden", "dorian"]),
                           subtitle: "First impressions, old friends and second chances.", jacketWidth: 71)
                CoverShelf(title: "Lives & Letters", books: shelf.visibleBooks(["douglass", "walden", "meditations"]), jacketWidth: 89)
                if !startingLibrary { GoalsSummary(compact: true).padding(.vertical, 32) }
                Button { terms = true } label: {
                    Label("Terms & Conditions", systemImage: "chevron.right")
                        .labelStyle(.titleOnly)
                        .font(.footnote)
                }.foregroundStyle(.secondary).padding(32).accessibilityIdentifier("home.terms")
            }
        }
        .navigationTitle("Home").toolbarTitleDisplayMode(.inlineLarge)
        .sheet(isPresented: $terms) { CatalogTerms() }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: Destination.goals) {
                    Circle().trim(from: 0, to: 0.77).stroke(.cyan.opacity(0.4), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(132))
                        .overlay {
                            Circle().trim(from: 0, to: min(0.77, 0.77 * Double(shelf.today) / Double(shelf.data.minutesGoal * 60)))
                                .stroke(.cyan, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(132))
                        }
                        .overlay {
                            Text("\(shelf.today / 60)").font(.subheadline.bold()).foregroundStyle(.cyan)
                            Text("\(shelf.data.minutesGoal)").font(.system(size: 8, weight: .bold)).offset(y: 15)
                        }
                        .frame(width: 32, height: 32)
                }.accessibilityLabel("Reading Goals").accessibilityIdentifier("books.goals")
            }.sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) { AccountButton() }.sharedBackgroundVisibility(.hidden)
        }
    }
}

private struct FirstLibraryGallery: View {
    @Environment(Bookshelf.self) private var shelf

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                Text("More to Explore").bookHeading().padding(.top, 26)
                row("Fiction & Literature", key: "fiction", ids: ["gatsby", "gulliver", "pride", "dalloway", "dorian"])
                    .padding(.top, 13)
                row("Non-Fiction", key: "nonfiction", ids: ["meditations", "walden", "douglass"])
                    .padding(.top, 38)
            }
            .padding(.horizontal, 31).padding(.bottom, 31)
            .background(shelfGradient)
            CoverShelf(title: "All-Time Bestsellers", books: shelf.visibleBooks(["meditations", "pride", "holmes", "garden", "gatsby"]),
                       jacketWidth: 156)
        }
    }

    @ViewBuilder
    private func row(_ title: String, key: String, ids: [String]) -> some View {
        let books = shelf.visibleBooks(ids)
        if !books.isEmpty {
            NavigationLink(value: Destination.list(title, books)) {
                HStack(spacing: 4) {
                    Text(title).font(.system(.title3, design: .serif, weight: .bold))
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 17)
                    GeometryReader { frame in
                        ZStack(alignment: .topLeading) {
                            ForEach(Array(books.prefix(3).enumerated()), id: \.element.id) { index, book in
                                Cover(book: book, width: 115)
                                    .offset(x: 9 + CGFloat(index) * frame.size.width * 0.31, y: 18)
                            }
                        }
                    }.frame(maxWidth: .infinity)
                }
                .frame(minHeight: 179)
                .background(Color(.systemBackground))
                .clipShape(.rect(cornerRadius: 12))
                .shadow(color: .black.opacity(0.18), radius: 9, y: 6)
                .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
            }.buttonStyle(.plain).accessibilityLabel(title)
                .accessibilityIdentifier("explore." + key)
        }
    }
}

extension Text {
    func bookHeading() -> some View {
        font(.system(.title2, design: .serif, weight: .bold)).accessibilityAddTraits(.isHeader)
    }
}

var shelfGradient: LinearGradient {
    LinearGradient(colors: [Color(.systemBackground), Color(.secondarySystemBackground)],
                   startPoint: .top, endPoint: .bottom)
}

struct ContinueCard: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    var body: some View {
        let finished = shelf.state(book).completed != nil
        VStack(spacing: 0) {
        HStack(spacing: 0) {
            Button { shelf.open(book) } label: {
                HStack(spacing: 10) {
                    Cover(book: book, width: book.kind == .audio ? 50 : 35)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(book.title).font(.subheadline.weight(.medium)).lineLimit(1)
                        Text(book.author).lineLimit(1)
                        Text(shelf.status(book)).foregroundStyle(.white.opacity(0.75)).lineLimit(1)
                    }.font(.subheadline).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Continue \(book.title), \(book.kind.rawValue)")
                .accessibilityIdentifier("continue.\(book.id)").contextMenu { BookMenu(book: book) }
            MoreButton(book: book)
        }
        if finished {
            HStack(spacing: 8) {
                Text("Tap to Rate").font(.caption)
                Spacer()
                StarRating(book: book, compact: true)
            }.padding(.top, 6)
        }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10).frame(width: 242, height: finished ? 118 : 80)
        .background {
            let tint = book.id == "prideAudio" ? Color(rgb: 0x266C52) : book.tint
            LinearGradient(colors: [tint, tint.opacity(0.83), Color.gray.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .background(tint)
        }
        .clipShape(.rect(cornerRadius: 11))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
    }
}

func sectionLink(_ title: String, _ destination: Destination, compact: Bool = false) -> some View {
    NavigationLink(value: destination) {
        HStack(spacing: 6) {
            Text(title).font(.system(compact ? .headline : .title2, design: .serif, weight: .bold))
                .multilineTextAlignment(.leading)
            Image(systemName: "chevron.right").font(compact ? .caption.bold() : .headline.bold()).foregroundStyle(.tertiary)
        }.contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(.isHeader)
}

struct CoverShelf: View {
    let title: String
    let books: [Book]
    var destination: Destination?
    var subtitle: String?
    var jacketWidth: CGFloat?

    private var compact: Bool { subtitle == nil && (jacketWidth ?? 156) <= 80 }
    private func width(_ book: Book) -> CGFloat {
        if let jacketWidth { return compact && book.kind != .audio ? min(72, jacketWidth) : jacketWidth }
        return book.kind == .audio ? 164 : 146
    }

    var body: some View {
        if !books.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                if compact { Divider().padding(.horizontal, 30) }
                sectionLink(title, destination ?? .list(title, books), compact: compact)
                    .accessibilityIdentifier("shelf." + title)
                    .padding(.horizontal, 30)
                    .padding(.top, compact ? 15 : 22)
                if let subtitle {
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 30).padding(.top, 2)
                }
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 16) {
                        ForEach(books) { book in
                            let ranked = destination == .bestsellers
                            NavigationLink(value: ranked ? Destination.bestseller(book) : .details(book)) {
                                Cover(book: book, width: width(book), classics: ranked)
                            }.buttonStyle(.plain)
                                .accessibilityLabel(book.credit)
                                .accessibilityIdentifier((ranked ? "current." : "cover.") + book.id)
                                .contextMenu { BookMenu(book: book) }
                        }
                    }.scrollTargetLayout()
                        .padding(.top, subtitle == nil ? (compact ? 19 : 24) : 15)
                        .padding(.bottom, compact ? 35 : 33)
                }
                .contentMargins(.horizontal, 30, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
            }
            .background {
                if !compact {
                    LinearGradient(colors: [Color(.systemBackground), Color(.secondarySystemBackground)],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
        }
    }
}

struct BookStore: View {
    @Environment(Bookshelf.self) private var shelf
    let audio: Bool
    @State private var terms = false
    private var all: [Book] { audio ? shelf.audio : shelf.ebooks }
    private var genres: [String] { Array(Set(all.map(\.genre))).sorted() }
    private var ranked: [Book] { shelf.chartTitles(audio: audio) }
    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ScrollView(.horizontal) {
                    HStack(spacing: 16) {
                        ForEach(Array(all.prefix(3).enumerated()), id: \.element.id) { index, book in
                            NavigationLink(value: Destination.details(book)) {
                                Spotlight(book: book, editions: Array(all.dropFirst(index)) + Array(all.prefix(index)), index: index)
                                    .containerRelativeFrame(.horizontal)
                            }.buttonStyle(.plain)
                                .accessibilityLabel(book.credit)
                                .accessibilityIdentifier("feature.\(book.id)")
                        }
                    }.scrollTargetLayout().padding(.top, 40).padding(.bottom, 39)
                }
                .contentMargins(.horizontal, 32, for: .scrollContent).scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden).background(shelfGradient)
                VStack(alignment: .leading, spacing: 0) {
                    sectionLink("New & Trending", .grid("New & Trending", all))
                        .accessibilityIdentifier("store.trending").padding(.horizontal, 32)
                    Text(audio ? "Notable audiobooks from LibriVox." : "Notable books from the collection.")
                        .font(.subheadline).foregroundStyle(.secondary).padding(.horizontal, 32).padding(.top, 3)
                    ScrollView(.horizontal) {
                        LazyHGrid(rows: [GridItem(.fixed(audio ? 92 : 109)), GridItem(.fixed(audio ? 92 : 109))], spacing: 16) {
                            ForEach(all) { book in
                                NavigationLink(value: Destination.details(book)) {
                                    Cover(book: book, width: audio ? 87 : 70)
                                }.buttonStyle(.plain).accessibilityLabel(book.credit)
                                    .accessibilityIdentifier("store.\(book.id)")
                            }
                        }.padding(.vertical, 27).scrollTargetLayout()
                    }.scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned)
                        .contentMargins(.horizontal, 32, for: .scrollContent)
                }.padding(.top, 28).background(shelfGradient)
                VStack(alignment: .leading, spacing: 14) {
                    sectionLink(audio ? "Top Audiobooks" : "Top Charts", .charts(audio))
                        .accessibilityIdentifier("store.charts")
                    ForEach(Array(ranked.prefix(3).enumerated()), id: \.element.id) { position, book in
                        CatalogRow(book: book, rank: position + 1)
                    }
                }.padding(30).background(shelfGradient)
                Text("More to Explore").bookHeading().padding(.horizontal, 32).padding(.top, 26)
                ScrollView(.horizontal) {
                    HStack(spacing: 16) {
                        ExploreBanner(audio: audio)
                        if audio {
                            NavigationLink(value: Destination.feature(.listen)) {
                                Text("Books You’ve Always Meant to Read").font(.system(.title2, design: .serif, weight: .bold))
                                    .frame(width: 232, height: 166).padding(.horizontal, 18)
                                    .background(Feature.listen.ink, in: .rect(cornerRadius: 15)).foregroundStyle(.black)
                            }.accessibilityIdentifier("store.audioFeature")
                        } else {
                            ForEach([Feature.staff, .month, .club], id: \.self) { item in
                                NavigationLink(value: Destination.feature(item)) {
                                    Text(item.rawValue).font(.title2.bold()).frame(width: 242, height: 166)
                                        .background(item.ink, in: .rect(cornerRadius: 15)).foregroundStyle(.black)
                                }
                            }
                        }
                    }.padding(.vertical, 22).scrollTargetLayout()
                }
                .scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned)
                .contentMargins(.horizontal, 32, for: .scrollContent).background(shelfGradient)
                if audio {
                    StoreRibbon(title: "Audiobooks We Love", note: "Discover a familiar story in a new voice.",
                                books: all, background: 0x415263)
                    Text("Listen by Genre").bookHeading().padding(.horizontal, 30).padding(.top, 24)
                    ForEach(genres, id: \.self) { name in
                        CoverShelf(title: name, books: all.filter { $0.genre == name },
                                   destination: .storeGenre(name, true), jacketWidth: 80)
                    }
                    CoverShelf(title: "Under Four Minutes", books: all.filter { $0.genre == "Poetry" },
                               destination: .grid("Under Four Minutes", all.filter { $0.genre == "Poetry" }))
                } else {
                    CoverShelf(title: "Top Free", books: Array(all.prefix(7)))
                    CoverShelf(title: "Mysteries & Thrillers", books: all.filter { ["holmes", "styles", "dracula"].contains($0.id) })
                    CoverShelf(title: "Fiction & Literature", books: all.filter { ["frankenstein", "gulliver", "dalloway", "dorian"].contains($0.id) })
                    CoverShelf(title: "Non-Fiction", books: all.filter { $0.genre == "Non-Fiction" })
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Genres").bookHeading().padding(.bottom, 11).accessibilityIdentifier("store.genres")
                    ForEach(genres, id: \.self) { genre in
                        NavigationLink(value: Destination.storeGenre(genre, audio)) {
                            HStack {
                                Label(genre, systemImage: "books.vertical")
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                            }.frame(minHeight: 48)
                        }
                        Divider()
                    }
                }.padding(.horizontal, 32).padding(.top, 30)
                Button { terms = true } label: {
                    HStack(spacing: 6) {
                        Text("Terms and Conditions")
                        Image(systemName: "chevron.right").font(.footnote)
                    }
                }.foregroundStyle(.secondary).padding(30).accessibilityIdentifier("store.terms")
            }
        }
        .navigationTitle(audio ? "Audiobooks" : "Book Store").toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Sections") {
                    Section("Book Store Sections") {
                        NavigationLink("Top Charts", value: Destination.charts(audio))
                        NavigationLink("Open Books Classics", value: Destination.series(audio))
                        if audio {
                            NavigationLink(Feature.listen.rawValue, value: Destination.feature(.listen))
                                .accessibilityIdentifier("store.audioPicks")
                        } else {
                            NavigationLink("Book Clubs", value: Destination.feature(.club))
                            NavigationLink("Staff Picks", value: Destination.feature(.staff))
                        }
                        NavigationLink(audio ? "Free Audiobooks" : "Free Books", value: Destination.grid("Free Classics", all))
                        NavigationLink("New & Trending", value: Destination.grid("New & Trending", all))
                    }
                    Section("Genres") {
                        Menu("All Genres") {
                            ForEach(genres, id: \.self) { genre in
                                NavigationLink(genre, value: Destination.storeGenre(genre, audio))
                                    .accessibilityIdentifier("genre.option." + genre)
                            }
                        }.accessibilityIdentifier("store.allGenres")
                        ForEach(genres.prefix(3), id: \.self) { genre in
                            NavigationLink(genre, value: Destination.storeGenre(genre, audio))
                        }
                    }
                }.accessibilityIdentifier("store.sections")
            }
        }
        .sheet(isPresented: $terms) { CatalogTerms() }
    }
}

struct CatalogTerms: View {
    var body: some View {
        NavigationStack {
            List {
                Text("This independent catalog includes free public domain editions and recordings. Get adds a title to this device without a purchase.")
                Link("Standard Ebooks", destination: URL(string: "https://standardebooks.org/about")!)
                Link("LibriVox", destination: URL(string: "https://librivox.org/pages/public-domain/")!)
            }
            .navigationTitle("Terms and Conditions").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
        }.presentationDetents([.medium])
    }
}

struct Spotlight: View {
    let book: Book
    let editions: [Book]
    let index: Int
    var body: some View {
        let audio = book.kind == .audio
        VStack(alignment: .leading, spacing: 9) {
            Text(["FREE CLASSICS", "STAFF PICKS", "GREAT STORIES"][index])
                .font(.caption.bold()).tracking(0.3)
            Text(index == 0 ? (audio ? "Listen to Pride and Prejudice on your next trip." : "Start your classics collection with Jane Austen.") : book.title)
                .font(.system(.title2, design: .serif, weight: .bold)).lineLimit(2)
                .multilineTextAlignment(.leading).minimumScaleFactor(0.72)
                .frame(minHeight: 56, alignment: .top)
            ZStack {
                Color(rgb: index == 0 ? (audio ? 0xB28DD0 : 0xB4CF58) : index == 1 ? 0xC9A66C : 0x96B6D3)
                HStack(spacing: 14) {
                    ForEach(0..<3, id: \.self) { column in
                        VStack(spacing: 12) {
                            ForEach(0..<3, id: \.self) { row in
                                let offset = (column + 3 * row) % editions.count
                                Cover(book: editions[offset], width: 82)
                            }
                        }.offset(y: column == 1 ? 0 : 47)
                    }
                }
            }.frame(height: 224).clipShape(.rect(cornerRadius: 11))
                .shadow(color: .black.opacity(0.2), radius: 10, y: 8)
        }
    }
}

struct BookList: View {
    let title: String
    let books: [Book]
    var body: some View {
        ScrollView {
            LazyVStack {
                ForEach(books) { book in
                    BookRow(book: book, openOnTap: title == "Continue")
                    Divider()
                }
            }.padding(.horizontal, 20)
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
