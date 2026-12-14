import Foundation

/// Extractive search over text supplied in the current conversation. All
/// offsets refer to the original file, including empty lines and Unicode.
enum DocumentSearch {
    struct Hit: Sendable {
        let reference: ChatReference
        let fileName, quote: String
        let score, order: Int
    }

    private static let fillers: Set<String> = [
        "a","an","about","according","above","again","all","also","am","and","any","are","as","at",
        "be","by","can","could","did","do","does","document","documents","each","file","files","find",
        "for","from","has","have","here","how","i","in","is","it","its","line","lines","locate","me",
        "mention","mentions","my","note","notes","of","on","or","our","passage","please","quote","read",
        "same","say","says","search","show","that","the","their","them","there","these","they","this",
        "those","to","us","was","we","were","what","when","where","which","who","why","will","with",
        "would","you","your"
    ]

    static func lookup(_ query: String, in input: ChatMessage, limit: Int) -> [Hit] {
        guard input.author == .user, limit > 0 else { return [] }
        let normalized = query.replacingOccurrences(of: "“", with: "\"").replacingOccurrences(of: "”", with: "\"")
        let quoted = normalized.components(separatedBy: "\"")
        let phrase = quoted.count >= 3 ? String(quoted[1].trimmed.prefix(512)) : ""
        let terms = Set(normalized.lowercased().split { !$0.isLetter && !$0.isNumber }
            .map(String.init).filter { !fillers.contains($0) }.prefix(32)).sorted()
        guard !phrase.isEmpty || !terms.isEmpty else { return [] }
        var hits: [Hit] = []

        for (index, file) in input.files.enumerated() {
            let ns = file.body as NSString
            var start = 0, line = 0
            while start < ns.length {
                let bounds = ns.lineRange(for: NSRange(location: start, length: 0))
                guard NSMaxRange(bounds) > start else { break }
                start = NSMaxRange(bounds)
                line += 1
                let value = ns.substring(with: bounds) as NSString
                let matches: [NSRange]
                if phrase.isEmpty {
                    matches = terms.compactMap { term in
                        matchWholeWord(term, in: value)
                    }
                } else {
                    let match = value.range(of: phrase, options: [.caseInsensitive, .diacriticInsensitive])
                    matches = match.location == NSNotFound ? [] : [match]
                }
                guard let anchor = matches.min(by: { $0.location < $1.location }) else { continue }
                let relative = clipped(value, around: anchor)
                guard relative.location != NSNotFound, relative.length > 0 else { continue }
                let excerpt = value.substring(with: relative)
                let ref = ChatReference(messageID: input.id, fileID: file.id, line: line,
                                        location: bounds.location + relative.location, length: relative.length)
                let visible = matches.filter { NSIntersectionRange(relative, $0).length > 0 }.count
                let score = visible * 1000 - min(600, relative.length)
                hits.append(Hit(reference: ref, fileName: file.name, quote: excerpt, score: score, order: index))
                // Keep storage bounded even for highly repetitive megabyte files.
                if hits.count > max(20, limit * 3) {
                    hits = Array(hits.sorted(by: stronger).prefix(limit))
                }
            }
        }
        return Array(hits.sorted(by: stronger).prefix(limit))
    }

    private static func stronger(_ left: Hit, _ right: Hit) -> Bool {
        if left.score != right.score { return left.score > right.score }
        if left.order != right.order { return left.order < right.order }
        return left.reference.location < right.reference.location
    }

    private static func matchWholeWord(_ word: String, in line: NSString) -> NSRange? {
        var start = 0
        func joinsWord(_ index: Int) -> Bool {
            guard index >= 0, index < line.length, let scalar = UnicodeScalar(line.character(at: index)) else { return false }
            return CharacterSet.alphanumerics.contains(scalar)
        }
        while start < line.length {
            let found = line.range(of: word, options: [.caseInsensitive, .diacriticInsensitive],
                                   range: NSRange(location: start, length: line.length - start))
            guard found.location != NSNotFound, found.length > 0 else { return nil }
            if !joinsWord(found.location - 1) && !joinsWord(NSMaxRange(found)) { return found }
            start = NSMaxRange(found)
        }
        return nil
    }

    private static func clipped(_ line: NSString, around match: NSRange) -> NSRange {
        let start = max(0, match.location - 180)
        let end = min(line.length, max(NSMaxRange(match), start + 540))
        let context = line.rangeOfComposedCharacterSequences(for: NSRange(location: start, length: end - start))
        let quote = line.substring(with: context).trimmed
        guard !quote.isEmpty else { return NSRange(location: 0, length: 0) }
        return line.range(of: quote, options: [.literal], range: context)
    }
}

extension ChatThread {
    func attachment(for reference: ChatReference) -> ChatAttachment? {
        guard let message = messages.first(where: { $0.id == reference.messageID && $0.author == .user }),
              let file = message.files.first(where: { $0.id == reference.fileID }),
              reference.excerpt(in: file) != nil else { return nil }
        return file
    }
}
