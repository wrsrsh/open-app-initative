import Foundation

enum BoardTransferChecks {
    static func run(_ shelf: IdeaShelf) throws {
        let saved = try DiscoveryArchive.sample(shelf)
        var boards = saved.collections
        let sourceID = boards.boards[1].id
        let destinationID = boards.boards[0].id
        var zone = UUID()
        var existingZone = UUID()
        try boards.update(sourceID) { board in
            zone = try board.addSection("Study")
            board.cover = board.items[0].id
            board.items[0].section = zone
        }
        try boards.update(destinationID) { board in
            existingZone = try board.addSection("Already here")
            board.cover = board.items[0].id
            board.items[0].section = existingZone
        }
        let from = boards.boards[1]
        let to = boards.boards[0]
        let shared = to.items[0]
        let selection = Set(from.items.map(\.id))
        precondition(from.secret && !to.secret && selection.contains(shared.id) && from.items.count == 4)
        let move = try BoardTransfer(.move, from: from, to: to, selected: selection)
        let copy = try BoardTransfer(.copy, from: from, to: to, selected: selection)
        precondition(move.needsReview && move.unchanged == 1 && move.changed == 4)
        precondition(move.sourceCount == 0 && move.destinationCount == 8)
        precondition(copy.needsReview && copy.unchanged == 1 && copy.changed == 3)
        precondition(copy.sourceCount == 4 && copy.destinationCount == 8)
        precondition((try? BoardTransfer(.move, from: from, to: to, selected: [])) == nil)
        precondition((try? BoardTransfer(.move, from: from, to: to, section: zone, selected: selection)) == nil)
        precondition((try? BoardTransfer(.move, from: from, to: to, selected: selection.union(["missing"]))) == nil)
        precondition((try? BoardTransfer(.copy, from: from, to: from, selected: selection)) == nil)
        var changed = boards
        do {
            try move.apply(to: &changed, privacyAccepted: false)
            preconditionFailure("No privacy acknowledgement")
        } catch BoardTransfer.Problem.privacy {}
        precondition(changed == boards)
        try changed.update(destinationID) { $0.secret = true }
        let stale = changed
        do {
            try move.apply(to: &changed, privacyAccepted: true)
            preconditionFailure("A reviewed board changed")
        } catch BoardTransfer.Problem.stale {}
        precondition(changed == stale)

        let timestamp = Date(timeIntervalSince1970: 123456)
        changed = boards
        try copy.apply(to: &changed, privacyAccepted: true, now: timestamp)
        precondition(changed.board(sourceID) == from)
        precondition(changed.board(destinationID)?.placement(shared.id) == shared)
        precondition(changed.board(destinationID)?.cover == to.cover)
        precondition(changed.boards[0].items.prefix(3).map(\.id) == from.items.prefix(3).map(\.id))
        precondition(changed.boards[0].items.prefix(3).allSatisfy { $0.date == timestamp && $0.section == nil })
        let duplicate = try BoardTransfer(.copy, from: from, to: changed.boards[0], selected: selection)
        let before = changed
        try duplicate.apply(to: &changed, privacyAccepted: false)
        precondition(changed == before && duplicate.changed == 0 && !duplicate.needsReview)

        let regroup = try BoardTransfer(.move, from: from, to: from, section: zone, selected: selection)
        precondition(!regroup.needsReview && regroup.changed == 3 && regroup.unchanged == 1)
        try regroup.apply(to: &changed, privacyAccepted: false)
        let filed = changed.boards[1]
        precondition(filed.items.allSatisfy { $0.section == zone } && filed.cover == from.cover)
        precondition(filed.items.map(\.id) == from.items.map(\.id) && filed.items.map(\.date) == from.items.map(\.date))
        let clear = try BoardTransfer(.move, from: filed, to: filed, selected: selection)
        try clear.apply(to: &changed, privacyAccepted: false)
        precondition(changed.boards[1].items.allSatisfy { $0.section == nil })

        // Transfer and undo each produce one recoverable snapshot. A failed
        // disk write cannot change the current state or consume its undo.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("boards.plist")
        let blocked = file.appendingPathComponent("inside-a-file.plist")
        var archive = saved
        archive.collections = boards
        try archive.write(file)
        func write(_ target: URL) throws -> DiscoveryArchive {
            try archive.savingBoards(move.message, to: target, shelf: shelf) {
                try move.apply(to: &$0, privacyAccepted: true, now: timestamp)
            }
        }
        precondition((try? write(blocked)) == nil)
        let original = try DiscoveryArchive.load(file, shelf: shelf)
        precondition(original == archive && original.undoBoards == nil)
        let committed = try write(file)
        let reopened = try DiscoveryArchive.load(file, shelf: shelf)
        precondition(committed == reopened && reopened.undoBoards == boards && reopened.undoTitle == move.message)
        precondition(reopened.collections.boards[1].items.isEmpty && reopened.collections.boards[1].cover == nil)
        precondition(reopened.collections.boards[0].items.count == 8)
        precondition(reopened.collections.boards[0].placement(shared.id) == shared)
        precondition(reopened.collections.savedIDs == boards.savedIDs)
        precondition((try? reopened.undoingBoards(to: blocked, shelf: shelf)) == nil)
        let intact = try DiscoveryArchive.load(file, shelf: shelf)
        precondition(intact == reopened)
        let undone = try intact.undoingBoards(to: file, shelf: shelf)
        let restored = try DiscoveryArchive.load(file, shelf: shelf)
        precondition(undone == original && restored == original)
        let invalid = try? restored.savingBoards("Unknown", to: file, shelf: shelf) {
            try $0.place("missing", in: destinationID)
        }
        precondition(invalid == nil)
        let last = try DiscoveryArchive.load(file, shelf: shelf)
        precondition(last == original)
        try combinations()
        print("Passed 1,984 bulk transfers, section order, duplicate covers, privacy review, failed writes and durable undo")
    }

    private static func combinations() throws {
        let ids = ["a", "b", "c", "d", "e"]
        for mask in 0..<32 {
            let present = ids.indices.filter { (mask & (1 << $0)) != 0 }.map { ids[$0] }
            var boards = IdeaBoards()
            _ = try boards.create("One", secret: false, initial: ids)
            _ = try boards.create("Two", secret: true, initial: present)
            let destination = boards.boards[0]
            let source = boards.boards[1]
            for bits in 1..<32 {
                let selected = Set(ids.indices.filter { (bits & (1 << $0)) != 0 }.map { ids[$0] })
                for kind in [BoardTransfer.Kind.move, .copy] {
                    let request = try BoardTransfer(kind, from: source, to: destination, selected: selected)
                    var result = boards
                    try request.apply(to: &result, privacyAccepted: false)
                    let added = ids.filter { selected.contains($0) && !present.contains($0) }
                    let retained = ids.filter { kind == .copy || !selected.contains($0) }
                    precondition(result.boards[0].items.map(\.id) == added + present)
                    precondition(result.boards[1].items.map(\.id) == retained)
                    precondition(result.boards[0].items.count == request.destinationCount)
                    precondition(result.boards[1].items.count == request.sourceCount)
                    precondition(result.valid(allowed: Set(ids)) && result.savedIDs == Set(ids))
                }
            }
        }
    }
}
