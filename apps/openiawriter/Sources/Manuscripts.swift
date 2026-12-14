import Foundation

enum WriterFocus: String, CaseIterable, Codable {
    case off = "Off", sentence = "Sentence", paragraph = "Paragraph", typewriter = "Typewriter"
}

enum WriterAuthor: String, CaseIterable, Codable {
    case human = "Human", ai = "AI", reference = "Reference"
}

enum WriterTemplate: String, CaseIterable, Codable {
    case modern = "Modern", classic = "Classic", manuscript = "Manuscript"
}

enum WriterTypeface: String, CaseIterable, Codable {
    case mono = "Mono", duo = "Duo", quattro = "Quattro"
}

enum WriterSort: String, CaseIterable, Codable {
    case modified = "Date Modified", name = "Name", created = "Date Created", fileType = "Extension"
}

struct WriterOptions: Codable, Equatable {
    var focus = WriterFocus.off
    var typeface = WriterTypeface.mono
    var fontSize = 17.0
    var syntax = false
    var style = false
    var authors = false
    var extensions = true
    var excerpts = true
    var appearance = "System"
    var template = WriterTemplate.classic
    var sort = WriterSort.modified
    var ascending = false
    var patterns = ""
}

struct Attribution: Codable, Equatable {
    var range: NSRange
    var author: WriterAuthor
}

struct WriterFolder: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var parent: UUID?
    var pinned = false
}

struct WriterRevision: Identifiable, Codable, Equatable {
    var id = UUID()
    var created: Date
    var text: String
    var sources: [Attribution]
}

struct Manuscript: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var text: String
    var parent: UUID?
    var created = Date()
    var modified = Date()
    var starred = false
    var deleted: Date?
    var sources: [Attribution] = []
    var versions: [WriterRevision] = []

    var stem: String { (name as NSString).deletingPathExtension }
    var synopsis: String {
        text.split(whereSeparator: \.isNewline).prefix(3).joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: "# \t"))
    }
    var revision: WriterRevision { WriterRevision(created: modified, text: text, sources: sources) }

    mutating func snapshot() {
        guard versions.first?.text != text || versions.first?.sources != sources else { return }
        versions.insert(revision, at: 0)
        if versions.count > 12 { versions.removeLast() }
    }

    mutating func restore(_ previous: WriterRevision) {
        snapshot()
        text = previous.text
        sources = previous.sources
        modified = Date()
    }

    // Ranges use the same UTF-16 coordinates as UITextView. Newly typed characters
    // default to human even when the edit splits an attributed quotation.
    mutating func replace(_ range: NSRange, with inserted: String, source: WriterAuthor = .human) {
        guard let actual = Range(range, in: text) else { return }
        let length = inserted.utf16.count
        let delta = length - range.length
        var result: [Attribution] = []
        for mark in sources {
            let start = mark.range.location
            let end = NSMaxRange(mark.range)
            let leading = min(end, range.location) - start
            if leading > 0 { result.append(.init(range: NSRange(location: start, length: leading), author: mark.author)) }
            let trailing = max(start, NSMaxRange(range))
            if end > trailing {
                result.append(.init(range: NSRange(location: trailing + delta, length: end - trailing), author: mark.author))
            }
        }
        if source != .human && length > 0 {
            result.append(.init(range: NSRange(location: range.location, length: length), author: source))
        }
        text.replaceSubrange(actual, with: inserted)
        sources = []
        for mark in result.sorted(by: { $0.range.location < $1.range.location }) {
            if let last = sources.last, last.author == mark.author, NSMaxRange(last.range) == mark.range.location {
                sources[sources.count - 1].range.length += mark.range.length
            } else { sources.append(mark) }
        }
        modified = Date()
    }

    mutating func updateText(_ revised: String) {
        guard revised != text else { return }
        if sources.isEmpty { text = revised; modified = Date(); return }
        let left = text.commonPrefix(with: revised)
        let before = String(text.dropFirst(left.count))
        let after = String(revised.dropFirst(left.count))
        let tail = String(before.reversed()).commonPrefix(with: String(after.reversed()))
        let change = NSRange(location: left.utf16.count, length: before.utf16.count - tail.utf16.count)
        replace(change, with: String(after.dropLast(tail.count)))
    }

    mutating func annotate(_ range: NSRange, as source: WriterAuthor) {
        guard let actual = Range(range, in: text), !actual.isEmpty else { return }
        replace(range, with: String(text[actual]), source: source)
    }

    func matches(_ query: String) -> Bool {
        query.isEmpty || name.localizedCaseInsensitiveContains(query) || text.localizedCaseInsensitiveContains(query)
    }
}

struct WriterLibrary: Codable, Equatable {
    var files: [Manuscript] = []
    var folders: [WriterFolder] = []
    var recent: [UUID] = []
    var options = WriterOptions()

    func file(_ id: UUID) -> Manuscript? { files.first { $0.id == id } }
    func folder(_ id: UUID) -> WriterFolder? { folders.first { $0.id == id } }

    func linked(_ name: String, from parent: UUID?) -> Manuscript? {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let matches = files.filter { $0.deleted == nil && ($0.stem.lowercased() == key || $0.name.lowercased() == key) }
        return matches.first { $0.parent == parent } ?? matches.first
    }

    func uniqueName(_ input: String, in parent: UUID?, except id: UUID? = nil) -> String {
        let cleaned = input.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let candidate = cleaned.isEmpty || cleaned == "." || cleaned == ".." ? "Untitled" : cleaned
        let ext = (candidate as NSString).pathExtension.lowercased()
        let includesExtension = ["txt", "md", "markdown", "text"].contains(ext)
        let stem = includesExtension ? (candidate as NSString).deletingPathExtension : candidate
        let fileType = includesExtension ? ext : "md"
        var tail = ""
        var attempt = 1
        while files.contains(where: {
            $0.id != id && $0.parent == parent && $0.name.lowercased() == (stem + tail + "." + fileType).lowercased()
        }) {
            attempt += 1
            tail = " \(attempt)"
        }
        return stem + tail + "." + fileType
    }

    @discardableResult
    mutating func add(_ name: String, text: String = "", in parent: UUID? = nil) -> UUID {
        let file = Manuscript(name: uniqueName(name, in: parent), text: text, parent: parent)
        files.append(file)
        return file.id
    }

    mutating func put(_ value: Manuscript) {
        guard let index = files.firstIndex(where: { $0.id == value.id }) else { return }
        var item = value
        item.name = uniqueName(value.name, in: value.parent, except: value.id)
        files[index] = item
    }

    mutating func opened(_ id: UUID) {
        recent.removeAll { $0 == id }
        recent.insert(id, at: 0)
        recent = Array(recent.prefix(30))
    }

    func sorted(_ items: [Manuscript]) -> [Manuscript] {
        let ordered = items.sorted { left, right in
            switch options.sort {
            case .name: return left.name.localizedStandardCompare(right.name) == .orderedAscending
            case .modified: return left.modified < right.modified
            case .created: return left.created < right.created
            case .fileType:
                let a = (left.name as NSString).pathExtension
                let b = (right.name as NSString).pathExtension
                return a == b ? left.name < right.name : a < b
            }
        }
        return options.ascending ? ordered : Array(ordered.reversed())
    }

    mutating func removeFolder(_ id: UUID) {
        guard let old = folder(id) else { return }
        for index in folders.indices where folders[index].parent == id { folders[index].parent = old.parent }
        for item in files.filter({ $0.parent == id }) {
            var copy = item
            copy.parent = old.parent
            put(copy)
        }
        folders.removeAll { $0.id == id }
    }

    static func examples() -> Self {
        let folder = WriterFolder(name: "Alice in Wonderland")
        var book = Self(folders: [folder])
        let first = book.add("01. Into the Rabbit Hole.txt", text: """
        # Into the Rabbit Hole

        In another moment Alice went after it, never once considering how in the world she was to get out again.

        The rabbit-hole went straight on like a tunnel for some way, and then dipped suddenly down, so suddenly that Alice had not a moment to think about stopping herself before she found herself falling down a very deep well.

        ## The Long Fall

        Down, down, down. Would the fall **never** come to an end? “I wonder how many miles I’ve fallen by this time?” she said aloud.

        > I must be getting somewhere near the centre of the earth.

        [[02. The Pool of Tears]]

        #reading
        """, in: folder.id)
        book.add("02. The Pool of Tears.txt", text: """
        # The Pool of Tears

        “Curiouser and curiouser!” cried Alice (she was so much surprised, that for the moment she quite forgot how to speak good English).

        [[01. Into the Rabbit Hole]]
        """, in: folder.id)
        book.add("Field Notes.md", text: """
        # Field Notes

        - [x] Read the first chapter
        - [ ] Compare the editions
        - [ ] Write about the illustrations

        [[01. Into the Rabbit Hole]]

        #reading #research
        """)
        book.add("A Working Draft.txt", text: """
        # A Working Draft

        Actually, the morning train was delayed. The station was very quiet.

        I just wanted to finish the first chapter before the city came into view.

        The earth curved away in blue and gold.
        """)
        let i = book.files.count - 1
        book.files[i].starred = true
        let quote = (book.files[i].text as NSString).range(of: "The earth curved away in blue and gold.")
        book.files[i].annotate(quote, as: .ai)
        book.opened(first)
        return book
    }
}

struct WriterDisk {
    let url: URL
    static func library(_ id: UUID?) throws -> Self {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        let path = id.map { "Tests/\($0.uuidString)" } ?? "Documents"
        return .init(url: support.appendingPathComponent("OpenIAWriter/\(path)/library.json"))
    }

    func open(sample: Bool) throws -> WriterLibrary {
        if !FileManager.default.fileExists(atPath: url.path) {
            let data: WriterLibrary = sample ? .examples() : .init()
            try save(data)
            return data
        }
        return try JSONDecoder().decode(WriterLibrary.self, from: Data(contentsOf: url))
    }

    func save(_ data: WriterLibrary) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(data).write(to: url, options: .atomic)
    }
}
