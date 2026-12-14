import Foundation

struct WriterAssembly {
    struct Origin: Equatable {
        var id: UUID
        var offset: Int
    }
    var document: Manuscript
    var origins: [Int: Origin]
    var problems: [String]
    var includedIDs: [UUID]
}

/// Editing a source from Preview is transactional. Until Apply, assembly uses
/// a transient library copy and the saved manuscript remains untouched.
struct WriterSourceEdit {
    // Two successive edits can belong to the same file. A closing editor
    // must not publish a stale text change into the next session.
    let sessionID = UUID()
    let original: Manuscript
    private(set) var working: Manuscript
    private var previous: [Manuscript] = []

    init(_ original: Manuscript) {
        self.original = original
        self.working = original
    }

    var changed: Bool { working.text != original.text || working.sources != original.sources }
    var canUndo: Bool { !previous.isEmpty }

    mutating func update(_ text: String) {
        guard text != working.text else { return }
        record()
        working.updateText(text)
    }

    @discardableResult
    mutating func changeHeading(_ text: String) -> Bool {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !name.contains(where: \.isNewline) else { return false }
        if let first = Markdown.blocks(working.text).first(where: { block in
            if case .title = block.kind { return true }
            return false
        }), case .title(let depth) = first.kind {
            guard name != first.value else { return false }
            record()
            working.replace(first.range, with: String(repeating: "#", count: depth) + " " + name)
        } else {
            record()
            working.replace(NSRange(location: 0, length: 0), with: "# " + name + "\n\n")
        }
        return true
    }

    @discardableResult
    mutating func appendContent(_ path: String) -> Bool {
        let path = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty, !path.contains(where: \.isNewline), !path.contains(":"),
              !path.contains("//"), ["md", "txt", "text", "markdown"].contains((path as NSString).pathExtension.lowercased())
        else { return false }
        let start = working.text.isEmpty || working.text.hasSuffix("\n\n") ? "" : working.text.hasSuffix("\n") ? "\n" : "\n\n"
        record()
        let marker = path.hasPrefix("/") || path.hasPrefix("../") || path.hasPrefix("./") ? "" : "/"
        working.replace(NSRange(location: working.text.utf16.count, length: 0), with: start + marker + path)
        return true
    }

    mutating func undo() {
        if let item = previous.popLast() { working = item }
    }

    func saved(over current: Manuscript) -> Manuscript? {
        // Never replace concurrent text or changes to attribution, even after
        // a library reload. Keep unrelated metadata like a newly added star.
        guard current.id == original.id, current.deleted == nil,
              current.text == original.text, current.sources == original.sources else { return nil }
        guard changed else { return current }
        var value = current
        value.snapshot()
        value.text = working.text
        value.sources = working.sources
        value.modified = Date()
        return value
    }

    private mutating func record() {
        previous.append(working)
        if previous.count > 24 { previous.removeFirst() }
    }
}

extension WriterLibrary {
    func contentPath(_ file: Manuscript) -> String {
        "/" + (folderPath(file.parent) + [file.name]).joined(separator: "/")
    }

    /// Offer slash completion only for a stand-alone line outside a code fence.
    static func pendingContent(in text: String, caret: NSRange) -> (span: NSRange, query: String)? {
        guard caret.length == 0, let selection = Range(caret, in: text) else { return nil }
        let left = text[..<selection.lowerBound]
        let start = left.lastIndex(where: \.isNewline).map { left.index(after: $0) } ?? left.startIndex
        let path = String(left[start...])
        guard path.hasPrefix("/"), !path.hasPrefix("//"), !path.contains(":"),
              text[selection.lowerBound...].first?.isNewline != false else { return nil }
        var fence: String?
        for line in left[..<start].split(whereSeparator: \.isNewline) {
            if let current = fence {
                if line.hasPrefix(current) { fence = nil }
            } else if line.hasPrefix("~~~") || line.hasPrefix(String(repeating: "\u{60}", count: 3)) {
                fence = String(line.prefix(3))
            }
        }
        guard fence == nil else { return nil }
        let length = path.utf16.count
        return (NSRange(location: caret.location - length, length: length), String(path.dropFirst()))
    }

    /// Resolve only library records. A typed path never grants access to an external file.
    func resolveContent(_ path: String, from folderID: UUID?) -> Manuscript? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        guard let name = parts.last, !path.contains("://"), !path.hasSuffix("/") else { return nil }
        var parent: UUID? = path.hasPrefix("/") ? nil : folderID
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
        if parts.count == 1, let local = candidates.first(where: { $0.parent == folderID }) { return local }
        return parts.count == 1 && candidates.count == 1 ? candidates.first : nil
    }

    func assemble(_ main: Manuscript) -> WriterAssembly {
        var document = main
        var lines: [String] = []
        var origins: [Int: WriterAssembly.Origin] = [:]
        var errors: [String] = []
        var included: [UUID] = []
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
                let candidate = resolveContent(path, from: file.parent)
                let currentName = path == main.name || path == contentPath(main)
                let destination = candidate?.id == main.id || (candidate == nil && currentName) ? main : candidate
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
                if !included.contains(destination.id) { included.append(destination.id) }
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
        return .init(document: document, origins: origins, problems: errors, includedIDs: included)
    }
}
