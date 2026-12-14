import Foundation

extension MuseWorkspace {
    /// Copy the reachable board graph once. Repeated placements in that graph
    /// refer to one new card. Attachments are immutable and can safely share a
    /// file until neither the original nor the copy refers to it.
    @discardableResult
    mutating func duplicateBoard(_ source: UUID, on parent: UUID) -> UUID? {
        guard let original = cards[source], boards[source] != nil, boards[parent] != nil else { return nil }

        var ids: [UUID:UUID] = [:]
        var queue = [source]
        while let next = queue.popLast() {
            guard ids[next] == nil else { continue }
            guard let card = cards[next] else { return nil }
            ids[next] = UUID()
            if let board = boards[next] { queue.append(contentsOf: board.placements.map(\.card)) }
            if let excerpt = card.excerptSource { queue.append(excerpt) }
        }
        guard let rootCopy = ids[source] else { return nil }

        let base = original.title + " copy"
        let titles = Set(cards.values.filter { $0.kind == .board }.map(\.title))
        var label = base
        var ordinal = 2
        while titles.contains(label) {
            label = "\(base) \(ordinal)"
            ordinal += 1
        }

        var copy = self
        for (before, after) in ids {
            guard var card = cards[before] else { return nil }
            card.id = after
            if before == source { card.title = label }
            if let excerpt = card.excerptSource { card.excerptSource = ids[excerpt] }
            copy.cards[after] = card

            guard let board = boards[before] else { continue }
            var made = MuseBoard(id: after)
            var placements: [UUID:UUID] = [:]
            for spot in board.placements {
                guard let target = ids[spot.card] else { return nil }
                let newSpot = Placement(card: target, frame: spot.frame)
                made.placements.append(newSpot)
                placements[spot.id] = newSpot.id
            }
            for edge in board.connections {
                guard let from = placements[edge.from], let to = placements[edge.to] else { return nil }
                made.connections.append(Connection(from: from, to: to))
            }
            for var mark in board.ink {
                mark.id = UUID()
                made.ink.append(mark)
            }
            copy.boards[after] = made
        }
        guard copy.place(rootCopy, on: parent) != nil, copy.valid else { return nil }
        self = copy
        return rootCopy
    }
}
