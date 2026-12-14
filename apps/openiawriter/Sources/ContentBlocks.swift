import Foundation

struct WriterAssembly {
    struct Origin: Equatable {
        var id: UUID
        var offset: Int
    }
    var document: Manuscript
    var origins: [Int: Origin]
    var problems: [String]
}

extension WriterLibrary {
    /// Resolve only library records. A typed path never grants access to an external file.
    func resolveContent(_ path: String, from folderID: UUID?) -> Manuscript? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard let name = parts.last, !path.contains("://"), !path.hasSuffix("/") else { return nil }
        var parent: UUID? = path.hasPrefix("/") && parts.count > 1 ? nil : folderID
        for part in parts.dropLast() {
            if part == "." { continue }
            if part == ".." {
                guard let current = parent, let ancestor = folder(current) else { return nil }
                parent = ancestor.parent
            } else {
                guard let next = folders.first(where: {
                    $0.parent == parent && $0.name.caseInsensitiveCompare(part) == .orderedSame
                }) else { return nil }
                parent = next.id
            }
        }
        let candidates = files.filter { $0.deleted == nil && $0.name.caseInsensitiveCompare(name) == .orderedSame }
        if let exact = candidates.first(where: { $0.parent == parent }) { return exact }
        return parts.count == 1 && candidates.count == 1 ? candidates.first : nil
    }

    func assemble(_ main: Manuscript) -> WriterAssembly {
        var document = main
        var lines: [String] = []
        var origins: [Int: WriterAssembly.Origin] = [:]
        var errors: [String] = []
        var offset = 0
        var expanded = 0
        var stopped = false

        func emit(_ line: String, from id: UUID? = nil, at source: Int = 0) {
            if let id { origins[offset] = .init(id: id, offset: source) }
            lines.append(line)
            offset += line.utf16.count + 1
        }
        func problem(_ message: String) {
            errors.append(message)
            emit("> " + message)
        }
        func render(_ file: Manuscript, ancestors: Set<UUID>) {
            var source = 0
            var fence: String?
            for line in file.text.components(separatedBy: "\n") {
                defer { source += line.utf16.count + 1 }
                guard !stopped else { return }
                if expanded > 384 || (expanded > 0 && offset > 2_000_000) {
                    problem("Content limit reached")
                    stopped = true
                    return
                }
                if let current = fence {
                    if line.hasPrefix(current) { fence = nil }
                    emit(line, from: file.id, at: source)
                    continue
                }
                if line.hasPrefix("~~~") || line.hasPrefix(String(repeating: "\u{60}", count: 3)) {
                    fence = String(line.prefix(3))
                    emit(line, from: file.id, at: source)
                    continue
                }
                let path = line.trimmingCharacters(in: .whitespaces)
                let ext = (path as NSString).pathExtension.lowercased()
                guard !line.hasPrefix(" "), !line.hasPrefix("\t"), ["md", "txt", "text", "markdown"].contains(ext),
                      !path.hasPrefix("#"), !path.hasPrefix("- "), !path.hasPrefix("> "), !path.contains("://") else {
                    emit(line, from: file.id, at: source)
                    continue
                }
                let selfReference = path == main.name || path == "/" + main.name
                let destination = selfReference ? main : resolveContent(path, from: file.parent)
                guard let destination else {
                    if path.hasPrefix("/") { problem("Missing content · " + String(path.dropFirst())) }
                    else { emit(line, from: file.id, at: source) }
                    continue
                }
                guard !ancestors.contains(destination.id) else {
                    problem("Circular content · " + destination.name)
                    continue
                }
                guard ancestors.count < 24 else {
                    problem("Too many nested documents · " + destination.name)
                    continue
                }
                expanded += 1
                render(destination, ancestors: ancestors.union([destination.id]))
            }
        }
        render(main, ancestors: [main.id])
        if !errors.isEmpty || expanded > 0 {
            document.text = lines.joined(separator: "\n")
            document.sources = []
            for (position, origin) in origins {
                guard let source = origin.id == main.id ? main : file(origin.id), !source.sources.isEmpty else { continue }
                let span = (source.text as NSString).lineRange(for: NSRange(location: origin.offset, length: 0))
                for mark in source.sources {
                    let range = NSIntersectionRange(span, mark.range)
                    guard range.length > 0 else { continue }
                    let adjusted = NSRange(location: position + range.location - origin.offset, length: range.length)
                    document.sources.append(Attribution(range: adjusted, author: mark.author))
                }
            }
            document.sources.sort { $0.range.location < $1.range.location }
        }
        return .init(document: document, origins: origins, problems: errors)
    }
}
