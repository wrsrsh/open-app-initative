import SwiftUI

enum Feature: String, CaseIterable, Hashable {
    case month = "New This Month"
    case staff = "Staff Picks"
    case club = "The Classics Club"
    case listen = "Books You’ve Always Meant to Read"

    var ink: Color {
        switch self {
        case .month: Color(rgb: 0x93C9F5)
        case .staff: Color(rgb: 0xEF6B60)
        case .club: Color(rgb: 0xE9D9A9)
        case .listen: Color(rgb: 0xFFCA52)
        }
    }
    var detail: String {
        switch self {
        case .month: "Read a new selection each month."
        case .staff: "A closer look at our picks."
        case .club: "Explore the current pick."
        case .listen: "Listen to a classic on your list."
        }
    }
    var introduction: String {
        switch self {
        case .month:
            "Our monthly shelf brings together five very different worlds. Start with a moment of quiet, a stranger at the door or the discovery of a long-kept secret. Each month a different set of books comes to the front of the shelf."
        case .staff:
            "The smallest detail can turn a story on its head. These writers draw our attention to the clues in a household, a meeting on a London street and the look of a portrait in a locked room."
        case .club:
            "This month, read Pride and Prejudice together. Look for the first moment you changed your mind about a character. Compare notes after the letter in chapter 35. Which earlier scene do you want to read again?"
        case .listen:
            "Try the first chapter of a novel on a walk or the whole of a short story before bed. These recordings pair familiar writing with a distinctive new voice. Each selection is available free from LibriVox."
        }
    }
    var books: [Book] {
        let all = Book.catalog.filter { $0.kind == .ebook }
        switch self {
        case .month:
            guard !all.isEmpty else { return [] }
            let index = (Calendar.current.component(.month, from: .now) * 4) % all.count
            return Array((Array(all.dropFirst(index)) + Array(all.prefix(index))).prefix(5))
        case .staff: return ["styles", "dalloway", "dorian", "gatsby", "garden", "holmes"].compactMap { id in all.first { $0.id == id } }
        case .club: return ["pride", "frankenstein", "treasure", "walden", "douglass"].compactMap { id in all.first { $0.id == id } }
        case .listen: return Book.catalog.filter { $0.kind == .audio }
        }
    }
}

struct FeatureArt: View {
    let feature: Feature
    var body: some View {
        ZStack {
            feature.ink
            switch feature {
            case .month:
                Rectangle().fill(Color(rgb: 0xFFCEDE))
                    .frame(height: 110).rotationEffect(.degrees(-25)).scaleEffect(1.6)
                Text(String(Calendar.current.component(.month, from: .now)))
                    .font(.system(size: 135, weight: .black, design: .serif))
                    .foregroundStyle(Color(rgb: 0x234F86))
            case .staff:
                HStack(spacing: -22) {
                    ForEach(Array(feature.books.prefix(3).enumerated()), id: \.element.id) { i, book in
                        Cover(book: book, width: 84)
                            .rotationEffect(.degrees(Double(i - 1) * 12))
                            .offset(y: i == 1 ? -8 : 4)
                    }
                }
            case .club:
                HStack(spacing: 30) {
                    ZStack {
                        Circle().stroke(lineWidth: 2).frame(width: 76)
                        Image(systemName: "books.vertical.fill").font(.system(size: 31))
                    }
                    if let book = feature.books.first { Cover(book: book, width: 86) }
                }.foregroundStyle(.black)
            case .listen:
                Canvas { context, size in
                    let base = CGPoint(x: size.width * 0.5, y: size.height)
                    for index in 0..<19 {
                        let radians = Double(index) * .pi / 18
                        var segment = Path()
                        segment.move(to: base)
                        segment.addLine(to: CGPoint(x: base.x + cos(radians) * size.width, y: base.y - sin(radians) * size.width))
                        context.stroke(segment, with: .color(.orange.opacity(0.43)), lineWidth: 1.7)
                    }
                }
                Image(systemName: "headphones").font(.system(size: 64, weight: .light)).foregroundStyle(.black)
            }
        }.clipped().accessibilityHidden(true)
    }
}

struct FeatureCard: View {
    let feature: Feature
    var body: some View {
        NavigationLink(value: Destination.feature(feature)) {
            VStack(alignment: .leading, spacing: 0) {
                FeatureArt(feature: feature).frame(height: 235)
                VStack(alignment: .leading, spacing: 4) {
                    Text(feature.rawValue).font(.subheadline.bold()).lineLimit(2)
                    Text(feature.detail).font(.subheadline).opacity(0.72).lineLimit(2)
                }.padding(.horizontal, 17).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
            .frame(width: 242, height: 315)
            .background(feature.ink).clipShape(.rect(cornerRadius: 16))
            .foregroundStyle(.black).multilineTextAlignment(.leading)
            .shadow(color: .black.opacity(0.11), radius: 7, y: 2)
        }
        .buttonStyle(.plain).accessibilityIdentifier("feature.\(feature.rawValue)")
    }
}

struct FeaturePage: View {
    let feature: Feature
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                FeatureArt(feature: feature).frame(height: 261)
                VStack(alignment: .leading, spacing: 18) {
                    Text(feature.rawValue).font(.system(.largeTitle, design: .serif, weight: .bold)).accessibilityAddTraits(.isHeader)
                    Text(feature.introduction).lineSpacing(3)
                    if let first = feature.books.first, feature == .staff || feature == .club {
                        Text(feature == .staff ? "The Editors’ Choice" : "This Month’s Pick").bookHeading().padding(.top, 10)
                        CatalogRow(book: first)
                        Text(feature == .staff
                             ? "Christie’s first mystery introduces a detective whose love of order makes him as attentive to an untidy mantelpiece as to a suspicious alibi. Take a minute to draw your own plan of the house before Poirot starts asking questions."
                             : "A question for the group\n\nDoes Elizabeth value wit because it helps her see clearly, or because a clever answer can keep an uncomfortable question at bay?")
                            .font(.system(.body, design: .serif)).lineSpacing(4).padding(20)
                            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
                    }
                    Text(feature == .club ? "Read All the Picks" : "Explore the Collection").bookHeading().padding(.top, 10)
                    LazyVGrid(columns: [.init(.flexible(), alignment: .top), .init(.flexible(), alignment: .top)], spacing: 24) {
                        ForEach(feature.books) { book in
                            NavigationLink(value: Destination.details(book)) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Cover(book: book, width: 137)
                                    Text(book.title).font(.subheadline.bold()).lineLimit(2).padding(.top, 6)
                                    Text(book.author).font(.caption).foregroundStyle(.secondary)
                                }.multilineTextAlignment(.leading)
                            }.buttonStyle(.plain).contextMenu { BookMenu(book: book) }
                        }
                    }
                }.padding(27)
            }
        }.ignoresSafeArea(.container, edges: .top)
        .navigationBarTitleDisplayMode(.inline).toolbarBackground(.hidden, for: .navigationBar)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { ShareLink(item: feature.rawValue + "\n\n" + feature.introduction) } }
    }
}

struct ChartsPage: View {
    @Environment(Bookshelf.self) private var shelf
    let audio: Bool
    @State private var order = "Top Free"
    private var books: [Book] {
        let catalog = audio ? shelf.audio : shelf.ebooks
        switch order {
        case "Highest Rated": return catalog.sorted { shelf.state($0).rating > shelf.state($1).rating }
        case "Recently Read": return shelf.recent.filter { $0.kind == (audio ? .audio : .ebook) }
        default: return catalog
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(order).bookHeading().padding(.vertical, 20)
                    if books.isEmpty { ContentUnavailableView("No Recent Titles", systemImage: "clock") }
                    ForEach(Array(books.enumerated()), id: \.element.id) { index, book in
                        CatalogRow(book: book, rank: index + 1)
                        Divider()
                    }
                    Text("The top free list is a curated selection. Other rankings use your local reading activity.")
                        .font(.caption).foregroundStyle(.secondary).padding(.vertical, 22)
                }.padding(.horizontal, 27)
                VStack(alignment: .leading, spacing: 14) {
                    Text("The Classics List").bookHeading()
                    Text("A selection of enduring stories from the open collection.").font(.subheadline).foregroundStyle(.white.opacity(0.75))
                    ScrollView(.horizontal) {
                        HStack(spacing: 14) {
                            ForEach(books.reversed()) { book in
                                NavigationLink(value: Destination.details(book)) {
                                    Cover(book: book, width: 145)
                                }.buttonStyle(.plain).accessibilityLabel(book.credit)
                            }
                        }.padding(.vertical, 17)
                    }.scrollIndicators(.hidden)
                }.foregroundStyle(.white).padding(28).background(Color(rgb: 0x242424))
            }
        }
        .navigationTitle("Top Charts")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Charts") {
                    Picker("Charts", selection: $order) {
                        ForEach(["Top Free", "Highest Rated", "Recently Read"], id: \.self) { Text($0) }
                    }
                }
            }
        }
    }
}
