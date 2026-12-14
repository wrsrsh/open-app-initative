import Foundation

struct LocalNotice: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var message: String
    var thumbnail: String?
    var date = Date()
    var read = false
}

struct DiscoveryArchive: Codable, Equatable, Sendable {
    var setup = DiscoverySetup()
    var collections = IdeaBoards()
    var undoBoards: IdeaBoards?
    var undoTitle: String?
    var likes: Set<String> = []
    var followed: Set<String> = []
    var hidden: Set<String> = []
    var queries: [String] = []
    var visits: [String] = []
    var pages: [ScrapbookPage] = []
    var imported: [PhotoIdea] = []
    var notices: [LocalNotice] = []
    var bio = "Looking for inspiration!"
    var avatar: String?
    var unread: Int { notices.filter { !$0.read }.count }

    static func sample(_ shelf: IdeaShelf) throws -> Self {
        var archive = Self()
        let ideas = shelf.ideas.map(\.id)
        _ = try archive.collections.create("Color studies",secret:true,initial:Array(ideas.dropFirst(6).prefix(4)))
        _ = try archive.collections.create("Weekend plans",secret:false,initial:Array(ideas.dropFirst(9).prefix(5)))
        archive.notices = [
            LocalNotice(message:"Two sample boards are ready to explore.",thumbnail:ideas.last),
            LocalNotice(message:"Try layering a photo and a caption in a local collage.",thumbnail:ideas.first)
        ]
        return archive
    }

    mutating func remember(_ query: String) {
        let term = String(query.trimmingCharacters(in:.whitespacesAndNewlines).prefix(100))
        guard !term.isEmpty else { return }
        queries.removeAll { $0.localizedCaseInsensitiveCompare(term) == .orderedSame }
        queries.insert(term,at:0)
        queries = Array(queries.prefix(20))
    }

    mutating func recordView(_ id: String) {
        guard setup.suggestedFromActivity else { return }
        visits.removeAll { $0 == id }
        visits.insert(id,at:0)
        visits = Array(visits.prefix(50))
    }

    mutating func notify(_ message: String,pin: String?) {
        notices.insert(LocalNotice(message:message,thumbnail:pin),at:0)
        notices = Array(notices.prefix(30))
    }

    mutating func editBoards(_ message: String, edit: (inout IdeaBoards) throws -> Void) throws {
        let before = collections
        var after = before
        try edit(&after)
        guard before != after else { return }
        undoBoards = before
        undoTitle = message
        collections = after
    }

    mutating func undo() {
        if let undoBoards { collections = undoBoards }
        undoBoards = nil
        undoTitle = nil
    }

    /// Publish the reviewed board edit and its one-step undo together, only
    /// after a validated library has been written successfully.
    func savingBoards(_ title: String, to file: URL, shelf: IdeaShelf,
                      edit: (inout IdeaBoards) throws -> Void) throws -> Self {
        var next = self
        try next.editBoards(title, edit: edit)
        guard next.collections != collections else { return self }
        return try next.writingBoardState(to: file, shelf: shelf)
    }

    func undoingBoards(to file: URL, shelf: IdeaShelf) throws -> Self {
        guard undoBoards != nil else { return self }
        var next = self
        next.undo()
        return try next.writingBoardState(to: file, shelf: shelf)
    }

    private func writingBoardState(to file: URL, shelf: IdeaShelf) throws -> Self {
        var snapshot = self
        snapshot.setup = setup.draft
        guard snapshot.valid(for: shelf) else { throw CocoaError(.coderInvalidValue) }
        try snapshot.write(file)
        return self
    }

    mutating func savePage(_ draft: ScrapbookPage) {
        var page = draft
        page.updated = Date()
        page.title = String(page.title.trimmingCharacters(in:.whitespacesAndNewlines).prefix(90))
        if page.title.isEmpty { page.title = "Untitled collage" }
        pages.removeAll { $0.id == page.id }
        pages.insert(page,at:0)
    }

    /// Keep the editor and its last successful snapshot independent until the
    /// replacement archive passes the same checks as a cold launch.
    func savingPage(_ draft: ScrapbookPage, to file: URL, shelf: IdeaShelf) throws -> Self {
        var next = self
        next.savePage(draft)
        next.setup = setup.draft
        guard next.valid(for: shelf) else { throw PageSaveError.invalidContent }
        try next.write(file)
        return next
    }

    enum PageSaveError: Error { case invalidContent, busy, readOnly }

    func valid(for shelf: IdeaShelf) -> Bool {
        let media = Set(shelf.byID.keys)
        let allowed = media.union(imported.map(\.id))
        return allowed.count == media.count + imported.count &&
            imported.allSatisfy { $0.valid && $0.asset == $0.id+".jpg" && $0.id.hasPrefix("local-") } &&
            Set(pages.map(\.id)).count == pages.count &&
            collections.valid(allowed:allowed) && undoBoards?.valid(allowed:allowed) != false &&
            pages.allSatisfy { $0.valid(allowed:allowed) } &&
            Set(setup.topics).count == setup.topics.count && setup == setup.draft
    }

    /// Only advance the form once its new position can be recovered after a restart.
    func savingExampleAddress(to file: URL) throws -> Self {
        guard setup.step == .address, setup.validExampleAddress else {
            throw AddressDraftError.invalidExample
        }
        var next = self
        next.setup.next()
        try next.write(file)
        return next
    }

    enum AddressDraftError: Error { case invalidExample, readOnly }

    func write(_ file: URL) throws {
        var local = self
        local.setup = setup.draft
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        try encoder.encode(local).write(to:file,options:.atomic)
    }

    static func load(_ file:URL, shelf: IdeaShelf) throws -> Self {
        guard FileManager.default.fileExists(atPath:file.path) else { return try sample(shelf) }
        let saved = try PropertyListDecoder().decode(Self.self,from:Data(contentsOf:file))
        guard saved.valid(for:shelf) else { throw CocoaError(.fileReadCorruptFile) }
        return saved
    }
}
