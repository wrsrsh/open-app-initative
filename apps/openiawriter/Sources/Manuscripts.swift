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

enum WriterPart: String, Codable, CaseIterable, Identifiable {
    case adjective = "Adjectives", noun = "Nouns", adverb = "Adverbs", verb = "Verbs", conjunction = "Conjunctions"
    var id: Self { self }
}

enum WriterWarning: String, Codable, CaseIterable, Identifiable {
    case filler = "Fillers", cliche = "Clichés", redundancy = "Redundancies"
    case passive = "Passive Voice", duplicate = "Repeated Words", custom = "Custom Patterns"
    var id: Self { self }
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
    var printOptions: WriterPrintOptions?
    var sort = WriterSort.modified
    var ascending = false
    var patterns = ""
    // Optional keys keep libraries saved before individual checkboxes readable.
    var enabledParts: Set<WriterPart>?
    var enabledChecks: Set<WriterWarning>?
    var analysisLanguage: String?

    var parts: Set<WriterPart> {
        get { enabledParts ?? Set(WriterPart.allCases) }
        set { enabledParts = newValue }
    }
    var checks: Set<WriterWarning> {
        get { enabledChecks ?? Set(WriterWarning.allCases) }
        set { enabledChecks = newValue }
    }

    /// VoiceOver gets the counts represented by the editor decorations.
    /// This summary is never appended to the editable or exported text.
    func editorLabel(syntaxAvailable: Bool, words: Int, warnings: Int, attributions: Int) -> String {
        var items = ["Document"]
        if syntax {
            if !syntaxAvailable { items.append("Syntax unavailable") }
            else if words == 0 { items.append("No syntax matches") }
            else { items.append(words == 1 ? "1 syntax highlight" : "\(words) syntax highlights") }
        }
        if style, warnings > 0 {
            items.append(warnings == 1 ? "1 style suggestion" : "\(warnings) style suggestions")
        }
        if authors, attributions > 0 {
            items.append(attributions == 1 ? "1 marked passage" : "\(attributions) marked passages")
        }
        return items.joined(separator: ", ")
    }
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
    var formerNames: [String]?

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

    func folderPath(_ id: UUID?) -> [String] {
        var result: [String] = []
        var node = id
        var visited: Set<UUID> = []
        while let current = node, visited.insert(current).inserted, let item = folder(current) {
            result.insert(item.name, at: 0)
            node = item.parent
        }
        return result
    }

    func linkCandidates(_ reference: String, from source: UUID?) -> [Manuscript] {
        var target = reference.components(separatedBy: "|")[0].trimmingCharacters(in: .whitespacesAndNewlines)
        let prefix = "On My iPhone:"
        let fromRoot = target.hasPrefix("/") || target.lowercased().hasPrefix(prefix.lowercased())
        if target.lowercased().hasPrefix(prefix.lowercased()) {
            target = String(target.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let path = target.lowercased().split(separator: "/").map(String.init)
        guard let name = path.last, !path.contains(".."), !path.contains(".") else { return [] }
        let folders = Array(path.dropLast())
        let context = fromRoot ? [] : folderPath(source).map { $0.lowercased() }
        struct Rank: Comparable {
            let alias: Int
            let group: Int
            let steps: Int
            let extensionMatch: Int

            static func < (lhs: Rank, rhs: Rank) -> Bool {
                (lhs.alias, lhs.group, lhs.steps, lhs.extensionMatch)
                    < (rhs.alias, rhs.group, rhs.steps, rhs.extensionMatch)
            }
        }
        var closest: Rank?
        var matches: [Manuscript] = []
        for file in files where file.deleted == nil {
            let exact = name == file.name.lowercased()
            let alias = !exact && name != file.stem.lowercased()
            if alias && !(file.formerNames ?? []).contains(where: {
                $0.lowercased() == name || ($0 as NSString).deletingPathExtension.lowercased() == name
            }) { continue }
            let destination = folderPath(file.parent).map { $0.lowercased() }
            if target.hasPrefix("/") {
                guard destination == folders else { continue }
            } else if !folders.isEmpty && Array(destination.suffix(folders.count)) != folders { continue }
            let common = zip(context, destination).prefix { $0.0 == $0.1 }.count
            let up = context.count - common, down = destination.count - common
            let group = up == 0 ? (down == 0 ? 0 : 1) : (down == 0 ? 2 : 3)
            let rank = Rank(alias: alias ? 1 : 0, group: group, steps: up + down, extensionMatch: exact ? 0 : 1)
            if let closest, rank > closest { continue }
            if rank != closest { closest = rank; matches = [] }
            matches.append(file)
        }
        return matches.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func linked(_ name: String, from parent: UUID?) -> Manuscript? {
        let options = linkCandidates(name, from: parent)
        return options.count == 1 ? options.first : nil
    }

    func shortestLink(to destination: Manuscript, from source: UUID?) -> String {
        let parts = folderPath(destination.parent)
        for count in 0...parts.count {
            for name in [destination.stem, destination.name] {
                let proposed = (Array(parts.suffix(count)) + [name]).joined(separator: "/")
                if linked(proposed, from: source)?.id == destination.id { return proposed }
            }
        }
        return "/" + (parts + [destination.name]).joined(separator: "/")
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
        let reserved = Set(files.filter { $0.id != id && $0.parent == parent }.map { $0.name.lowercased() }
            + folders.filter { $0.parent == parent }.map { $0.name.lowercased() })
        while reserved.contains((stem + tail + "." + fileType).lowercased()) {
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
        let previous = files[index]
        if previous.name != item.name {
            let history = [previous.name] + (previous.formerNames ?? []).filter { $0 != previous.name && $0 != item.name }
            item.formerNames = Array(history.prefix(12))
        } else {
            item.formerNames = previous.formerNames
        }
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
        book.add("Walking the river.md", text: """
        # Walking the river

        A field notebook for a slow afternoon, from the market steps to the old signal box.

        ## The first bridge

        Start where the road gives up its pavement to the river. A small square of brass in the last stone step marks an older waterline. Trace it with a finger. The scratches in its surface are shallow at the centre and deep near the corners. Take out the notebook and draw the shape before you attempt to read the date.

        > Let the place set the pace. A walk that takes twice as long as you expected may be going very well.

        The [river archive](https://example.org/archive/river) has a photograph of this bank when the warehouses still had their original roofs. Today the windows catch the sky. The view is easiest to draw in three bands, one for the walls, one for the reflections and one for the current.

        ### What to carry

        - A soft pencil and a small sharpener
        - Two paper clips for holding the page open in the wind
        - A folded copy of the **old town map**
        - A clear envelope for a ticket or leaf

        ## The market

        Follow the row of blue shutters. On a market day, listen for the crates tipping one by one onto the kerb. Between the stalls there is a gap no wider than a bicycle. Through it you can see the clock on the far side of the river.

        1. Write down the time by the face of the clock.
        2. Sketch the hands in the corner of the page.
        3. Look away for a minute and draw the outline of the tower from memory.

        You may find that you have given the roof a different slope. Leave both versions in the notebook. The gap between them is worth recording.

        ## The reed beds

        Past the small workshops the towpath bends. Every few metres the reeds show you a new patch of water. Count the number of distinct sounds you can hear before naming a single one.

        - [x] Record the weather at the bend
        - [ ] Find a word for the sound of a wet rope
        - [ ] Mark the point where the bells are no longer audible

        The best drawing here is often the simplest. A line for the water, a few dark strokes for the reeds, the lifted white of the paper for the wings of a passing gull. If you brought colour, keep it for the last page.

        ## The signal box

        At the end of the cut stands a little brick signal box, now used for storing the rowing club’s oars. Its windows face the wrong way for the present river. Look at the map again and you will see the faint curve of the original channel.

        > Write the detail you will forget first.

        Close the notebook before you turn back. On the way home choose one of the earlier views and look at it again without trying to improve your sketch. Add the date and one short sentence at the bottom of the page.

        For another route, see the [walking index](https://example.org/archive/walks).
        """)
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
