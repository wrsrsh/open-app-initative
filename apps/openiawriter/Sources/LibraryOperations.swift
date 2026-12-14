import Foundation

struct DocumentMove: Equatable {
    let id: UUID
    let origin: UUID?
    let destination: UUID?
    let currentName: String
    let finalName: String
    var needsRename: Bool { currentName != finalName }
}

extension WriterLibrary {
    func proposedFolderName(_ raw: String, parent: UUID?, excluding id: UUID? = nil) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value != ".", value != "..",
              value.rangeOfCharacter(from: CharacterSet(charactersIn: "/:").union(.newlines)) == nil else { return nil }
        var path = parent
        var visited: Set<UUID> = []
        while let current = path {
            guard current != id, visited.insert(current).inserted, let ancestor = folder(current) else { return nil }
            path = ancestor.parent
        }
        let siblings = folders.filter { $0.id != id && $0.parent == parent }.map(\.name)
            + files.filter { $0.parent == parent }.map(\.name)
        var candidate = value
        var suffix = 1
        while siblings.contains(where: { $0.localizedCaseInsensitiveCompare(candidate) == .orderedSame }) {
            suffix += 1
            candidate = value + " \(suffix)"
        }
        return candidate
    }

    @discardableResult
    mutating func saveFolder(_ value: WriterFolder) -> Bool {
        let clean = value.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard proposedFolderName(clean, parent: value.parent, excluding: value.id) == clean else { return false }
        var updated = value
        updated.name = clean
        if let index = folders.firstIndex(where: { $0.id == updated.id }) {
            folders[index] = updated
        } else {
            folders.append(updated)
        }
        return true
    }

    mutating func dissolveFolder(_ id: UUID) {
        guard let original = folder(id) else { return }
        let children = folders.filter { $0.parent == id }
        removeFolder(id)
        for child in children {
            guard let index = folders.firstIndex(where: { $0.id == child.id }),
                  let name = proposedFolderName(child.name, parent: original.parent, excluding: child.id) else { continue }
            folders[index].name = name
        }
    }

    func plannedMove(_ id: UUID, to destination: UUID?) -> DocumentMove? {
        guard let item = file(id), item.deleted == nil, item.parent != destination else { return nil }
        if let destination, folder(destination) == nil { return nil }
        return DocumentMove(id: id, origin: item.parent, destination: destination, currentName: item.name,
                            finalName: uniqueName(item.name, in: destination, except: id))
    }

    @discardableResult
    mutating func moveDocument(_ plan: DocumentMove) -> Bool {
        guard plannedMove(plan.id, to: plan.destination) == plan, var latest = file(plan.id) else { return false }
        latest.parent = plan.destination
        latest.name = plan.finalName
        put(latest)
        return true
    }
}
