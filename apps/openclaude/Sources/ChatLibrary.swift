import Foundation

enum ReplyEngine: String, Codable, CaseIterable, Identifiable, Sendable {
    case studio = "Local Studio", brief = "Local Brief", device = "Apple on device"
    var id: String { rawValue }
}

enum ReplyState: String, Codable, Sendable {
    case ready, streaming, stopped, interrupted, failed
}

enum ChatError: LocalizedError, Equatable {
    case size, format, missing, limit, duplicate, corrupted
    var errorDescription: String? {
        switch self {
        case .size: "This file exceeds 2 MB. Choose a smaller file or paste an excerpt."
        case .format: "This file has no readable text. Choose a UTF-8 document, a text PDF or an image with text."
        case .missing: "The file couldn’t be read. Try a file stored on this device."
        case .limit: "Up to four files fit in a message. Remove one to add another."
        case .duplicate: "This file is already attached."
        case .corrupted: "This workspace could not be read. Its original file is intact."
        }
    }
}

struct ChatAttachment: Identifiable, Codable, Hashable, Sendable {
    static let maximumBytes = 2 * 1024 * 1024
    var id = UUID()
    let name: String
    let body: String
    let size: Int
    var thumbnail: Data?

    static func text(_ data: Data, name: String) throws -> Self {
        guard data.count <= maximumBytes else { throw ChatError.size }
        guard let text = String(data: data, encoding: .utf8),
              !text.contains("\0"), !text.trimmed.isEmpty else { throw ChatError.format }
        return .init(name: name, body: text, size: data.count)
    }

    private static func example(name: String, body: String) -> Self {
        Self(name: name, body: body, size: body.utf8.count)
    }

    static let fieldNotes = example(name: "Workshop notes.md", body: """
    The summer print workshop will open in June. The class has twelve places.
    Maya will book the studio by Friday.
    Theo will prepare a sample booklet and cut paper for the group.
    We agreed to test two ink colors before ordering supplies.
    The remaining budget is $240.
    """)
    static let readingList = example(name: "Reading list.txt", body: """
    Letterpress — printing from raised type.
    Kerning — adjusting space between pairs of letters.
    Leading — the distance between lines of type.
    """)
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct ChatDraft: Codable, Equatable, Sendable {
    var text = "" {
        didSet { if oldValue != text { selection = nil } }
    }
    var files: [ChatAttachment] = []
    private(set) var selection: NSRange?

    /// Persist UTF-16 coordinates, never a String.Index tied to another copy.
    private func validated(_ range: NSRange) -> Range<String.Index>? {
        let size = text.utf16.count
        guard range.location >= 0, range.location <= size,
              range.length >= 0, range.length <= size - range.location else { return nil }
        return Range(range, in: text)
    }

    var selectedText: Range<String.Index> {
        selection.flatMap(validated) ?? text.endIndex..<text.endIndex
    }

    @discardableResult
    mutating func remember(_ range: NSRange, in value: String) -> Bool {
        guard value.utf16.elementsEqual(text.utf16), validated(range) != nil else { return false }
        selection = range
        return true
    }

    @discardableResult
    mutating func selectParagraph() -> Bool {
        guard !text.isEmpty else { return false }
        let range = NSRange(selectedText, in: text)
        let span = (text as NSString).paragraphRange(for: range)
        guard let paragraph = validated(span) else { return false }
        var end = paragraph.upperBound
        while end > paragraph.lowerBound, text[text.index(before: end)].isNewline {
            end = text.index(before: end)
        }
        guard end > paragraph.lowerBound else { return false }
        selection = NSRange(paragraph.lowerBound..<end, in: text)
        return true
    }

    mutating func quoteSelection() {
        let span = selectedText
        guard !span.isEmpty else { return }
        let start = NSRange(span, in: text).location
        let quoted = String(text[span]).components(separatedBy: "\n").map { "> " + $0 }.joined(separator: "\n")
        text.replaceSubrange(span, with: quoted)
        selection = NSRange(location: start, length: quoted.utf16.count)
    }

    var summary: String {
        if !text.trimmed.isEmpty { return String(text.trimmed.prefix(150)).replacingOccurrences(of: "\n", with: " ") }
        return files.map(\.name).joined(separator: ", ")
    }
    var canSend: Bool { !text.trimmed.isEmpty || !files.isEmpty }

    mutating func attach(_ file: ChatAttachment) throws {
        guard files.count < 4 else { throw ChatError.limit }
        guard file.size <= ChatAttachment.maximumBytes else { throw ChatError.size }
        guard !files.contains(where: { $0.name == file.name && $0.body == file.body }) else { throw ChatError.duplicate }
        files.append(file)
    }
}

struct ChatArtifact: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var title: String
    var revisions: [String]
    var content: String { revisions.last ?? "" }
    mutating func revise(_ text: String) {
        guard !text.trimmed.isEmpty, content != text else { return }
        revisions.append(text)
    }
}

/// A link into the exact file the user sent. Neither the file nor its
/// surrounding paragraphs need to be duplicated in the reply's metadata.
struct ChatReference: Identifiable, Codable, Hashable, Sendable {
    let messageID, fileID: UUID
    let line: Int
    let location, length: Int
    var id: String { "\(messageID)-\(fileID)-\(location)-\(length)" }

    func excerpt(in file: ChatAttachment) -> String? {
        guard file.id == fileID, line > 0, location >= 0, length > 0,
              location <= file.body.utf16.count, length <= file.body.utf16.count - location,
              let r = Range(NSRange(location: location, length: length), in: file.body) else { return nil }
        return String(file.body[r])
    }
}

struct ChatMessage: Identifiable, Codable, Equatable, Sendable {
    enum Author: String, Codable, Sendable { case user, assistant }
    var id = UUID()
    var author: Author
    var text: String
    var files: [ChatAttachment] = []
    var engine: ReplyEngine?
    var state = ReplyState.ready
    var failure: String?
    var reaction: Bool?
    var artifact: ChatArtifact?
    var references: [ChatReference]?
    var created = Date()
}

/// Consecutive responses to the same prompt are attempts at one answer.
/// The archive keeps every attempt, including interrupted partial responses.
struct ChatTurn: Identifiable, Equatable, Sendable {
    let id: UUID
    let prompt: ChatMessage?
    var attempts: [ChatMessage]

    var current: [ChatMessage] { [prompt, attempts.last].compactMap { $0 } }
}

struct ChatThread: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var title = "Untitled"
    var project: String?
    var starred = false
    var archived = false
    var temporary = false
    var engine = ReplyEngine.studio
    var draft = ChatDraft()
    var messages: [ChatMessage] = []
    var modified = Date()
    var streaming: Bool { messages.last?.state == .streaming }
    var blank: Bool { title == "Untitled" && !draft.canSend && messages.isEmpty && !starred && project == nil }
    var canSend: Bool { !streaming && draft.canSend && !archived }
    var hasArtifact: Bool { messages.contains { $0.artifact != nil } }

    var turns: [ChatTurn] {
        var result: [ChatTurn] = []
        for message in messages {
            if message.author == .user {
                result.append(ChatTurn(id: message.id, prompt: message, attempts: []))
            } else if let index = result.indices.last, result[index].prompt != nil {
                result[index].attempts.append(message)
            } else {
                // Imported standalone replies do not become each other's retries.
                result.append(ChatTurn(id: message.id, prompt: nil, attempts: [message]))
            }
        }
        return result
    }

    struct SearchHit: Sendable, Equatable {
        enum Source: String, Sendable {
            case title = "Title", project = "Project", draft = "Draft", attachment = "File"
            case prompt = "You", response = "Response", artifact = "Artifact"
        }
        let source: Source
        let before, match, after: String
    }

    /// Show the line containing the match, even when a long chat title or a
    /// previous response leaves the term outside the first screenful of text.
    func searchHit(_ query: String) -> SearchHit? {
        let phrase = query.trimmed
        guard !temporary, !phrase.isEmpty else { return nil }
        func hit(_ source: SearchHit.Source, _ value: String) -> SearchHit? {
            guard let range = value.range(of: phrase, options: [.caseInsensitive, .diacriticInsensitive],
                                          locale: .current) else { return nil }
            let prefix = value[..<range.lowerBound].suffix(25)
            let suffix = value[range.upperBound...].prefix(45)
            let left = prefix.suffix(from: prefix.lastIndex(where: \.isNewline).map { prefix.index(after: $0) }
                                     ?? prefix.startIndex)
            let right = suffix.prefix { !$0.isNewline }
            let start = (left.startIndex != value.startIndex && left.startIndex == prefix.startIndex ? "…" : "")
            let end = right.endIndex != value.endIndex && right.endIndex == suffix.endIndex ? "…" : ""
            return SearchHit(source: source, before: start + left.replacingOccurrences(of: "**", with: ""),
                             match: String(value[range]), after: right.replacingOccurrences(of: "**", with: "") + end)
        }
        if let match = hit(.title, title) ?? hit(.project, project ?? "") ?? hit(.draft, draft.text) { return match }
        for file in draft.files {
            if let match = hit(.attachment, file.name) { return match }
        }
        for item in messages.reversed() {
            if let match = hit(item.author == .user ? .prompt : .response, item.text) { return match }
            for file in item.files {
                if let match = hit(.attachment, file.name) { return match }
            }
            if let artifact = item.artifact, let match = hit(.artifact, artifact.content) { return match }
        }
        return nil
    }

    func contains(_ query: String) -> Bool {
        query.trimmed.isEmpty || searchHit(query) != nil
    }

    mutating func request(retry: Bool = false, now: Date = Date()) -> Generation? {
        guard !streaming, !archived else { return nil }
        let prompt: ChatMessage
        if retry {
            guard let user = messages.last(where: { $0.author == .user }) else { return nil }
            prompt = user
        } else {
            guard draft.canSend else { return nil }
            prompt = ChatMessage(author: .user, text: draft.text.trimmed, files: draft.files, created: now)
            if messages.isEmpty && title == "Untitled" {
                let line = String(prompt.text.split(whereSeparator: \.isNewline).first ?? "")
                title = line.isEmpty ? (draft.files.first?.name ?? "Untitled") : String(line.prefix(56))
            }
            messages.append(prompt)
            draft = ChatDraft()
        }
        let answer = ChatMessage(author: .assistant, text: "", engine: engine, state: .streaming, created: now)
        // Superseded attempts remain available for review without leaking
        // several conflicting answers into a subsequent model request.
        let history = turns.flatMap(\.current).prefix { $0.id != prompt.id }.suffix(8)
        messages.append(answer)
        modified = now
        return Generation(thread: id, answer: answer.id, engine: engine, prompt: prompt, history: Array(history))
    }

    mutating func stop(_ reason: ReplyState = .stopped) {
        guard streaming else { return }
        messages[messages.count - 1].state = reason
    }

    @discardableResult
    mutating func receive(_ request: Generation, text: String, state: ReplyState = .streaming,
                          failure: String? = nil, artifact: ChatArtifact? = nil,
                          references: [ChatReference]? = nil) -> Bool {
        guard request.thread == id, messages.last?.id == request.answer, streaming else { return false }
        let i = messages.count - 1
        messages[i].text = text
        messages[i].state = state
        messages[i].failure = failure
        if state == .ready {
            messages[i].artifact = artifact
            messages[i].references = references
        }
        return true
    }
}

struct Generation: Sendable {
    let thread: UUID
    let answer: UUID
    let engine: ReplyEngine
    let prompt: ChatMessage
    let history: [ChatMessage]
}

enum ChatFilter: String, CaseIterable, Identifiable {
    case all = "All chats", starred = "Starred", archived = "Archived", artifacts = "Artifacts", drafts = "Drafts"
    var id: String { rawValue }
}

struct ChatLibrary: Codable, Equatable, Sendable {
    var started = false
    var name = "Guest"
    var theme = "System"
    var preferredEngine = ReplyEngine.studio
    var threads: [ChatThread] = []
    var selected: UUID?
    var projects: [String] = []
    var active: ChatThread? { threads.first { $0.id == selected } }

    func list(_ filter: ChatFilter = .all, query: String = "", project: String? = nil) -> [ChatThread] {
        threads.filter { item in
            guard !item.temporary && !item.blank, item.archived == (filter == .archived) else { return false }
            if filter == .starred && !item.starred { return false }
            if filter == .drafts && !item.draft.canSend { return false }
            if filter == .artifacts && !item.hasArtifact { return false }
            if let project, item.project != project { return false }
            return item.contains(query)
        }.sorted { $0.modified > $1.modified }
    }

    mutating func change(_ id: UUID, _ edit: (inout ChatThread) -> Void) {
        if let index = threads.firstIndex(where: { $0.id == id }) { edit(&threads[index]) }
    }

    mutating func compose(temporary: Bool = false, project: String? = nil) {
        threads.removeAll { $0.temporary || $0.blank }
        let thread = ChatThread(project: project, temporary: temporary, engine: preferredEngine)
        selected = thread.id
        threads.append(thread)
    }

    @discardableResult
    mutating func select(_ id: UUID) -> Bool {
        guard threads.contains(where: { $0.id == id }) else { return false }
        threads.removeAll { $0.id != id && ($0.temporary || $0.blank) }
        selected = id
        return true
    }

    mutating func delete(_ id: UUID) {
        threads.removeAll { $0.id == id }
        if selected == id { compose() }
    }

    mutating func archive(_ id: UUID) {
        change(id) { $0.stop(); $0.archived = true }
        if selected == id { compose() }
    }

    mutating func move(_ id: UUID, to raw: String?) {
        guard threads.contains(where: { $0.id == id && !$0.temporary }) else { return }
        let title = raw?.trimmed ?? ""
        let destination = projects.first { $0.localizedCaseInsensitiveCompare(title) == .orderedSame } ?? title
        if !destination.isEmpty && !projects.contains(destination) { projects.append(destination) }
        change(id) { $0.project = destination.isEmpty ? nil : destination }
    }

    mutating func recover() {
        for i in threads.indices { threads[i].stop(.interrupted) }
        if started && active == nil { compose() }
    }

    var persisted: Self {
        var copy = self
        copy.threads.removeAll(where: \.temporary)
        if copy.active == nil { copy.selected = nil }
        return copy
    }
}

struct ChatDisk: Sendable {
    let url: URL

    static func library(_ sampleID: UUID?) throws -> Self {
        let manager = FileManager.default
        let root = try manager.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = root.appendingPathComponent("OpenClaude", isDirectory: true)
            .appendingPathComponent(sampleID?.uuidString ?? "Personal", isDirectory: true)
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        return Self(url: folder.appendingPathComponent("library.json"))
    }

    func read() throws -> ChatLibrary? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        var book = try JSONDecoder().decode(ChatLibrary.self, from: Data(contentsOf: url))
        let ids = book.threads.map(\.id)
        guard Set(ids).count == ids.count else { throw ChatError.corrupted }
        book.recover()
        return book
    }

    func write(_ book: ChatLibrary) throws {
        let bytes = try JSONEncoder().encode(book.persisted)
        #if os(iOS)
        try bytes.write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try bytes.write(to: url, options: .atomic)
        #endif
    }
}
