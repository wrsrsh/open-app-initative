import SwiftUI

extension Book: ChartEdition {}

extension Bookshelf {
    func chartTitles(audio: Bool, selection: ChartSelection = ChartSelection()) -> [Book] {
        let books = audio ? self.audio : ebooks
        let ratings = Dictionary(uniqueKeysWithValues: books.map { ($0.id, state($0).rating) })
        let hidden = Set(books.filter { state($0).hidden == true }.map(\.id))
        return selection.ranked(in: books, hidden: hidden, ratings: ratings, recent: data.recent)
    }
}

struct ChartsPage: View {
    @Environment(Bookshelf.self) private var shelf
    private let audio: Bool
    private let expanded: Bool
    @State private var selection: ChartSelection
    @State private var overClassics = false

    init(audio: Bool, selection: ChartSelection? = nil) {
        self.audio = audio
        self.expanded = selection != nil
        _selection = State(initialValue: selection ?? ChartSelection())
    }

    private var catalog: [Book] { shelf.chartTitles(audio: audio) }
    private var ranked: [Book] { shelf.chartTitles(audio: audio, selection: selection) }

    var body: some View {
        let rows = ranked
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if rows.isEmpty { empty }
                else if expanded {
                    VStack(alignment: .leading, spacing: 0) {
                        chartRows(rows)
                        explanation
                    }.padding(.horizontal, 30)
                } else {
                    covers(rows)
                    if selection == ChartSelection() {
                        let category = audio ? "Poetry" : "Fiction & Literature"
                        let spotlight = catalog.filter { $0.genre == category }
                        if !spotlight.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                sectionLink(category, .rankings(audio, ChartSelection(genre: category)))
                                    .accessibilityIdentifier("charts.category")
                                chartRows(Array(spotlight.prefix(3)))
                            }.padding(30).background(shelfGradient)
                        }
                        classics
                    }
                    explanation.padding(.horizontal, 30)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .id(selection)
        .navigationTitle(expanded ? selection.title : "Top Charts")
        .toolbarBackground(overClassics ? Color(rgb: 0x262626) : Color(.systemBackground), for: .navigationBar)
        .toolbarBackground(overClassics ? .visible : .automatic, for: .navigationBar)
        .toolbarColorScheme(overClassics ? .dark : nil, for: .navigationBar)
        .onChange(of: selection) { _, _ in overClassics = false }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { chartMenu }
        }
    }

    private var chartMenu: some View {
        Menu {
            Picker("Ranking", selection: $selection.order) {
                ForEach(ChartSelection.Order.allCases, id: \.self) { order in
                    Text(order.rawValue).tag(order)
                }
            }
            Menu("Genres") {
                Picker("Genre", selection: $selection.genre) {
                    Text("All Genres").tag(String?.none)
                    ForEach(Array(Set(catalog.map(\.genre))).sorted(), id: \.self) { name in
                        Text(name).tag(Optional(name))
                    }
                }
            }
        } label: {
            Text("Charts")
        }
        .accessibilityIdentifier("charts.menu")
        .accessibilityValue(selection.title)
    }

    private func chartRows(_ books: [Book]) -> some View {
        ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
            CatalogRow(book: book, rank: index + 1)
            if index + 1 < books.count { Divider() }
        }
    }

    private func covers(_ books: [Book]) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            sectionLink(selection.title, .rankings(audio, selection))
                .accessibilityIdentifier("charts.expand").padding(.horizontal, 30)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 15) {
                    ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
                        NavigationLink(value: Destination.details(book)) {
                            VStack(alignment: .leading, spacing: 10) {
                                Cover(book: book, width: audio ? 182 : 151)
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(String(index + 1)).font(.title3.bold().monospacedDigit())
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(book.title).font(.subheadline.bold()).lineLimit(2)
                                        Text(book.author).font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                }.multilineTextAlignment(.leading)
                            }.frame(width: audio ? 182 : 151, alignment: .leading)
                        }
                        .buttonStyle(.plain).accessibilityLabel("\(index + 1), \(book.credit)")
                        .accessibilityIdentifier("charts.cover." + book.id)
                        .contextMenu { BookMenu(book: book) }
                    }
                }
                .scrollTargetLayout().padding(.vertical, 6)
            }
            .scrollTargetBehavior(.viewAligned).scrollIndicators(.hidden)
            .contentMargins(.horizontal, 30, for: .scrollContent)
        }
        .padding(.vertical, 23).background(shelfGradient)
    }

    private var classics: some View {
        let first = catalog.filter { audio ? $0.genre != "Poetry" : $0.genre != "Non-Fiction" }
        let second = catalog.filter { audio ? $0.genre == "Poetry" : $0.genre == "Non-Fiction" }
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("OPEN BOOKS").font(.caption2.bold()).tracking(1.7)
                Text("The Classics List").bookHeading().accessibilityIdentifier("charts.classics")
                Text(audio ? "Short stories and poems, read aloud by volunteers."
                           : "Stories, essays and memoirs chosen from our free editions.")
                    .font(.subheadline).opacity(0.77)
            }.padding(.horizontal, 30).padding(.top, 30)
            StoreRibbon(title: audio ? "Stories" : "Fiction", note: audio ? "A voice for every story." : "Novels and short stories.",
                        books: first, background: 0x262626, compact: true)
            StoreRibbon(title: audio ? "Poetry" : "Nonfiction", note: audio ? "A short listening break." : "In the authors’ own words.",
                        books: second, background: 0x262626, compact: true)
        }
        .padding(.bottom, 25)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(.white).background(Color(rgb: 0x262626))
        .onGeometryChange(for: Bool.self) { proxy in
            let section = proxy.frame(in: .scrollView(axis: .vertical))
            return section.minY <= 0 && section.maxY > 0
        } action: { visible in
            overClassics = visible
        }
    }

    private var explanation: some View {
        Text("Top Free follows our editors’ selection. Ratings and recent activity come from this library.")
            .font(.footnote).foregroundStyle(.secondary).padding(.vertical, 20)
    }

    private var empty: some View {
        ContentUnavailableView {
            Label(selection.order == .rated ? "No Ratings" : selection.order == .recent ? "No Recent Titles" : "No Titles",
                  systemImage: selection.order == .rated ? "star" : "books.vertical")
        } description: {
            Text("Choose another genre or return to the complete free chart.")
        } actions: {
            if selection != ChartSelection() {
                Button("Show Top Free") { selection = ChartSelection() }.accessibilityIdentifier("charts.reset")
            }
        }.padding(.top, 70)
    }
}
