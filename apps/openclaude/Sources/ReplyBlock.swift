import Foundation

struct ReplyBlock: Equatable, Identifiable {
    enum Kind: Equatable {
        case heading(Int), paragraph, bullet(String), quote, code(String), divider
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
