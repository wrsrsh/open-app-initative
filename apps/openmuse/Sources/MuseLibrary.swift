import SwiftUI
import UniformTypeIdentifiers
import PDFKit
import ImageIO

enum MuseSheet: Hashable, Identifiable {
    case capture, text(UUID?), title(UUID?), search, inbox, settings, export, record(Bool)
    case scan(ScanMode), reader(UUID), transfer(UUID), comment(UUID), shelf, links
    var id: Self { self }
}

enum ScanMode: String, Hashable { case photo, document, code, text }
enum MusePage { case outbox, board }
enum BoardTool { case pan, pen, highlight, erase, connection }

@MainActor @Observable
final class MuseLibrary {
    private(set) var history: MuseHistory
    let archive: MuseArchive
    private let queue: MuseShareQueue?
    private var canSave = true
    var page: MusePage
    var sheet: MuseSheet?
    var path: [UUID]
    var notice: String?
    var tool: BoardTool = .pan
    var inkColor = "violet"
    var penWidth = 3.0
    var anchor: UUID?
    var focus: UUID?
    var selected: UUID?
    var fitRequest = 0
    var wantsPhoto = false
    var wantsFile = false
    var lastCenter: CGPoint?
    var composing = false
    var thought = QuickDraft()
    var workspace: MuseWorkspace { history.workspace }
    var boardID: UUID { path.last ?? workspace.root }
    var board: MuseBoard { workspace.boards[boardID] ?? MuseBoard(id:boardID) }
    var displayTitle: String { workspace.cards[boardID]?.title ?? "Board" }

    init() {
        let args = ProcessInfo.processInfo.arguments
        let testing = args.contains("-checkpoints")
        let folder = URL.applicationSupportDirectory.appendingPathComponent(testing ? "Muse-Checkpoints" : "Muse")
        let storage = MuseArchive(folder:folder)
        archive = storage
        queue = testing ? MuseShareQueue(folder:folder.appendingPathComponent("Incoming")) : .shared
        if testing && args.contains("-fresh") { try? FileManager.default.removeItem(at:folder) }
        let data: MuseWorkspace
        var failure: String?
        do {
            data = try storage.load()
            try? storage.cleanAssets(data)
        } catch {
            data = MuseWorkspace()
            failure = "Your workspace couldn’t be read. Its files have been preserved. \(error.localizedDescription)"
        }
        history = MuseHistory(data)
        path = data.path(to:data.lastBoard ?? data.root)
        page = UIDevice.current.userInterfaceIdiom == .pad ? .board : .outbox
        if testing && args.contains("-fresh") { UserDefaults.standard.removeObject(forKey:"MuseCaptureOrder-Test") }
        if testing && args.contains("-outbox") { page = .outbox }
        if let failure { canSave = false; notice = failure }
    }

    func receive() {
        guard let queue, canSave else { return }
        do { try archive.importQueued(queue,history:&history) }
        catch { notice = "Couldn’t open a shared item. \(error.localizedDescription)" }
    }

    private func persist() {
        guard canSave else { notice = "Saving is unavailable. Your original workspace is intact."; return }
        do { try archive.save(workspace) }
        catch { notice = "Couldn’t save your change. \(error.localizedDescription)" }
    }

    func edit(_ mutate: (inout MuseWorkspace) -> Void) {
        history.edit(mutate)
        persist()
    }

    func editBoard(_ mutate: (inout MuseBoard) -> Void) {
        let id = boardID
        edit { data in
            guard var board = data.boards[id] else { return }
            mutate(&board)
            data.boards[id] = board
        }
    }

    func undo() { history.undo(); repairPath(); persist() }
    func redo() { history.redo(); repairPath(); persist() }

    private func repairPath() {
        let prior = boardID
        while let end = path.last, workspace.boards[end] == nil { path.removeLast() }
        if path.isEmpty { path = [workspace.root] }
        if prior != boardID { fitRequest += 1 }
        history.navigate(to: boardID)
        selected = nil
        anchor = nil
    }

    func openBoard(_ id: UUID, linked: Bool = false) {
        guard workspace.boards[id] != nil else { return }
        if linked && !path.contains(id) { path.append(id) }
        else { path = workspace.path(to:id) }
        page = .board
        sheet = nil
        resetView()
    }

    func back() {
        if path.count > 1 { path.removeLast(); resetView() }
        else { page = .outbox }
    }

    func crumb(_ index: Int) {
        path = Array(path.prefix(index+1))
        resetView()
    }

    func remember(_ position: BoardPosition) {
        lastCenter = position.center
        if history.remember(position, on: boardID) { persist() }
    }

    func fitBoard() {
        if history.remember(nil, on: boardID) { persist() }
        fitRequest += 1
    }

    private func resetView() {
        fitRequest += 1
        history.navigate(to:boardID)
        persist()
        anchor = nil
        selected = nil
        focus = nil
        lastCenter = nil
        tool = .pan
    }

    func copyCurrentBoard() {
        let source = boardID
        let destination = path.dropLast().last ?? workspace.root
        var copy: UUID?
        edit { copy = $0.duplicateBoard(source, on: destination) }
        guard let copy, workspace.boards[copy] != nil else {
            notice = "This board couldn’t be copied. The original is unchanged."
            return
        }
        openBoard(copy)
    }

    /// Reveal a placement first so dismissing an editor returns to the card
    /// that matched, even when the search began several boards away.
    func reveal(_ location: CardLocation, card: UUID, open: Bool) {
        guard workspace.boards[location.board]?.placements.contains(where: {
            $0.id == location.id && $0.card == card
        }) == true else {
            notice = "This location no longer exists."
            sheet = nil
            return
        }
        openBoard(location.board)
        selected = location.id
        focus = location.id
        if open { openCard(card, spot: location.id) }
    }

    func openCard(_ id: UUID, spot: UUID? = nil) {
        guard let card = workspace.cards[id] else { return }
        if tool == .connection, let spot {
            if let anchor {
                editBoard { $0.connect(anchor,spot) }
                self.anchor = nil
                tool = .pan
            } else { anchor = spot }
            return
        }
        if card.kind == .board { openBoard(id,linked:spot != nil) }
        else if card.kind == .text { sheet = .text(id) }
        else { sheet = .reader(id) }
    }

    func add(_ card: MuseCard) {
        let dest = page, parent = boardID, center = lastCenter
        var newSpot: UUID?
        edit { data in
            let id = data.store(card,capture:dest == .outbox)
            if dest == .board { newSpot = data.place(id,on:parent,center:center) }
        }
        if let newSpot { focus = newSpot; selected = newSpot }
        sheet = nil
        tool = .pan
    }

    func submitText(_ text: String, to id: UUID? = nil, tone: PaperTone = .paper) {
        let value = text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        if let id {
            edit {
                $0.cards[id]?.text = value
                $0.cards[id]?.title = String(value.prefix(51))
                $0.cards[id]?.tone = tone
            }
            sheet = nil
        } else {
            var card = MuseCard(thought: value)
            card.tone = tone
            if page == .outbox { card.capturedAt = Date() }
            add(card)
        }
        composing = false
    }

    func sendThought() {
        guard canSave else {
            notice = "Saving is unavailable. Your draft is still open."
            return
        }
        do {
            try archive.send(thought, history: &history)
            thought = QuickDraft()
            composing = false
        } catch { notice = error.localizedDescription }
    }

    func accept(_ delivery: MuseDelivery) {
        do {
            try archive.saveBytes(delivery)
            add(MuseCard(delivery:delivery))
        } catch { notice = "The attachment couldn’t be saved. \(error.localizedDescription)" }
    }

    func acceptFile(_ url: URL) throws {
        guard canSave else { throw CocoaError(.fileWriteNoPermission) }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let data = try MuseDocument.contents(of: url)
        let metadata = try url.resourceValues(forKeys: [.contentTypeKey])
        let type = metadata.contentType ?? UTType(filenameExtension: url.pathExtension) ?? .data
        if type.conforms(to: .plainText), let text = String(data: data, encoding: .utf8) {
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw CocoaError(.fileReadCorruptFile)
            }
            submitText(text)
            return
        }
        let kind: MuseDelivery.Kind
        if type.conforms(to: .image) {
            guard CGImageSourceCreateWithData(data as CFData, nil) != nil else {
                throw CocoaError(.fileReadCorruptFile)
            }
            kind = .image
        } else if type.conforms(to: .pdf) {
            guard let document = PDFDocument(data: data), document.pageCount > 0, !document.isLocked else {
                throw CocoaError(.fileReadCorruptFile)
            }
            kind = .pdf
        } else if type.conforms(to: .audio) {
            kind = .audio
        } else {
            kind = .file
        }
        let item = MuseDelivery(kind: kind, name: url.lastPathComponent, type: type.identifier, bytes: data)
        try archive.saveBytes(item)
        add(MuseCard(delivery: item))
    }

    func bytes(_ card: MuseCard) -> Data? {
        guard let ref = card.asset else { return nil }
        return try? Data(contentsOf:archive.file(for:ref),options:.mappedIfSafe)
    }

    func remove(_ spot: UUID, toInbox: Bool = false) {
        let id = boardID
        edit { $0.detach(spot,from:id,toInbox:toInbox) }
        if selected == spot { selected = nil }
        if anchor == spot { anchor = nil }
    }

    func link(_ id: UUID, to destination: UUID, moveSpot: UUID? = nil, fromInbox: Bool = false) {
        let current = boardID
        guard workspace.canPlace(id,on:destination) else { notice = "A board can’t be nested inside itself."; return }
        var spot: UUID?
        edit {
            spot = $0.place(id,on:destination,fromInbox:fromInbox)
            if let moveSpot, spot != nil { $0.detach(moveSpot,from:current,toInbox:false) }
        }
        sheet = nil
        if page != .board || current != destination { openBoard(destination) }
        focus = spot
        selected = spot
    }

    func toggleTool(_ value: BoardTool) {
        tool = tool == value ? .pan : value
        anchor = nil
        selected = nil
    }
}

extension Color {
    static let musePurple = Color(red:0.40,green:0.20,blue:0.69)
    static let museLilac = Color(red:0.73,green:0.59,blue:1)
    static func museAccent(_ dark: Bool) -> Color { dark ? .museLilac : .musePurple }
    static func museCanvas(_ dark: Bool) -> Color {
        dark ? Color(red:0.128,green:0.121,blue:0.138) : Color(red:0.887,green:0.878,blue:0.866)
    }
    static func museCard(_ dark: Bool, _ tone: PaperTone) -> Color {
        switch tone {
        case .paper: dark ? Color(white:0.20) : Color(red:0.944,green:0.941,blue:0.93)
        case .lemon: dark ? Color(red:0.31,green:0.25,blue:0.10) : Color(red:1,green:0.941,blue:0.69)
        case .rose: dark ? Color(red:0.37,green:0.17,blue:0.22) : Color(red:1,green:0.82,blue:0.82)
        case .mint: dark ? Color(red:0.11,green:0.28,blue:0.24) : Color(red:0.81,green:0.937,blue:0.838)
        case .periwinkle: dark ? Color(red:0.19,green:0.20,blue:0.39) : Color(red:0.833,green:0.863,blue:1)
        }
    }
    static func ink(_ name: String) -> Color {
        switch name {
        case "mint": .green
        case "forest": Color(red:0.16,green:0.52,blue:0.27)
        case "lemon": .yellow
        case "brick": .red
        case "blue": .blue
        case "graphite": .primary
        default: .musePurple
        }
    }
}
