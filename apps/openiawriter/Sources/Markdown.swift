import Foundation

struct MarkdownBlock: Identifiable, Equatable {
    enum Kind: Equatable {
        case title(Int), paragraph, quote, task(Bool), bullet, ordered(String), separator, code
    }
    var range: NSRange
    var kind: Kind
    var value: String
    var id: Int { range.location }
}

struct WriterRun: Equatable {
    var text: String
    var bold = false
    var italic = false
    var code = false
    var struck = false
    var destination: URL?

    private static let pattern = try? NSRegularExpression(pattern:
        #"\\([\\*_~\x60\[\]])|\x60([^\x60]*)\x60|!?\[([^\]\n]+)\]\(((?:[^\s()]+|\([^\s()]*\))+)(?:\s+"[^"]*")?\)|\*\*(.+?)\*\*|(?<!\w)__(.+?)__(?!\w)|~~(.+?)~~|\*([^*\n]+)\*|(?<!\w)_([^_\n]+)_(?!\w)"#
    )

    static func link(_ input: String) -> URL? {
        guard let url = URL(string: input), let scheme = url.scheme?.lowercased(),
              url.user == nil, url.password == nil else { return nil }
        switch scheme {
        case "https", "http": return url.host?.isEmpty == false ? url : nil
        case "mailto": return url.path.contains("@") ? url : nil
        default: return nil
        }
    }

    static func inline(_ source: String) -> [WriterRun] {
        parse(Markdown.displayingLinks(source), depth: 0)
    }

    private static func parse(_ source: String, depth: Int) -> [WriterRun] {
        guard !source.isEmpty else { return [] }
        let string = source as NSString
        guard depth < 6, let regex = pattern else { return [.init(text: source)] }
        let results = regex.matches(in: source, range: NSRange(location: 0, length: string.length))
        var runs: [WriterRun] = []
        var cursor = 0
        for match in results {
            let lead = match.range.location
            if lead > cursor {
                runs.append(.init(text: string.substring(with: NSRange(location: cursor, length: lead - cursor))))
            }
            cursor = NSMaxRange(match.range)
            guard let group = (1..<match.numberOfRanges).first(where: { match.range(at: $0).location != NSNotFound }) else {
                runs.append(.init(text: string.substring(with: match.range)))
                continue
            }
            let value = string.substring(with: match.range(at: group))
            if group == 1 || group == 2 {
                runs.append(.init(text: value, code: group == 2))
                continue
            }
            let destination = group == 3 ? link(string.substring(with: match.range(at: 4))) : nil
            for var run in parse(value, depth: depth + 1) {
                switch group {
                case 3: run.destination = destination
                case 5, 6: run.bold = true
                case 7: run.struck = true
                case 8, 9: run.italic = true
                default: break
                }
                runs.append(run)
            }
        }
        if cursor < string.length { runs.append(.init(text: string.substring(from: cursor))) }
        return runs
    }
}

extension MarkdownBlock {
    var printRuns: [WriterRun] {
        if kind == .code { return [WriterRun(text: value, code: true)] }
        return WriterRun.inline(value)
    }

    var visibleText: String { printRuns.map(\.text).joined() }
}

struct WriterPrintOptions: Codable, Equatable {
    enum Paper: String, Codable, CaseIterable {
        case a4 = "A4", letter = "US Letter", a5 = "A5"
        var width: Double {
            switch self { case .a4: 595; case .letter: 612; case .a5: 420 }
        }
        var height: Double {
            switch self { case .a4: 842; case .letter: 792; case .a5: 595 }
        }
    }
    var paper = Paper.letter
    var titlePage = false
    var header = false
    var pageNumbers = true
    var centerHeadings = false
    var numberHeadings = false
}

struct HeadingNumbers {
    private var levels = [Int](repeating: 0, count: 6)

    mutating func next(level: Int) -> String {
        let index = min(max(level, 1), levels.count) - 1
        levels[index] += 1
        for i in (index + 1)..<levels.count { levels[i] = 0 }
        return levels[...index].filter { $0 > 0 }.map(String.init).joined(separator: ".")
    }
}

/// One reversible change to the UTF-16 text shown by UITextView.
struct WriterTextEdit: Equatable {
    let range: NSRange
    let original: String
    let replacement: String
    let before: NSRange
    let after: NSRange

    var inverse: WriterTextEdit {
        WriterTextEdit(range: NSRange(location: range.location, length: replacement.utf16.count),
                       original: replacement, replacement: original, before: after, after: before)
    }

    func applying(to text: String) -> String? {
        guard let span = Range(range, in: text), text[span] == original else { return nil }
        let result = (text as NSString).replacingCharacters(in: range, with: replacement)
        guard Range(after, in: result) != nil else { return nil }
        return result
    }

    static func wrap(_ source: String, selection: NSRange, start: String, end: String) -> Self? {
        guard let selected = Range(selection, in: source), !start.isEmpty && !end.isEmpty else { return nil }
        let suffix = source[selected.upperBound...]
        let prefix = source[..<selected.lowerBound]
        let text = String(source[selected])
        let front = start.utf16.count
        let back = end.utf16.count
        if prefix.hasSuffix(start) && suffix.hasPrefix(end) {
            let range = NSRange(location: selection.location - front, length: selection.length + front + back)
            return Self(range: range, original: start + text + end, replacement: text, before: selection,
                        after: NSRange(location: range.location, length: selection.length))
        }
        if text.hasPrefix(start), text.hasSuffix(end), text.utf16.count >= front + back {
            let content = String(text.dropFirst(start.count).dropLast(end.count))
            return Self(range: selection, original: text, replacement: content, before: selection,
                        after: NSRange(location: selection.location, length: content.utf16.count))
        }
        return Self(range: selection, original: text, replacement: start + text + end, before: selection,
                    after: NSRange(location: selection.location + front, length: selection.length))
    }

    static func prefix(_ source: String, selection: NSRange, marker: String) -> Self? {
        guard Range(selection, in: source) != nil, !marker.isEmpty else { return nil }
        let text = source as NSString
        let target = text.lineRange(for: selection)
        let original = text.substring(with: target)
        let lineText = original as NSString
        var positions: [(offset: Int, marked: Bool)] = []
        var cursor = 0
        repeat {
            let slice = lineText.lineRange(for: NSRange(location: cursor, length: 0))
            let line = lineText.substring(with: slice)
            let indentation = line.prefix { $0 == " " || $0 == "\t" }
            let tail = line.dropFirst(indentation.count)
            if selection.length == 0 || tail.contains(where: { !$0.isWhitespace }) {
                positions.append((cursor + indentation.utf16.count, tail.hasPrefix(marker)))
            }
            cursor = NSMaxRange(slice)
        } while cursor < lineText.length
        guard !positions.isEmpty else { return nil }
        let removing = positions.allSatisfy(\.marked)
        let size = marker.utf16.count
        let output = NSMutableString(string: original)
        var lower = selection.location - target.location
        var upper = lower + selection.length
        for (offset, marked) in positions.reversed() where removing || !marked {
            if removing {
                output.deleteCharacters(in: NSRange(location: offset, length: size))
                if lower > offset { lower = max(offset, lower - size) }
                if upper > offset { upper = max(offset, upper - size) }
            } else {
                output.insert(marker, at: offset)
                if lower >= offset { lower += size }
                if upper >= offset { upper += size }
            }
        }
        let revised = NSRange(location: target.location + lower, length: upper - lower)
        return Self(range: target, original: original, replacement: output as String, before: selection, after: revised)
    }

    static func link(_ source: String, selection: NSRange, label: String, address: String) -> Self? {
        guard let span = Range(selection, in: source),
              let url = WriterRun.link(address.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        let original = String(source[span])
        let title = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = title.isEmpty ? original : title
        guard !name.contains(where: { $0.isNewline || $0 == "[" || $0 == "]" }) else { return nil }
        let destination = url.absoluteString.replacingOccurrences(of: "(", with: "%28")
            .replacingOccurrences(of: ")", with: "%29")
        let replacement = "[\(name)](\(destination))"
        let caret = name.isEmpty ? 1 : replacement.utf16.count
        return Self(range: selection, original: original, replacement: replacement, before: selection,
                    after: NSRange(location: selection.location + caret, length: 0))
    }
}

struct WriterPassage {
    let paragraph: NSRange
    let cursor: Int

    init(_ source: String, selection: NSRange) {
        let text = source as NSString
        let position = min(max(0, selection.location), text.length)
        let safe = position == text.length ? position : text.rangeOfComposedCharacterSequence(at: position).location
        let range = text.paragraphRange(for: NSRange(location: safe, length: 0))
        var end = NSMaxRange(range)
        while end > range.location && [10,13,8232,8233].contains(text.character(at: end - 1)) { end -= 1 }
        paragraph = NSRange(location: range.location, length: end - range.location)
        if safe >= end && end > range.location {
            cursor = text.rangeOfComposedCharacterSequence(at: end - 1).location
        } else { cursor = safe }
    }
}

struct WriterStats: Equatable {
    let words: Int
    let characters: Int
    let sentences: Int
    let paragraphs: Int
    let tasks: Int
    let checked: Int
    var reading: Int { Int(ceil(Double(words) / 220)) }
    var speaking: Int { Int(ceil(Double(words) / 140)) }

    init(_ source: String, rendered: Bool = false) {
        let blocks = Markdown.blocks(source)
        let text = rendered ? blocks.map(\.visibleText).joined(separator: "\n") : source
        words = Markdown.ranges(#"[\p{L}\p{N}]+(?:['’\-][\p{L}\p{N}]+)*"#, in: text).count
        characters = text.count
        sentences = Markdown.ranges(#"[.!?]+(?=\s|$)"#, in: text).count
        paragraphs = blocks.filter { $0.kind == .paragraph }.count
        checked = blocks.filter { $0.kind == .task(true) }.count
        tasks = blocks.filter { $0.kind == .task(true) || $0.kind == .task(false) }.count
    }
}

enum Markdown {
    static func ranges(_ pattern: String, in source: String, group: Int = 0) -> [NSRange] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let matches = regex.matches(in: source, range: NSRange(location: 0, length: source.utf16.count))
        return matches.compactMap { match in
            guard group < match.numberOfRanges else { return nil }
            let range = match.range(at: group)
            return range.location == NSNotFound ? nil : range
        }
    }

    static func tags(_ source: String) -> [String] {
        let ranges = ranges(#"(?<![\p{L}\p{N}])#([\p{L}\p{N}_\-]+)"#, in: source, group: 1)
        return Array(Set(ranges.map { (source as NSString).substring(with: $0) })).sorted()
    }

    struct Wikilink {
        let range: NSRange
        let destination: String
        let label: String
    }

    static func wikilinks(_ source: String) -> [Wikilink] {
        let string = source as NSString
        let pattern = #"(?<!\\)\[\[([^\[\]\r\n]+)\]\]"#
        // Literal code spans and fenced samples may contain examples of link syntax.
        let literals = ranges("(?s)`{3}.*?(?:`{3}|$)|`[^`\\n]*`", in: source)
        return ranges(pattern, in: source).compactMap { span in
            guard !literals.contains(where: { NSLocationInRange(span.location, $0) }) else { return nil }
            let body = string.substring(with: NSRange(location: span.location + 2, length: span.length - 4))
            let parts = body.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard let name = parts.first, !name.isEmpty else { return nil }
            let label = parts.count == 2 && !parts[1].isEmpty ? parts[1] : name
            return Wikilink(range: span, destination: name, label: label)
        }
    }

    static func links(_ source: String) -> [String] { wikilinks(source).map(\.destination) }

    static func displayingLinks(_ source: String) -> String {
        let result = NSMutableString(string: source)
        for match in wikilinks(source).reversed() {
            result.replaceCharacters(in: match.range, with: match.label)
        }
        return result as String
    }

    static func unfinishedLink(_ source: String, caret: NSRange) -> (query: String, span: NSRange)? {
        let text = source as NSString
        guard caret.length == 0, caret.location > 1, caret.location <= text.length else { return nil }
        let line = text.lineRange(for: caret)
        let before = NSRange(location: line.location, length: caret.location - line.location)
        let start = text.range(of: "[[", options: .backwards, range: before)
        guard start.location != NSNotFound else { return nil }
        let query = text.substring(with: NSRange(location: NSMaxRange(start), length: caret.location - NSMaxRange(start)))
        guard !query.contains("]") && !query.contains("[") && !query.contains("|") else { return nil }
        let autoClosed = caret.location + 2 <= text.length && text.substring(with: NSRange(location: caret.location, length: 2)) == "]]"
        let span = NSRange(location: start.location, length: caret.location - start.location + (autoClosed ? 2 : 0))
        return (query, span)
    }

    static func blocks(_ source: String) -> [MarkdownBlock] {
        var items: [MarkdownBlock] = []
        var offset = 0
        var code = false
        for raw in source.components(separatedBy: "\n") {
            defer { offset += raw.utf16.count + 1 }
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let range = NSRange(location: offset, length: raw.utf16.count)
            if line.hasPrefix("~~~") || line.hasPrefix(String(repeating: "\u{60}", count: 3)) {
                code.toggle()
                continue
            }
            guard !line.isEmpty || code else { continue }
            var kind = MarkdownBlock.Kind.paragraph
            var value = line
            let hashes = line.prefix { $0 == "#" }.count
            if code { kind = .code; value = raw }
            else if (1...6).contains(hashes), line.dropFirst(hashes).first == " " {
                kind = .title(hashes)
                value = String(line.dropFirst(hashes + 1))
            } else if line == "---" || line == "***" { kind = .separator; value = "" }
            else if line.hasPrefix("> ") { kind = .quote; value = String(line.dropFirst(2)) }
            else if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") {
                value = String(line.dropFirst(2))
                if value.hasPrefix("[ ] ") || value.lowercased().hasPrefix("[x] ") {
                    kind = .task(!value.hasPrefix("[ ] "))
                    value = String(value.dropFirst(4))
                } else { kind = .bullet }
            } else if let marker = ranges(#"^\d+\.\s+"#, in: line).first {
                kind = .ordered((line as NSString).substring(with: marker))
                value = (line as NSString).substring(from: NSMaxRange(marker))
            }
            items.append(MarkdownBlock(range: range, kind: kind, value: value))
        }
        return items
    }

    static func warnings(_ source: String, patterns: String) -> [NSRange] {
        var options = WriterOptions()
        options.patterns = patterns
        return WritingScan.inspect(source, options: options, language: "en").map(\.range)
    }

    static func continuation(_ line: String) -> String? {
        if let prefix = ranges(#"^\s*([-*+]\s+(?:\[[ xX]\]\s+)?|>\s+|\d+\.\s+)"#, in: line).first {
            let marker = (line as NSString).substring(with: prefix)
            if prefix.length == line.utf16.count { return "" }
            if let number = ranges(#"\d+"#, in: marker).first, let n = Int((marker as NSString).substring(with: number)), n < Int.max {
                return (marker as NSString).replacingCharacters(in: number, with: String(n + 1))
            }
            return marker.replacingOccurrences(of: "[x]", with: "[ ]", options: .caseInsensitive)
        }
        return nil
    }

    static func html(_ file: Manuscript) -> String {
        func escape(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
                .replacingOccurrences(of: "\"", with: "&quot;")
        }
        func inline(_ text: String) -> String {
            WriterRun.inline(text).map { run in
                var value = escape(run.text)
                if run.code { value = "<code>\(value)</code>" }
                if run.bold { value = "<strong>\(value)</strong>" }
                if run.italic { value = "<em>\(value)</em>" }
                if run.struck { value = "<del>\(value)</del>" }
                if let destination = run.destination {
                    value = "<a href=\"\(escape(destination.absoluteString))\">\(value)</a>"
                }
                return value
            }.joined()
        }
        var body = "<!doctype html><html><head><meta charset=\"utf-8\"><title>\(escape(file.stem))</title></head><body>\n"
        for item in blocks(file.text) {
            let value = inline(item.value)
            switch item.kind {
            case .title(let depth): body += "<h\(depth)>\(value)</h\(depth)>"
            case .paragraph: body += "<p>\(value)</p>"
            case .quote: body += "<blockquote>\(value)</blockquote>"
            case .code: body += "<pre><code>\(escape(item.value))</code></pre>"
            case .separator: body += "<hr>"
            case .task(let checked): body += "<p>\(checked ? "☑" : "☐") \(value)</p>"
            case .bullet: body += "<p>• \(value)</p>"
            case .ordered(let marker): body += "<p>\(marker)\(value)</p>"
            }
            body += "\n"
        }
        return body + "</body></html>"
    }
}

/// Analysis uses UTF-16 offsets so decorations can be applied to UITextView
/// without changing the document, its hyperlinks or its source annotations.
struct WritingScan {
    struct Mark: Equatable {
        let kind: WriterWarning
        let range: NSRange
    }

    static let listLanguages = ["en", "de", "fr", "es"]
    private static let phrases: [String: [WriterWarning: [String]]] = [
        "en": [
            .filler: ["actually", "very", "just", "really", "basically", "literally", "in order to", "in my opinion"],
            .cliche: ["at the end of the day", "as a matter of fact", "think outside the box", "last but not least",
                      "better late than never", "a blessing in disguise", "only time will tell", "needless to say"],
            .redundancy: ["completely finished", "past history", "completely eliminate", "advance planning",
                          "end result", "free gift", "future plans", "repeat again", "unexpected surprise", "added bonus"]
        ],
        "de": [
            .filler: ["eigentlich", "wirklich", "sozusagen", "gewissermaßen", "im Grunde genommen"],
            .cliche: ["am Ende des Tages", "im Großen und Ganzen", "mit Abstand", "in letzter Minute"],
            .redundancy: ["weißer Schimmel", "runder Kreis", "einziges Unikat", "kostenloses Geschenk"]
        ],
        "fr": [
            .filler: ["vraiment", "en fait", "tout simplement", "pour ainsi dire", "en quelque sorte"],
            .cliche: ["au bout du compte", "en fin de compte", "plus facile à dire qu’à faire"],
            .redundancy: ["monter en haut", "descendre en bas", "prévoir à l’avance", "voire même"]
        ],
        "es": [
            .filler: ["realmente", "básicamente", "en realidad", "por así decirlo", "en mi opinión"],
            .cliche: ["a fin de cuentas", "al fin y al cabo", "más vale tarde que nunca"],
            .redundancy: ["subir arriba", "bajar abajo", "volver a repetir", "salir afuera", "entrar adentro"]
        ]
    ]

    /// Mask literal examples and link destinations with the same number of
    /// code units. A newline barrier prevents checks crossing a code sample.
    static func prose(_ source: String) -> String {
        let spans = Markdown.ranges(#"(?s)\x60{3}.*?(?:\x60{3}|$)|~{3}.*?(?:~{3}|$)|\x60[^\x60\r\n]*\x60|\]\([^\r\n)]*\)|\[\[[^\]\r\n]+\]\]|https?://[^\s<>()]+"#, in: source)
        guard !spans.isEmpty else { return source }
        let copy = NSMutableString(string: source)
        for span in spans.reversed() {
            copy.replaceCharacters(in: span, with: String(repeating: "\n", count: span.length))
        }
        return copy as String
    }

    static func supports(_ category: WriterWarning, language: String) -> Bool {
        switch category {
        case .duplicate, .custom: true
        case .passive: language == "en"
        default: listLanguages.contains(language)
        }
    }

    static func inspect(_ source: String, options: WriterOptions, language: String) -> [Mark] {
        let text = prose(source)
        var marks = [Mark]()
        let rules = options.checks
        for category in [WriterWarning.filler, .cliche, .redundancy] where rules.contains(category) {
            guard let words = phrases[language]?[category] else { continue }
            let alternatives = words.map(phrase).joined(separator: "|")
            for span in match(alternatives, in: text) { marks.append(Mark(kind: category, range: span)) }
        }
        if rules.contains(.passive), language == "en" {
            let form = #"(?:am|is|are|was|were|been|being|be)[ \t]+(?:[\p{L}]+ly[ \t]+)?(?:[\p{L}]{2,}ed|seen|built|taught|read|sent|made|shown|taken|given|found|brought|written|told|bought|held|left|done|lost|kept|broken|stolen|drawn|met|known|won)"#
            for span in match(form, in: text) { marks.append(Mark(kind: .passive, range: span)) }
        }
        if rules.contains(.duplicate) {
            let ns = text as NSString
            let tokens = Markdown.ranges(#"[\p{L}\p{M}]+(?:['’\-][\p{L}\p{M}]+)*"#, in: text)
            let spacing = CharacterSet(charactersIn: " \t*_~")
            for (left, right) in zip(tokens, tokens.dropFirst()) {
                let gap = NSRange(location: NSMaxRange(left), length: right.location - NSMaxRange(left))
                guard gap.length > 0, ns.substring(with: gap).trimmingCharacters(in: spacing).isEmpty else { continue }
                if ns.substring(with: left).caseInsensitiveCompare(ns.substring(with: right)) == .orderedSame {
                    marks.append(Mark(kind: .duplicate, range: right))
                }
            }
        }

        if rules.contains(.custom) && !options.patterns.isEmpty {
            var exceptions = [NSRange]()
            let entries = options.patterns.split(whereSeparator: { $0 == "," || $0.isNewline })
            for entry in Set(entries.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }) {
                let skipping = entry.hasPrefix("-")
                let raw = skipping ? String(entry.dropFirst()).trimmingCharacters(in: .whitespaces) : entry
                guard !raw.isEmpty else { continue }
                // Treat custom input as literal text. A paired ~~ delimits
                // which part of a contextual phrase should be marked.
                let pieces = raw.components(separatedBy: "~~")
                let contextual = pieces.count == 3 && !pieces[1].isEmpty
                let rule = contextual ? phrase(pieces[0]) + "(" + phrase(pieces[1]) + ")" + phrase(pieces[2]) : phrase(raw)
                for span in match(rule, in: text, group: contextual ? 1 : 0) {
                    if skipping { exceptions.append(span) }
                    else { marks.append(Mark(kind: .custom, range: span)) }
                }
            }
            if !exceptions.isEmpty {
                marks.removeAll { m in exceptions.contains { NSIntersectionRange($0, m.range).length > 0 } }
            }
        }
        return marks.sorted { a, b in
            if a.range.location == b.range.location { return a.kind.rawValue < b.kind.rawValue }
            return a.range.location < b.range.location
        }
    }

    private static func phrase(_ text: String) -> String {
        var expression = ""
        var space = false
        for chunk in text {
            if chunk.isWhitespace {
                if !space { expression += #"[*_~]{0,2}[ \t]+[*_~]{0,2}"# }
                space = true
            } else {
                expression += NSRegularExpression.escapedPattern(for: String(chunk))
                space = false
            }
        }
        return expression
    }

    private static func match(_ pattern: String, in source: String, group: Int = 0) -> [NSRange] {
        Markdown.ranges(#"(?i)(?<![\p{L}\p{M}\p{N}])(?:"# + pattern + #")(?![\p{L}\p{M}\p{N}])"#,
                        in: source, group: group)
    }
}
