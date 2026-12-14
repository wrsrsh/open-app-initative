import SwiftUI

struct BestsellersPage: View {
    @Environment(Bookshelf.self) private var shelf

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Text("Current Bestsellers")
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
                    .lineLimit(2).minimumScaleFactor(0.82)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.horizontal, 34).padding(.top, 12)
                rail("Charting books", id: "books", editions: shelf.visibleBooks(["frankenstein", "pride", "styles", "dalloway", "garden"]))
                rail("Charting free books", id: "free", editions: shelf.visibleBooks(["dracula", "holmes", "treasure", "gatsby", "dorian"]))
                rail("Charting audiobooks", id: "audio", editions: shelf.audio)
                Text("These selections come from our free catalog. Your ratings and recent reads are available in Top Charts.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 30)
                NavigationLink("Top Charts", value: Destination.charts(false))
                    .padding(30).accessibilityIdentifier("charts.all")
            }
        }
        .navigationTitle("").navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func rail(_ title: String, id: String, editions: [Book]) -> some View {
        if !editions.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                sectionLink(title, .list(title, editions), compact: true)
                    .accessibilityIdentifier("charts." + id)
                    .padding(.horizontal, 34).padding(.top, 30)
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 16) {
                        ForEach(editions) { book in
                            let width: CGFloat = 156
                            VStack(alignment: .leading, spacing: 3) {
                                NavigationLink(value: Destination.details(book)) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Cover(book: book, width: width)
                                            .frame(height: book.kind == .audio ? width : width * 1.56, alignment: .bottom)
                                        Text(book.title).font(.subheadline.weight(.medium)).lineLimit(1)
                                            .padding(.top, 12)
                                        Text(book.author).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    .multilineTextAlignment(.leading)
                                }
                                .buttonStyle(.plain).accessibilityIdentifier("chart.edition." + book.id)
                                .contextMenu { BookMenu(book: book) }
                                Button {
                                    if shelf.owns(book) { shelf.open(book) }
                                    else { shelf.acquire(book) }
                                } label: {
                                    Text(shelf.owns(book) ? book.button.uppercased() : "GET")
                                        .font(.caption2.bold()).padding(.horizontal, 9).padding(.vertical, 3)
                                        .overlay(Capsule().stroke(Color.secondary, lineWidth: 0.6))
                                        .frame(minHeight: 36).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                    .accessibilityLabel((shelf.owns(book) ? book.button : "Get") + " " + book.title)
                                    .accessibilityIdentifier("chart.add." + book.id)
                            }.frame(width: width, alignment: .leading)
                        }
                    }.scrollTargetLayout().padding(.top, 19).padding(.bottom, 16)
                }
                .contentMargins(.horizontal, 34, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned).scrollIndicators(.hidden)
            }
        }
    }
}
