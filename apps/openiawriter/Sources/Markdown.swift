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

struct WriterStats: Equatable {
    let words: Int
    let characters: Int
    let sentences: Int
    let paragraphs: Int
    let tasks: Int
    let checked: Int
    var reading: Int { Int(ceil(Double(words) / 220)) }
    var speaking: Int { Int(ceil(Double(words) / 140)) }

    init(_ text: String) {
        words = Markdown.ranges(#"[\p{L}\p{N}]+(?:['’\-][\p{L}\p{N}]+)*"#, in: text).count
        characters = text.count
        sentences = Markdown.ranges(#"[.!?]+(?=\s|$)"#, in: text).count
        let blocks = Markdown.blocks(text)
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
        var words = ["actually", "very", "just", "really", "basically", "literally",
                     "in order to", "at the end of the day", "completely finished",
                     "past history", "as a matter of fact", "in my opinion"]
        words += patterns.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let alternatives = words.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        return ranges(#"(?i)\b(?:"# + alternatives + #"|(?:is|are|was|were|been|be)\s+\p{L}+ed)\b"#, in: source)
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
            escape(displayingLinks(text))
                .replacingOccurrences(of: #"\*\*([^*]+)\*\*"#, with: "<strong>$1</strong>", options: .regularExpression)
                .replacingOccurrences(of: #"\*([^*]+)\*"#, with: "<em>$1</em>", options: .regularExpression)
                .replacingOccurrences(of: #"\[([^\]]+)\]\((https?://[^() ]+)\)"#, with: #"<a href="$2">$1</a>"#, options: .regularExpression)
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
