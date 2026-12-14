import Foundation

struct PhotoIdea: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let asset: String
    let width: Int
    let height: Int
    let title: String
    let caption: String
    let category: String
    let tags: [String]
    let colors: [String]
    let samples: [Int]
    let curator: String
    let credit: String
    let license: String
    let source: String
    let original: String

    var aspect: Double { Double(width)/Double(max(1,height)) }
    /// Navigation may propose zero width before the destination is on screen.
    /// Keep the six-point insets without proposing a negative image size.
    static func detailWidth(_ available: CGFloat) -> CGFloat {
        available.isFinite ? min(670, max(0, available)) : 0
    }

    func detailSize(in available: CGFloat) -> CGSize {
        let content = max(0, Self.detailWidth(available) - 12)
        guard aspect.isFinite && aspect > 0 else { return .zero }
        return CGSize(width: content, height: content / CGFloat(aspect))
    }

    var domain: String { URL(string:source)?.host ?? "" }
    var sourceURL: URL? { URL(string:source).flatMap { $0.scheme == "https" ? $0 : nil } }
    var tokens: String {
        ([title,caption,category,curator]+tags+colors).joined(separator:" ").folding(options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"en"))
    }
    var valid: Bool {
        guard !id.isEmpty, !asset.isEmpty, !asset.contains("/"), !asset.contains(".."), (100...6000).contains(width),
              (100...6000).contains(height), !title.isEmpty, !caption.isEmpty, !category.isEmpty,
              tags.count >= 2, !colors.isEmpty, samples.count == 9,
              samples.allSatisfy({ (0...0xFFFFFF).contains($0) }), !credit.isEmpty,
              !license.isEmpty, !original.isEmpty else { return false }
        return source.isEmpty || sourceURL != nil
    }

    func scoreAgainst(_ color: Int) -> Double {
        let components = samples.map { Self.distance($0,color) }.sorted()
        guard components.count >= 3 else { return .infinity }
        return components[0]*0.52 + components[1]*0.30 + components[2]*0.18
    }

    static func distance(_ a: Int,_ b: Int) -> Double {
        let dr = Double((a >> 16 & 255)-(b >> 16 & 255))
        let dg = Double((a >> 8 & 255)-(b >> 8 & 255))
        let db = Double((a & 255)-(b & 255))
        let red = Double((a >> 16 & 255)+(b >> 16 & 255))/512
        return sqrt((2+red)*dr*dr + 4*dg*dg + (3-red)*db*db)
    }
}

struct IdeaQuery: Hashable, Sendable {
    var text = ""
    var category: String?
    var hue: String?
    var tallOnly = false
    var savedOnly = false
    var nearby: Int?
    var origin: String?
    var filtering: Bool { category != nil || hue != nil || tallOnly || savedOnly || nearby != nil }
    var empty: Bool { text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && !filtering }
    var words: [String] {
        text.folding(options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"en"))
            .split(whereSeparator:{ $0.isWhitespace }).map(String.init)
    }
}

struct IdeaShelf: Sendable {
    let ideas: [PhotoIdea]
    let byID: [String:PhotoIdea]
    let topics: [String]
    let colors: [String]

    init(_ ideas: [PhotoIdea]) throws {
        guard !ideas.isEmpty, Set(ideas.map(\.id)).count == ideas.count, ideas.allSatisfy(\.valid) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.ideas = ideas
        byID = Dictionary(uniqueKeysWithValues:ideas.map { ($0.id,$0) })
        topics = ideas.map(\.category).reduce(into:[]) { result,topic in
            if !result.contains(topic) { result.append(topic) }
        }
        colors = Array(Set(ideas.flatMap(\.colors))).sorted()
    }

    static func load(_ url: URL) throws -> IdeaShelf {
        try Self(JSONDecoder().decode([PhotoIdea].self,from:Data(contentsOf:url)))
    }

    func results(_ query: IdeaQuery, saved: Set<String> = []) -> [PhotoIdea] {
        let words = query.words
        let list = ideas.filter { pin in
            guard pin.id != query.origin, !query.savedOnly || saved.contains(pin.id),
                  !query.tallOnly || pin.aspect < 0.87,
                  query.category.map({ $0 == pin.category }) ?? true,
                  query.hue.map({ pin.colors.contains($0) }) ?? true else { return false }
            let source = pin.tokens
            return words.allSatisfy { source.contains($0) }
        }
        guard let color = query.nearby else { return list }
        return list.map { ($0,$0.scoreAgainst(color)) }.sorted { $0.1 < $1.1 }.map(\.0)
    }

    func related(to idea: PhotoIdea) -> [PhotoIdea] {
        let colors = Set(idea.colors), tags = Set(idea.tags)
        return ideas.filter { $0.id != idea.id }.map { pin in
            let common = colors.intersection(pin.colors).count + 3*tags.intersection(pin.tags).count
            let score = common + (pin.category == idea.category ? 4 : 0)
            return (pin,score)
        }.sorted { $0.1 > $1.1 }.map(\.0)
    }

    func recommended(_ selected:[String], favorites:Set<String> = [], hidden:Set<String> = []) -> [PhotoIdea] {
        let subjects = Set(selected)
        let list = ideas.filter { !hidden.contains($0.id) }
        let relevant = list.filter { subjects.contains($0.category) }
        let remaining = list.filter { !subjects.contains($0.category) }
        if favorites.isEmpty { return relevant + remaining }
        let relatedTopics = Set(favorites.compactMap { byID[$0]?.category })
        let related = remaining.filter { relatedTopics.contains($0.category) }
        return relevant + related + remaining.filter { !relatedTopics.contains($0.category) }
    }
}
