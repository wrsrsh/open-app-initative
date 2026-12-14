import Foundation

/// A note and its optional photo are one delivery. Keep one identity for
/// retries until the durable write succeeds or the author discards the draft.
struct QuickDraft {
    private let id = UUID()
    var text = ""
    var image: MuseDelivery?
    var board: UUID?

    var note: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var hasContent: Bool { !note.isEmpty || image != nil }

    func card(at date: Date) throws -> MuseCard {
        var item: MuseCard
        if let image {
            guard image.kind == .image, let data = image.bytes, !data.isEmpty else {
                throw CocoaError(.fileReadCorruptFile)
            }
            guard data.count <= 64_000_000 else { throw CocoaError(.fileReadTooLarge) }
            item = MuseCard(delivery: image)
            item.text = note
            if !note.isEmpty { item.title = String(note.prefix(51)) }
        } else {
            guard !note.isEmpty else { throw CaptureError.empty }
            item = MuseCard(thought: note)
            item.id = id
        }
        item.capturedAt = date
        return item
    }

    enum CaptureError: LocalizedError {
        case empty, alreadySent, unavailableBoard
        var errorDescription: String? {
            switch self {
            case .empty: "Write a note or attach a photo first."
            case .alreadySent: "This entry is already in your workspace."
            case .unavailableBoard: "That board is unavailable. Choose another board or your inbox."
            }
        }
    }
}

extension MuseCard {
    init(thought: String) {
        let url = URL(string: thought)
        let web = ["http", "https"].contains(url?.scheme?.lowercased() ?? "") &&
            url?.host != nil && !thought.contains(where: \.isWhitespace)
        let title = web ? url?.host ?? String(thought.prefix(51)) : String(thought.prefix(51))
        self.init(web ? .link : .text, title, text: thought)
    }
}

extension MuseArchive {
    /// Keep history, the outbox and the destination in sync. A failure to
    /// commit the index leaves the draft available for a retry. Never replace
    /// an asset that could still belong to a previous undo snapshot.
    @discardableResult
    func send(_ draft: QuickDraft, history: inout MuseHistory, now: Date = Date()) throws -> MuseCard {
        let item = try draft.card(at: now)
        guard history.workspace.cards[item.id] == nil else { throw QuickDraft.CaptureError.alreadySent }
        if let board = draft.board, history.workspace.boards[board] == nil {
            throw QuickDraft.CaptureError.unavailableBoard
        }
        var next = history
        next.edit { data in
            data.store(item, capture: true)
            if let board = draft.board { data.place(item.id, on: board, fromInbox: true) }
        }
        guard next.workspace.cards[item.id] == item else { throw CocoaError(.fileWriteUnknown) }
        if let board = draft.board {
            guard next.workspace.boards[board]?.placements.contains(where: { $0.card == item.id }) == true else {
                throw QuickDraft.CaptureError.unavailableBoard
            }
        }

        var stagedFile: URL?
        if let image = draft.image {
            let url = file(for: image.id)
            guard !FileManager.default.fileExists(atPath: url.path) else {
                throw QuickDraft.CaptureError.alreadySent
            }
            try saveBytes(image)
            stagedFile = url
        }
        do {
            try save(next.workspace)
            history = next
            return item
        } catch {
            if let stagedFile { try? FileManager.default.removeItem(at: stagedFile) }
            throw error
        }
    }
}
