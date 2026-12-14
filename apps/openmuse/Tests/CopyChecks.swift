import Foundation

enum CopyChecks {
    static func run() throws {
        var work = MuseWorkspace(title: "Notebook")
        let home = work.root
        let board = work.store(MuseCard(.board, "Tide chart"))
        let child = work.store(MuseCard(.board, "Measurements"))
        let note = work.store(MuseCard(.text, "A", text: "Early morning"))
        let data = MuseDelivery(kind: .file, name: "Readings", bytes: Data([6,5,9]))
        let file = work.store(MuseCard(delivery: data), capture: true)
        var excerpt = MuseCard(.text, "High tide")
        excerpt.excerptSource = file
        let quote = work.store(excerpt)

        let boardSpot = work.place(board, on: home)!
        let nestedSpot = work.place(child, on: board)!
        let first = work.place(note, on: board)!
        let second = work.place(note, on: board)!
        work.boards[board]?.connect(first, second)
        work.boards[board]?.connect(first, nestedSpot)
        work.place(note, on: child)
        work.place(quote, on: child)
        work.place(file, on: child)
        let stroke = BoardInk(color: "violet", width: 4, points: [.zero, CGPoint(x: 42, y: 99)])
        work.boards[board]?.ink.append(stroke)
        precondition(work.valid)

        let region = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: region) }
        let archive = MuseArchive(folder: region)
        try archive.saveBytes(data)

        let before = work
        precondition(work.duplicateBoard(note, on: home) == nil)
        precondition(work.duplicateBoard(board, on: UUID()) == nil)
        precondition(work == before)

        var history = MuseHistory(work)
        var copyID: UUID?
        history.edit { copyID = $0.duplicateBoard(board, on: home) }
        let copy = copyID!
        precondition(history.workspace.valid && history.workspace.cards[copy]?.title == "Tide chart copy")
        precondition(history.workspace.inbox == [file] && history.workspace.outbox == [file])
        let snapshot = history.workspace
        history.undo()
        precondition(history.workspace == before)
        history.redo()
        precondition(history.workspace == snapshot)
        work = history.workspace

        let original = work.boards[board]!, duplicate = work.boards[copy]!
        let childCopy = duplicate.placements[0].card
        let noteCopy = duplicate.placements[1].card
        let quoteCopy = work.boards[childCopy]!.placements[1].card
        let fileCopy = work.boards[childCopy]!.placements[2].card
        precondition(childCopy != child && noteCopy != note && quoteCopy != quote && fileCopy != file)
        precondition(duplicate.placements[2].card == noteCopy)
        precondition(work.boards[childCopy]!.placements.first?.card == noteCopy)
        precondition(work.cards[quoteCopy]?.excerptSource == fileCopy && work.cards[fileCopy]?.asset == file)
        precondition(duplicate.placements.map(\.frame) == original.placements.map(\.frame))
        precondition(Set(duplicate.placements.map(\.id)).isDisjoint(with: original.placements.map(\.id)))
        precondition(duplicate.connections[0].from == duplicate.placements[1].id)
        precondition(duplicate.connections[0].to == duplicate.placements[2].id)
        precondition(duplicate.connections[1].to == duplicate.placements[0].id)
        precondition(duplicate.ink[0].id != stroke.id && duplicate.ink[0].points == stroke.points)

        work.cards[noteCopy]?.text = "After sunset"
        work.boards[copy]?.ink.removeAll()
        precondition(work.cards[note]?.text == "Early morning" && work.boards[board] == original)
        let secondCopy = work.duplicateBoard(board, on: home)!
        precondition(work.cards[secondCopy]?.title == "Tide chart copy 2")
        work.detach(boardSpot, from: home, toInbox: false)
        work.inbox = []
        work.outbox = []
        work.discardUnreferenced()
        precondition(work.cards[note] == nil && work.cards[file] == nil)
        precondition(work.cards[noteCopy]?.text == "After sunset")
        try archive.save(work)
        try archive.cleanAssets(work)
        let preserved = try Data(contentsOf: archive.file(for: data.id))
        precondition(preserved == data.bytes)
        let restored = try archive.load()
        precondition(restored == work)

        var malformed = work
        malformed.cards[noteCopy]?.id = UUID()
        try reject(malformed, archive: archive, expected: work)
        malformed = work
        malformed.boards[copy]?.placements[0].frame.origin.x = .nan
        try reject(malformed, archive: archive, expected: work)
        malformed = work
        malformed.boards[copy]?.connections[0].to = UUID()
        try reject(malformed, archive: archive, expected: work)
        malformed = work
        malformed.boards[copy]?.ink = [BoardInk(color: "blue", width: 3, points: [CGPoint(x: 0, y: CGFloat.infinity)])]
        try reject(malformed, archive: archive, expected: work)
        malformed = work
        malformed.boards[childCopy]?.placements.append(Placement(card: copy, frame: CGRect(x: 0, y: 0, width: 92, height: 50)))
        try reject(malformed, archive: archive, expected: work)
        precondition(work.duplicateBoard(home, on: home) != nil && work.valid)
        print("Checked deep board copies, link identities, retained files, independent edits and five rejected archives")
    }

    private static func reject(_ candidate: MuseWorkspace, archive: MuseArchive, expected: MuseWorkspace) throws {
        precondition(!candidate.valid)
        do {
            try archive.save(candidate)
            preconditionFailure("Malformed workspace replaced the saved data")
        } catch let error as CocoaError {
            precondition(error.code == .fileWriteUnknown)
        }
        let value = try archive.load()
        precondition(value == expected)
    }
}
