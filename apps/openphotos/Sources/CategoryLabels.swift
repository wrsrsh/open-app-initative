/// Editorial keywords remain separate from user corrections and optional on-device suggestions.
enum PhotoCategory: String, Hashable, Codable, CaseIterable, Sendable {
    case person, cat, dog, pet, landscape, screenshot, receipt
    var title: String {
        switch self {
        case .person: "Person"
        case .pet: "Other pet"
        case .screenshot: "Screenshot"
        default: rawValue.capitalized
        }
    }
    var tokens: Set<String> {
        switch self {
        case .person: ["person", "people", "portrait"]
        case .cat: ["cat", "kitten"]
        case .dog: ["dog", "puppy"]
        case .landscape: ["landscape", "scenery"]
        case .receipt: ["receipt", "receipts"]
        case .screenshot: ["screenshot", "screenshots"]
        default: [rawValue]
        }
    }
    static func detected(from tags: Set<String>) -> Set<Self> {
        Set(allCases.filter { !$0.tokens.isDisjoint(with: tags) })
    }

    static func classify(_ label: String) -> Self? {
        switch label.lowercased() {
        case "mountain", "mountains", "landscape", "lake", "coast", "beach", "scenery": .landscape
        case "screen shot", "screen_shot", "screenshot": .screenshot
        case "receipt": .receipt
        case "portrait", "person", "people": .person
        case "cat", "kitten": .cat
        case "dog", "puppy": .dog
        default: nil
        }
    }
}

struct CategoryLabels: Codable, Sendable, Hashable {
    var suggestions: Set<PhotoCategory> = []
    var included: Set<PhotoCategory> = []
    var removed: Set<PhotoCategory> = []

    mutating func choose(_ category: PhotoCategory, enabled: Bool) {
        if enabled { included.insert(category); removed.remove(category) }
        else { included.remove(category); removed.insert(category) }
    }

    func categories(for original: Set<String>) -> Set<PhotoCategory> {
        PhotoCategory.detected(from: original).union(suggestions).union(included).subtracting(removed)
    }

    func tags(for original: Set<String>) -> Set<String> {
        var value = original.union(categories(for: original).map(\.rawValue))
        for blocked in removed { value.subtract(blocked.tokens) }
        return value
    }
}
