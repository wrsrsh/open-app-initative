import Foundation

/// Each location identifies one placement of a card. A search result
/// can focus one of several placements even when two are on the same board.
struct CardLocation: Identifiable, Equatable {
    let id: UUID
    let board: UUID
    let path: String
}

struct CardLocations {
    private var byCard: [UUID: [CardLocation]] = [:]
    subscript(_ card: UUID) -> [CardLocation] { byCard[card] ?? [] }

    init(_ workspace: MuseWorkspace, preferred: UUID? = nil) {
        // Match the shortest route used by workspace navigation. Index all
        // placements in one pass so rendering a result row needs no traversal.
        var pending = [workspace.root]
        var paths = [workspace.root: workspace.cards[workspace.root]?.title ?? "Home"]
        var cursor = 0
        while cursor < pending.count {
            let current = pending[cursor]
            cursor += 1
            for spot in workspace.boards[current]?.placements ?? [] {
                guard workspace.boards[spot.card] != nil, paths[spot.card] == nil,
                      let name = workspace.cards[spot.card]?.title else { continue }
                paths[spot.card] = [paths[current], name].compactMap { $0 }.joined(separator: " › ")
                pending.append(spot.card)
            }
        }

        // A board may be held in the inbox without a placement on Home.
        let other = workspace.boards.keys.filter { paths[$0] == nil }
        pending += other.sorted { $0.uuidString < $1.uuidString }
        if let preferred, let current = pending.firstIndex(of: preferred) {
            pending.remove(at: current)
            pending.insert(preferred, at: 0)
        }
        for board in pending {
            let title = paths[board] ?? workspace.cards[board]?.title ?? "Workspace"
            let entries = workspace.boards[board]?.placements ?? []
            var totals = [UUID: Int]()
            for spot in entries { totals[spot.card, default: 0] += 1 }
            var order = [UUID: Int]()
            for spot in entries {
                order[spot.card, default: 0] += 1
                let number = order[spot.card, default: 1]
                let suffix = totals[spot.card, default: 1] > 1 ? " · \(number)" : ""
                let result = CardLocation(id: spot.id, board: board, path: title + suffix)
                byCard[spot.card, default: []].append(result)
            }
        }
    }
}
