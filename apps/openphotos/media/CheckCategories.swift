import Foundation

@main struct CheckCategories {
    static func main() throws {
        let original: Set<String> = ["woods", "person", "portrait", "blue"]
        var labels = CategoryLabels()
        precondition(labels.tags(for: original) == original)
        labels.suggestions = [.dog, .landscape, .person]
        precondition(labels.tags(for: original).contains("dog"))
        labels.choose(.person, enabled: false)
        labels.choose(.dog, enabled: false)
        labels.choose(.cat, enabled: true)
        let after = try JSONDecoder().decode(CategoryLabels.self, from: JSONEncoder().encode(labels))
        precondition(after == labels)
        precondition(after.tags(for: original) == ["woods", "blue", "landscape", "cat"])
        labels.suggestions = [.dog, .person, .receipt]
        precondition(labels.tags(for: original) == ["woods", "blue", "receipt", "cat"])
        precondition(PhotoCategory.classify("Mountains") == .landscape)
        precondition(PhotoCategory.classify("unrecognized") == nil)
        for category in PhotoCategory.allCases {
            var rules = CategoryLabels()
            rules.choose(category, enabled: false)
            precondition(rules.tags(for: category.tokens).isEmpty)
            rules.choose(category, enabled: true)
            precondition(rules.tags(for: []).contains(category.rawValue))
        }
        print("Verified category persistence, aliases, correction priority and unknown labels")
    }
}
