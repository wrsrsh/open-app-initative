import Foundation

/// A typed view of a Markdown study artifact. The original source remains editable.
struct StudyDeck: Equatable, Sendable {
    struct Card: Equatable, Sendable {
        let prompt: String
        let answer: String
    }

    let cards: [Card]
    private(set) var order: [Int]
    private(set) var current = 0
    private(set) var known = Set<Int>()
    private(set) var revealed = false

    init?(_ source: String) {
        var result: [Card] = []
        var question = ""
        var answer: [String] = []
        func appendCard() -> Bool {
            let explanation = answer.joined(separator: "\n").trimmed
            guard !question.isEmpty, !explanation.isEmpty else { return false }
            result.append(Card(prompt: question, answer: explanation))
            return true
        }
        var started = false
        for line in source.components(separatedBy: .newlines) {
            if line.hasPrefix("### ") {
                if started && !appendCard() { return nil }
                started = true
                question = String(line.dropFirst(4)).trimmed
                answer.removeAll(keepingCapacity: true)
            } else if started {
                answer.append(line)
            } else if !line.trimmed.isEmpty && !line.hasPrefix("## ") { return nil }
        }
        guard started && appendCard() else { return nil }
        cards = result
        order = Array(cards.indices)
    }

    var card: Card? { order.indices.contains(current) ? cards[order[current]] : nil }
    var remaining: Int { cards.count - known.count }
    var progress: Double { Double(current) / Double(order.count) }

    mutating func reveal() {
        if card != nil { revealed = true }
    }

    mutating func grade(correct: Bool) {
        guard revealed, card != nil else { return }
        if correct { known.insert(order[current]) }
        current += 1
        revealed = false
    }

    mutating func reviewMissed() {
        guard card == nil, remaining > 0 else { return }
        order = cards.indices.filter { !known.contains($0) }
        current = 0
        revealed = false
    }

    mutating func reset() {
        known.removeAll()
        order = Array(cards.indices)
        current = 0
        revealed = false
    }
}

/// Provides a shorter, reversible draft without changing the stored answer.
struct EmailPreview: Equatable, Sendable {
    let subject: String
    let body: String

    init?(_ source: String) {
        let prefix = "**Subject**"
        guard source.hasPrefix(prefix), let end = source.firstIndex(where: \.isNewline) else { return nil }
        subject = String(source[..<end].dropFirst(prefix.count)).trimmed
        body = String(source[end...]).trimmed
        guard !subject.isEmpty, !body.isEmpty else { return nil }
    }

    var concise: String {
        var paragraphs = body.components(separatedBy: "\n\n")
        if let i = paragraphs.firstIndex(of: "Here’s what I have so far.") {
            paragraphs.remove(at: i)
        }
        paragraphs = paragraphs.map {
            switch $0 {
            case "Thanks for taking the time to connect. I wanted to share a quick update.": "A quick update from me."
            case "Could you let me know what would work best on your side?": "What works best for you?"
            case "Does this reflect what we discussed?": "Anything to add?"
            case let opener where opener.hasPrefix("I’m following up about "): "An update on " + opener.dropFirst("I’m following up about ".count)
            default: $0
            }
        }
        return paragraphs.joined(separator: "\n\n")
    }

    func value(short: Bool) -> String {
        "**Subject**  " + subject + "\n\n" + (short ? concise : body)
    }
}
