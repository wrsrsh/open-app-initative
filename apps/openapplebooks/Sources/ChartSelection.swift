protocol ChartEdition {
    var id: String { get }
    var genre: String { get }
    var imported: String? { get }
}

/// The free chart keeps the order of the curated catalog. Ratings and recency
/// belong to the active library. Never surface a private import in the store.
struct ChartSelection: Hashable {
    enum Order: String, CaseIterable {
        case free = "Top Free", rated = "Highest Rated", recent = "Recently Read"
    }

    var order: Order = .free
    var genre: String?
    var title: String { genre.map { "\(order.rawValue) · \($0)" } ?? order.rawValue }

    func ranked<Edition: ChartEdition>(in books: [Edition], hidden: Set<String>,
                                      ratings: [String: Int], recent: [String]) -> [Edition] {
        let eligible = books.filter { book in
            book.imported == nil && !hidden.contains(book.id) && (genre == nil || book.genre == genre)
        }
        switch order {
        case .free:
            return eligible
        case .rated:
            return eligible.filter { ratings[$0.id, default: 0] > 0 }
                .sorted { ratings[$0.id, default: 0] > ratings[$1.id, default: 0] }
        case .recent:
            let byID = Dictionary(uniqueKeysWithValues: eligible.map { ($0.id, $0) })
            var included = Set<String>()
            return recent.compactMap { included.insert($0).inserted ? byID[$0] : nil }
        }
    }
}
