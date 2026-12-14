import Foundation

enum QuickDraftChecks {
    static func run() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let archive = MuseArchive(folder: root)
        let workspace = MuseWorkspace.fieldNotes
        var history = MuseHistory(workspace)
        let board = try requiredValue(workspace.cards.values.first(where: { $0.title == "Beaks & seeds" })?.id)
        let date = Date(timeIntervalSinceReferenceDate: 789_013_579)
        let bytes = try requiredValue(Data(base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="))
        let photo = MuseDelivery(kind: .image, name: "Water.png", type: "public.png", bytes: bytes)
        var draft = QuickDraft()

        func refused(_ value: QuickDraft) {
            let before = history.workspace
            do {
                try archive.send(value, history: &history, now: date)
                preconditionFailure("Invalid draft unexpectedly reached the workspace")
            } catch { precondition(history.workspace == before) }
        }
        draft.text = "  \n "
        precondition(!draft.hasContent)
        refused(draft)
        draft.image = MuseDelivery(kind: .image, name: "Broken.png", bytes: Data())
        refused(draft)
        draft.image = MuseDelivery(kind: .file, name: "Wrong type", bytes: bytes)
        refused(draft)
        draft.image = photo
        draft.text = "  An incoming tide\n"
        draft.board = UUID()
        refused(draft)
        draft.board = board
        let asset = archive.file(for: photo.id)
        let index = root.appendingPathComponent("Muse.plist")
        try fm.createDirectory(at: index, withIntermediateDirectories: true)
        refused(draft)
        precondition(!fm.fileExists(atPath: asset.path) && !history.canUndo)
        try fm.removeItem(at: index)

        let prior = Data("Separate entry".utf8)
        try prior.write(to: asset)
        refused(draft)
        let stillThere = try Data(contentsOf: asset)
        precondition(stillThere == prior)
        try fm.removeItem(at: asset)

        let sent = try archive.send(draft, history: &history, now: date)
        precondition(sent.kind == .image && sent.capturedAt == date)
        precondition(sent.title == "An incoming tide" && sent.text == sent.title)
        precondition(sent.asset == photo.id && sent.type == "public.png")
        refused(draft)
        let restored = try archive.load()
        precondition(restored == history.workspace && restored.cards[sent.id] == sent)
        precondition(restored.outbox == workspace.outbox + [sent.id])
        precondition(restored.inbox == workspace.inbox)
        precondition(restored.boards[board]?.placements.filter({ $0.card == sent.id }).count == 1)
        let retained = try Data(contentsOf: asset)
        precondition(retained == bytes)
        history.undo()
        precondition(history.workspace == workspace)
        history.redo()
        precondition(history.workspace == restored)
        var plain = QuickDraft()
        plain.text = "Meet at the pier"
        let card = try archive.send(plain, history: &history, now: date)
        precondition(card.kind == .text && card.text == plain.text && card.capturedAt == date)
        precondition(history.workspace.inbox == workspace.inbox + [card.id])
        refused(plain)
        var link = QuickDraft()
        link.text = "https://example.org/study"
        let url = try archive.send(link, history: &history, now: date)
        precondition(url.kind == .link && url.title == "example.org")
        var imageOnly = QuickDraft()
        imageOnly.image = MuseDelivery(kind: .image, name: "Single pixel", type: "public.png", bytes: bytes)
        let image = try archive.send(imageOnly, history: &history, now: date)
        precondition(image.title == "Single pixel" && image.text.isEmpty)
        let latest = try archive.load()
        precondition(latest == history.workspace)
        precondition(latest.outbox == restored.outbox + [card.id, url.id, image.id])
        let received = MuseCard(delivery: photo)
        precondition(received.capturedAt == photo.created)
        precondition(workspace.cards.values.allSatisfy { $0.capturedAt == nil })
        print("Verified image, note and link destinations, timestamps, canceled input, single delivery, retry and rollback")
    }

    private static func requiredValue<T>(_ value: T?) throws -> T {
        guard let value else { throw CocoaError(.fileReadCorruptFile) }
        return value
    }
}
