import Foundation

/// Search the original text so ranges can be applied without losing task,
/// heading, tag or Markdown syntax.
struct PageMention {
    let title: String
    init?(_ title: String) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, !clean.contains(where: { $0.isNewline || $0 == "[" || $0 == "]" }) else { return nil }
        self.title = clean
    }

    private static let protectedText = try? NSRegularExpression(
        pattern: #"\x60[^\x60]*\x60|\[[^\]\n]*\]\([^\n)]*\)|(?:https?://|www\.)[^\s<>]+|[^\s<>@]+@[^\s<>@]+\.[^\s<>@]+"#,
        options: .caseInsensitive
    )

    func ranges(in text: String) -> [NSRange] {
        guard text.range(of: title, options: .caseInsensitive) != nil else { return [] }
        let source = text as NSString
        let entire = NSRange(location: 0, length: source.length)
        var protected = RoamToken.parse(text).map(\.range)
        protected += Self.protectedText?.matches(in: text, range: entire).map(\.range) ?? []
        func word(_ character: Character) -> Bool { character.isLetter || character.isNumber || character == "_" }
        var ranges: [NSRange] = []
        var start = text.startIndex
        while start < text.endIndex, let match = text.range(of: title, options: .caseInsensitive, range: start..<text.endIndex) {
            guard match.upperBound > start else { break }
            start = match.upperBound
            if match.lowerBound > text.startIndex, let first = title.first, word(first),
               word(text[text.index(before: match.lowerBound)]) { continue }
            if match.upperBound < text.endIndex, let last = title.last, word(last), word(text[match.upperBound]) { continue }
            let range = NSRange(match, in: text)
            if !protected.contains(where: { NSIntersectionRange($0, range).length > 0 }) {
                ranges.append(range)
            }
        }
        return ranges
    }

    func linked(_ text: String) -> String {
        let matches = ranges(in: text)
        guard !matches.isEmpty else { return text }
        let result = NSMutableString(string: text)
        for range in matches.reversed() { result.replaceCharacters(in: range, with: "[[\(title)]]") }
        return result as String
    }
}

extension NoteGraph {
    func plainMentions(of id: UUID) -> [RoamHit] {
        guard let target = page(id), target.trashed == nil, let mention = PageMention(target.title) else { return [] }
        return search { !mention.ranges(in: $0.text).isEmpty }.filter { $0.page != id }
    }

    /// A result can become stale while the confirmation is onscreen.
    /// Ignore edited or moved source blocks and pages in the trash.
    @discardableResult
    mutating func linkMentions(of id: UUID, in results: [RoamHit], now: Date = Date()) -> Int {
        guard let target = page(id), target.trashed == nil, let mention = PageMention(target.title) else { return 0 }
        let byPage = Dictionary(grouping: results, by: \.page)
        var count = 0
        for p in pages.indices where pages[p].id != id && pages[p].trashed == nil {
            guard let matches = byPage[pages[p].id] else { continue }
            let source = Dictionary(matches.map { ($0.id, $0.block.text) }, uniquingKeysWith: { first, _ in first })
            for b in pages[p].blocks.indices {
                let block = pages[p].blocks[b]
                guard source[block.id] == block.text else { continue }
                let updated = mention.linked(block.text)
                guard updated != block.text else { continue }
                pages[p].blocks[b].text = updated
                pages[p].modified = now
                count += 1
            }
        }
        return count
    }
}
