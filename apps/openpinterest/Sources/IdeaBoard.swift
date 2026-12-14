import Foundation

enum LibraryProblem: LocalizedError, Equatable {
    case unnamed, duplicate, missing, invalidPlacement
    var errorDescription: String? {
        switch self {
        case .unnamed: "Use a name with 1 to 60 characters."
        case .duplicate: "That name is already taken here."
        case .missing: "This item is no longer available."
        case .invalidPlacement: "Choose a section in this board."
        }
    }
    static func checkedName(_ proposed: String, excluding existing: [String] = []) throws -> String {
        let title = proposed.trimmingCharacters(in:.whitespacesAndNewlines)
        guard (1...60).contains(title.count) else { throw Self.unnamed }
        guard !existing.contains(where:{ $0.localizedCaseInsensitiveCompare(title) == .orderedSame }) else { throw Self.duplicate }
        return title
    }
}

struct IdeaSection: Identifiable, Equatable, Codable, Hashable, Sendable {
    var id = UUID()
    var name: String
}

struct SavedIdea: Identifiable, Equatable, Codable, Hashable, Sendable {
    var id: String
    var section: UUID?
    var date = Date()
}

struct IdeaBoard: Identifiable, Equatable, Codable, Sendable {
    var id = UUID()
    var title: String
    var note = ""
    var secret = false
    var sections: [IdeaSection] = []
    var items: [SavedIdea] = []
    var cover: String?
    var updated = Date()

    var first: String? { cover ?? items.first?.id }
    var orderedIDs: [String] {
        guard let cover else { return items.map(\.id) }
        return [cover] + items.map(\.id).filter { $0 != cover }
    }

    func placement(_ id: String) -> SavedIdea? { items.first { $0.id == id } }

    mutating func addSection(_ name: String) throws -> UUID {
        let checked = try LibraryProblem.checkedName(name,excluding:sections.map(\.name))
        let section = IdeaSection(name:checked)
        sections.append(section)
        updated = Date()
        return section.id
    }

    mutating func removeSection(_ id: UUID) {
        sections.removeAll { $0.id == id }
        for index in items.indices where items[index].section == id { items[index].section = nil }
        updated = Date()
    }

    mutating func save(_ pin: String, toSection section: UUID?) throws {
        guard section == nil || sections.contains(where:{ $0.id == section }) else {
            throw LibraryProblem.invalidPlacement
        }
        if let previous = placement(pin), previous.section == section { return }
        items.removeAll { $0.id == pin }
        items.insert(SavedIdea(id:pin,section:section),at:0)
        updated = Date()
    }

    mutating func remove(_ pin: String) {
        items.removeAll { $0.id == pin }
        if cover == pin { cover = nil }
        updated = Date()
    }

    func valid(allowed: Set<String>) -> Bool {
        let keys = Set(items.map(\.id))
        let destinations = Set(sections.map(\.id))
        return (try? LibraryProblem.checkedName(title)) != nil &&
            items.count == keys.count && keys.isSubset(of:allowed) &&
            destinations.count == sections.count &&
            items.allSatisfy { $0.section == nil || destinations.contains($0.section!) } &&
            (cover == nil || keys.contains(cover!))
    }
}

struct IdeaBoards: Codable, Equatable, Sendable {
    var boards: [IdeaBoard] = []
    var savedIDs: Set<String> { Set(boards.flatMap { $0.items.map(\.id) }) }

    func containing(_ id: String) -> [IdeaBoard] {
        boards.filter { $0.placement(id) != nil }
    }

    func board(_ id: UUID) -> IdeaBoard? { boards.first { $0.id == id } }

    mutating func create(_ title: String, secret: Bool, note: String = "", initial: [String] = []) throws -> UUID {
        let name = try LibraryProblem.checkedName(title,excluding:boards.map(\.title))
        var board = IdeaBoard(title:name,note:note,secret:secret)
        for pin in initial.reversed() { try board.save(pin,toSection:nil) }
        boards.insert(board,at:0)
        return board.id
    }

    mutating func edit(_ id: UUID, title: String, note: String, secret: Bool) throws {
        let name = try LibraryProblem.checkedName(title,excluding:boards.filter { $0.id != id }.map(\.title))
        try update(id) { board in
            board.title = name
            board.note = note.trimmingCharacters(in:.whitespacesAndNewlines)
            board.secret = secret
            board.updated = Date()
        }
    }

    mutating func update(_ id: UUID,_ change: (inout IdeaBoard) throws -> Void) throws {
        guard let index = boards.firstIndex(where:{ $0.id == id }) else { throw LibraryProblem.missing }
        var copy = boards[index]
        try change(&copy)
        boards[index] = copy
    }

    mutating func place(_ pin: String, in id: UUID, section: UUID? = nil, movingFrom previous: UUID? = nil) throws {
        if let previous, board(previous)?.placement(pin) == nil { throw LibraryProblem.missing }
        try update(id) { try $0.save(pin,toSection:section) }
        if let previous, previous != id { try update(previous) { $0.remove(pin) } }
    }

    mutating func delete(_ id: UUID) { boards.removeAll { $0.id == id } }

    func valid(allowed: Set<String>) -> Bool {
        Set(boards.map(\.id)).count == boards.count && boards.allSatisfy { $0.valid(allowed:allowed) }
    }
}

/// A review is bound to these exact two boards. A later edit to either board
/// must be reviewed before moving pins or changing their local visibility.
struct BoardTransfer: Equatable, Sendable {
    enum Kind: String, Sendable { case move = "Move", copy = "Copy" }

    enum Problem: LocalizedError, Equatable {
        case empty, sameBoardCopy, stale, privacy
        var errorDescription: String? {
            switch self {
            case .empty: "Select at least one pin."
            case .sameBoardCopy: "A pin can appear only once on a board. Move it to a section instead."
            case .stale: "The boards have changed. Close Organize and check your selection."
            case .privacy: "Review the destination’s privacy before continuing."
            }
        }
    }

    let kind: Kind
    let source: IdeaBoard
    let destination: IdeaBoard
    let section: IdeaSection?
    let selected: [String]
    let additions: [String]

    init(_ kind: Kind, from source: IdeaBoard, to destination: IdeaBoard,
         section: UUID? = nil, selected: Set<String>) throws {
        guard !selected.isEmpty else { throw Problem.empty }
        let same = source.id == destination.id
        guard !same || kind == .move else { throw Problem.sameBoardCopy }
        guard !same || source == destination else { throw Problem.stale }
        let target = destination.sections.first { $0.id == section }
        guard section == nil || target != nil else { throw LibraryProblem.invalidPlacement }
        let ordered = source.items.lazy.map(\.id).filter { selected.contains($0) }
        let pins = Array(ordered)
        guard pins.count == selected.count else { throw LibraryProblem.missing }

        self.kind = kind
        self.source = source
        self.destination = destination
        self.section = target
        self.selected = pins
        if same {
            // Within a board, changing a section never changes the saved date or order.
            additions = source.items.filter { selected.contains($0.id) && $0.section != section }.map(\.id)
        } else {
            // Across boards an existing placement wins, including its cover and section.
            let existing = Set(destination.items.map(\.id))
            additions = pins.filter { !existing.contains($0) }
        }
    }

    var sameBoard: Bool { source.id == destination.id }
    var removesOriginals: Bool { kind == .move && !sameBoard }
    var unchanged: Int { selected.count - additions.count }
    var changed: Int { removesOriginals ? selected.count : additions.count }
    var needsReview: Bool { source.secret && !destination.secret && !additions.isEmpty }
    var sourceCount: Int { source.items.count - (removesOriginals ? selected.count : 0) }
    var destinationCount: Int { destination.items.count + (sameBoard ? 0 : additions.count) }
    var action: String { "\(kind.rawValue) \(changed) \(changed == 1 ? "pin" : "pins")" }
    var message: String {
        let verb = kind == .move ? "Moved" : "Copied"
        return "\(verb) \(changed) \(changed == 1 ? "pin" : "pins") to \(section?.name ?? destination.title)"
    }

    func apply(to boards: inout IdeaBoards, privacyAccepted: Bool, now: Date = Date()) throws {
        guard boards.board(source.id) == source, boards.board(destination.id) == destination else {
            throw Problem.stale
        }
        guard !needsReview || privacyAccepted else { throw Problem.privacy }
        guard changed > 0 else { return }
        var next = boards
        if sameBoard {
            let movable = Set(additions)
            try next.update(source.id) { board in
                for index in board.items.indices where movable.contains(board.items[index].id) {
                    board.items[index].section = section?.id
                }
                board.updated = now
            }
        } else {
            if !additions.isEmpty {
                let incoming = additions.map { SavedIdea(id: $0, section: section?.id, date: now) }
                try next.update(destination.id) { board in
                    board.items.insert(contentsOf: incoming, at: 0)
                    board.updated = now
                }
            }
            if removesOriginals {
                let moved = Set(selected)
                try next.update(source.id) { board in
                    board.items.removeAll { moved.contains($0.id) }
                    if let cover = board.cover, moved.contains(cover) { board.cover = nil }
                    board.updated = now
                }
            }
        }
        boards = next
    }
}
