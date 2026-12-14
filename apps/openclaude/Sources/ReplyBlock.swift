import Foundation

struct ReplyBlock: Equatable, Identifiable {
    enum Kind: Equatable {
        case heading(Int), paragraph, bullet(String), quote, code(String), table(Table), divider
    }
    struct Table: Equatable {
        enum Column: Equatable { case leading, center, trailing }
        let columns: [Column]
        let rows: [[String]]

        /// Leading and trailing pipes are optional. An inline code span can
        /// contain a pipe, as can a cell that escapes it with a backslash.
        static func cells(_ input: String) -> [String] {
            var line = input.trimmed[...]
            if line.first == "|" { line = line.dropFirst() }
            var values: [String] = []
            var current = ""
            var fence = 0
            var ended = false
            while let char = line.popFirst() {
                ended = false
                if char == "\\", let next = line.first {
                    if next != "|" { current.append(char) }
                    current.append(next)
                    line = line.dropFirst()
                } else if char == "\u{60}" {
                    let count = 1 + line.prefix { $0 == char }.count
                    if fence == count { fence = 0 }
                    else if fence == 0 { fence = count }
                    current += String(repeating: char, count: count)
                    line = line.dropFirst(count - 1)
                } else if char == "|" && fence == 0 {
                    values.append(current.trimmed)
                    current.removeAll(keepingCapacity: true)
                    ended = true
                } else {
                    current.append(char)
                }
            }
            if !ended { values.append(current.trimmed) }
            return values
        }

        static func parse(_ lines: [String], start: Int) -> (value: Table, end: Int)? {
            guard start + 1 < lines.count, lines[start + 1].contains("|") else { return nil }
            let rule = cells(lines[start + 1])
            let head = cells(lines[start])
            guard head.count >= 2, head.count == rule.count else { return nil }
            var columns: [Column] = []
            for marker in rule {
                var bars = marker[...]
                let left = bars.first == ":"
                if left { bars = bars.dropFirst() }
                let right = bars.last == ":"
                if right { bars = bars.dropLast() }
                guard bars.count >= 3 && bars.allSatisfy({ $0 == "-" }) else { return nil }
                columns.append(right ? (left ? .center : .trailing) : .leading)
            }
            var rows = [head]
            var cursor = start + 2
            while cursor < lines.count && lines[cursor].contains("|") {
                let row = cells(lines[cursor])
                guard row.count == head.count else { break }
                rows.append(row)
                cursor += 1
            }
            return (Table(columns: columns, rows: rows), cursor)
        }
    }

    let id: Int
    let kind: Kind
    let text: String

    static func parse(_ text: String) -> [Self] {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var result: [Self] = []
        var index = 0
        while index < lines.count {
            let line = lines[index].trimmed
            let start = index
            index += 1
            guard !line.isEmpty else { continue }
            let units = line.prefix { $0 == line.first }
            let kind: Kind
            let content: String
            if units.count >= 3 && (line.first == "~" || line.first == "\u{60}") {
                let fence = String(units)
                let language = String(line.dropFirst(units.count)).trimmed
                var body: [String] = []
                while index < lines.count {
                    if lines[index].trimmed == fence { index += 1; break }
                    body.append(lines[index])
                    index += 1
                }
                kind = .code(language)
                content = body.joined(separator: "\n")
            } else if line.contains("|"), let match = Table.parse(lines, start: start) {
                index = match.end
                kind = .table(match.value)
                content = lines[start..<index].joined(separator: "\n")
            } else if line.first == "#", units.count <= 6, line.dropFirst(units.count).first == " " {
                kind = .heading(units.count)
                content = String(line.dropFirst(units.count + 1))
            } else if line == "---" || line == "***" {
                kind = .divider; content = ""
            } else if line.hasPrefix("> ") {
                kind = .quote; content = String(line.dropFirst(2))
            } else if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") {
                kind = .bullet("•"); content = String(line.dropFirst(2))
            } else if let point = line.firstIndex(of: "."), point != line.startIndex,
                      line[..<point].allSatisfy(\.isNumber), line[point...].hasPrefix(". ") {
                kind = .bullet(String(line[...point]))
                content = String(line[point...].dropFirst(2))
            } else { kind = .paragraph; content = line }
            result.append(Self(id: start, kind: kind, text: content))
        }
        return result
    }

    static func webLink(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
              let host = url.host, !host.isEmpty, url.user == nil && url.password == nil else { return false }
        return true
    }
}
