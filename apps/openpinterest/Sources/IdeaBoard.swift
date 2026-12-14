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
