// Compile with Sources/ChartSelection.swift. This target has no SwiftUI dependency.
@main
struct ChartChecks {
    struct Edition: ChartEdition {
        let id: String
        let genre: String
        var imported: String?
    }

    static func main() {
        let books = [
            Edition(id: "first", genre: "Novel"),
            Edition(id: "hidden", genre: "Novel"),
            Edition(id: "private", genre: "Novel", imported: "epub"),
            Edition(id: "second", genre: "Poetry"),
            Edition(id: "third", genre: "Novel"),
            Edition(id: "unrated", genre: "Poetry")
        ]
        let ratings = ["first": 3, "private": 5, "hidden": 5, "second": 4, "third": 4, "unrated": 0]
        let recent = ["third", "private", "first", "hidden", "unknown", "third", "second"]
        func ids(_ order: ChartSelection.Order, _ genre: String? = nil) -> [String] {
            ChartSelection(order: order, genre: genre)
                .ranked(in: books, hidden: ["hidden"], ratings: ratings, recent: recent).map(\.id)
        }
        precondition(ids(.free) == ["first", "second", "third", "unrated"])
        precondition(ids(.rated) == ["second", "third", "first"])
        precondition(ids(.recent) == ["third", "first", "second"])
        precondition(ids(.recent, "Novel") == ["third", "first"])
        precondition(ids(.rated, "Poetry") == ["second"])
        for order in ChartSelection.Order.allCases {
            precondition(ids(order, "Nothing").isEmpty)
            for genre in [nil, "Poetry", "Novel"] {
                let rows = ids(order, genre)
                precondition(Set(rows).isDisjoint(with: ["hidden", "private"]))
                precondition(rows.count == Set(rows).count)
            }
        }
        for order in [ChartSelection.Order.recent, .rated] {
            precondition(ChartSelection(order: order).ranked(in: books, hidden: [], ratings: [:], recent: []).isEmpty)
        }
        print("Chart order, ties, genres, duplicates, privacy and empty collections passed")
    }
}
