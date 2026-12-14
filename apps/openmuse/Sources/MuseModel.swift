import Foundation

enum MuseKind: String, Codable {
    case text, link, board, image, pdf, audio, file, plate, fieldPaper, measurements
}

enum PaperTone: String, Codable, CaseIterable {
    case paper, lemon, rose, mint, periwinkle
}

struct MuseCard: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: MuseKind
    var title: String
    var text = ""
    var asset: UUID?
    var type: String?
    var tone = PaperTone.paper
    var excerptSource: UUID?
    var page: Int?
    var comments: [String] = []
    var capturedAt: Date?

    init(_ kind: MuseKind, _ title: String, text: String = "", tone: PaperTone = .paper) {
        self.kind = kind
        self.title = title
        self.text = text
        self.tone = tone
    }

    init(delivery: MuseDelivery) {
        id = delivery.id
        kind = MuseKind(rawValue:delivery.kind.rawValue) ?? .file
        title = delivery.name
        text = delivery.text
        if delivery.bytes != nil { asset = delivery.id }
        type = delivery.type
        capturedAt = delivery.created
    }

    var preferred: CGSize {
        switch kind {
        case .link: CGSize(width:276,height:88)
        case .text: CGSize(width:272,height:min(330,100+Double(text.count/27)*20))
        case .board: CGSize(width:300,height:207)
        case .audio, .file: CGSize(width:264,height:91)
        case .plate: CGSize(width:329,height:252)
        case .fieldPaper, .pdf: CGSize(width:255,height:333)
        case .measurements: CGSize(width:341,height:239)
        case .image: CGSize(width:315,height:238)
        }
    }
}

struct Placement: Codable, Identifiable, Equatable {
    var id = UUID()
    var card: UUID
    var frame: CGRect
}

struct BoardInk: Identifiable, Codable, Equatable {
    var id = UUID()
    var color: String
    var width: Double
    var points: [CGPoint]
    var highlight = false

    func near(_ point: CGPoint, radius: Double) -> Bool {
        if points.contains(where:{ hypot($0.x-point.x,$0.y-point.y) <= radius }) { return true }
        for (a,b) in zip(points,points.dropFirst()) {
            let dx = b.x-a.x, dy = b.y-a.y
            let d2 = dx*dx+dy*dy
            guard d2 > 0 else { continue }
            let u = min(1,max(0,((point.x-a.x)*dx+(point.y-a.y)*dy)/d2))
            if hypot(point.x-(a.x+u*dx),point.y-(a.y+u*dy)) < radius { return true }
        }
        return false
    }
}

struct Connection: Codable, Identifiable, Equatable {
    var id = UUID()
    var from: UUID
    var to: UUID
}

struct MuseBoard: Identifiable, Codable, Equatable {
    var id: UUID
    var placements: [Placement] = []
    var ink: [BoardInk] = []
    var connections: [Connection] = []
    var position: BoardPosition?

    var bounds: CGRect {
        var box = CGRect.null
        for spot in placements { box = box.union(spot.frame.insetBy(dx:-9,dy:-25)) }
        for mark in ink {
            for point in mark.points {
                box = box.union(CGRect(x:point.x-8,y:point.y-8,width:16,height:16))
            }
        }
        return box.isNull ? CGRect(x:0,y:0,width:800,height:620) : box
    }

    func nextFrame(for size: CGSize, near origin: CGPoint? = nil) -> CGRect {
        let center = origin ?? CGPoint(x:bounds.midX,y:bounds.midY)
        let start = CGPoint(x:center.x-size.width/2,y:center.y-size.height/2)
        var test = CGRect(origin:start,size:size)
        for index in 0..<60 {
            if !placements.contains(where: { $0.frame.insetBy(dx:-10,dy:-28).intersects(test) }) { return test }
            let angle = Double(index)*2.39996
            let r = sqrt(Double(index+1))*92
            test.origin = CGPoint(x:start.x+cos(angle)*r,y:start.y+sin(angle)*r)
        }
        return CGRect(x:bounds.maxX+25,y:bounds.minY,width:size.width,height:size.height)
    }

    mutating func connect(_ start: UUID, _ end: UUID) {
        guard start != end, placements.contains(where:{ $0.id == start }),
              placements.contains(where:{ $0.id == end }) else { return }
        if let index = connections.firstIndex(where:{ $0.from == start && $0.to == end }) {
            connections.remove(at:index)
        } else { connections.append(Connection(from:start,to:end)) }
    }

    mutating func removeSpot(_ id: UUID) {
        placements.removeAll { $0.id == id }
        connections.removeAll { $0.from == id || $0.to == id }
    }

    mutating func adjust(_ id: UUID, frame: CGRect, bringForward: Bool = true) {
        guard let row = placements.firstIndex(where: { $0.id == id }) else { return }
        var spot = placements.remove(at:row)
        spot.frame = CGRect(x:frame.minX,y:frame.minY,width:min(1800,max(92,frame.width)),
                            height:min(1800,max(52,frame.height)))
        placements.insert(spot,at:bringForward ? placements.count : row)
    }
}

/// Placements have their own identities. Two placements can point at a single card,
/// including a board, without duplicating the underlying document.
struct MuseWorkspace: Codable, Equatable {
    var root: UUID
    var cards: [UUID:MuseCard]
    var boards: [UUID:MuseBoard]
    var inbox: [UUID] = []
    var outbox: [UUID] = []
    var dark = false
    var snap = true
    var drawGrid = false
    var lastBoard: UUID?

    init(title: String = "Home") {
        let home = MuseCard(.board,title)
        root = home.id
        cards = [home.id:home]
        boards = [home.id:MuseBoard(id:home.id)]
    }

    @discardableResult
    mutating func store(_ card: MuseCard, capture: Bool = false) -> UUID {
        if cards[card.id] == nil {
            cards[card.id] = card
            if card.kind == .board { boards[card.id] = MuseBoard(id:card.id) }
            if capture { inbox.append(card.id); outbox.append(card.id) }
        }
        return card.id
    }

    func canPlace(_ id: UUID, on parent: UUID) -> Bool {
        guard cards[id] != nil, boards[parent] != nil, id != root, parent != id else { return false }
        guard boards[id] != nil else { return true }
        var pending = [id], visited = Set<UUID>()
        while let check = pending.popLast() {
            if !visited.insert(check).inserted { continue }
            if check == parent { return false }
            if let board = boards[check] {
                pending += board.placements.compactMap { boards[$0.card] == nil ? nil : $0.card }
            }
        }
        return true
    }

    @discardableResult
    mutating func place(_ card: UUID, on parent: UUID, frame: CGRect? = nil, center: CGPoint? = nil,
                        fromInbox: Bool = false) -> UUID? {
        guard canPlace(card,on:parent), let item = cards[card], var board = boards[parent] else { return nil }
        let rect = frame ?? board.nextFrame(for:item.preferred,near:center)
        let spot = Placement(card:card,frame:rect)
        board.placements.append(spot)
        boards[parent] = board
        if fromInbox { inbox.removeAll { $0 == card } }
        return spot.id
    }

    mutating func detach(_ spot: UUID, from board: UUID, toInbox: Bool) {
        guard let record = boards[board]?.placements.first(where:{ $0.id == spot }) else { return }
        boards[board]?.removeSpot(spot)
        if toInbox && !inbox.contains(record.card) { inbox.append(record.card) }
        discardUnreferenced()
    }

    mutating func discardUnreferenced() {
        var used = Set(inbox + outbox + [root])
        var pending = Array(used)
        while let current = pending.popLast() {
            var children = boards[current]?.placements.map(\.card) ?? []
            if let source = cards[current]?.excerptSource { children.append(source) }
            for child in children where used.insert(child).inserted { pending.append(child) }
        }
        cards = cards.filter { used.contains($0.key) }
        boards = boards.filter { used.contains($0.key) }
        if let lastBoard, boards[lastBoard] == nil { self.lastBoard = nil }
    }

    func path(to board: UUID) -> [UUID] {
        var queue = [[root]]
        var seen = Set<UUID>()
        while !queue.isEmpty {
            let steps = queue.removeFirst()
            guard let id = steps.last, seen.insert(id).inserted else { continue }
            if id == board { return steps }
            for spot in boards[id]?.placements ?? [] where boards[spot.card] != nil {
                queue.append(steps+[spot.card])
            }
        }
        return board == root || boards[board] == nil ? [root] : [root,board]
    }

    func search(_ term: String) -> [MuseCard] {
        let needle = term.trimmingCharacters(in:.whitespacesAndNewlines)
        return cards.values.filter { card in
            needle.isEmpty || ([card.title,card.text]+card.comments).joined(separator:" ").localizedCaseInsensitiveContains(needle)
        }.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    var valid: Bool {
        guard cards[root]?.kind == .board, boards[root] != nil,
              (outbox+inbox).allSatisfy({ cards[$0] != nil }) else { return false }
        for (id, card) in cards {
            guard card.id == id, (card.kind == .board) == (boards[id] != nil) else { return false }
            if let source = card.excerptSource, cards[source] == nil { return false }
        }
        for (id,board) in boards {
            guard board.id == id, cards[id]?.kind == .board, board.position?.valid != false else { return false }
            let ids = Set(board.placements.map(\.id))
            guard ids.count == board.placements.count,
                  Set(board.connections.map(\.id)).count == board.connections.count,
                  Set(board.ink.map(\.id)).count == board.ink.count else { return false }
            for stroke in board.ink {
                guard stroke.width.isFinite, stroke.width > 0,
                      stroke.points.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return false }
            }
            for spot in board.placements where !canPlace(spot.card,on:id) || !spot.frame.isFiniteAndVisible { return false }
            for link in board.connections where link.to == link.from || !ids.contains(link.to) || !ids.contains(link.from) { return false }
        }
        return true
    }
}

private extension CGRect {
    var isFiniteAndVisible: Bool {
        !isNull && !isInfinite && origin.x.isFinite && origin.y.isFinite &&
            maxX.isFinite && maxY.isFinite && size.width > 0 && size.height > 0
    }
}

struct MuseHistory {
    private(set) var workspace: MuseWorkspace
    private var previous: [MuseWorkspace] = []
    private var next: [MuseWorkspace] = []
    var canUndo: Bool { !previous.isEmpty }
    var canRedo: Bool { !next.isEmpty }

    init(_ value: MuseWorkspace) { workspace = value }

    mutating func edit(_ update: (inout MuseWorkspace) -> Void) {
        var proposed = workspace
        update(&proposed)
        guard proposed != workspace && proposed.valid else { return }
        previous.append(workspace)
        if previous.count > 45 { previous.removeFirst() }
        next.removeAll()
        workspace = proposed
    }

    mutating func undo() {
        guard let before = previous.popLast() else { return }
        next.append(workspace)
        workspace = before
    }

    mutating func redo() {
        guard let future = next.popLast() else { return }
        previous.append(workspace)
        workspace = future
    }

    /// Navigation should not add an undo entry. It must also survive a
    /// content undo or redo that leaves the board present.
    @discardableResult
    mutating func remember(_ value: BoardPosition?, on id: UUID) -> Bool {
        guard let board = workspace.boards[id], board.position != value,
              value?.valid != false else { return false }
        workspace.boards[id]?.position = value
        for i in previous.indices where previous[i].boards[id] != nil {
            previous[i].boards[id]?.position = value
        }
        for i in next.indices where next[i].boards[id] != nil {
            next[i].boards[id]?.position = value
        }
        return true
    }

    mutating func navigate(to id: UUID) {
        guard workspace.boards[id] != nil else { return }
        workspace.lastBoard = id
    }

    /// A received share is external input. Never let Undo discard that delivery.
    mutating func receive(_ card: MuseCard) {
        guard workspace.cards[card.id] == nil else { return }
        workspace.store(card,capture:true)
        for i in previous.indices { previous[i].store(card,capture:true) }
        for i in next.indices { next[i].store(card,capture:true) }
    }
}

struct MuseArchive {
    let folder: URL
    private var index: URL { folder.appendingPathComponent("Muse.plist") }

    func load() throws -> MuseWorkspace {
        guard FileManager.default.fileExists(atPath:index.path) else { return .fieldNotes }
        let workspace = try PropertyListDecoder().decode(MuseWorkspace.self,from:Data(contentsOf:index))
        guard workspace.valid else { throw CocoaError(.fileReadCorruptFile) }
        return workspace
    }

    func save(_ workspace: MuseWorkspace) throws {
        guard workspace.valid else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(workspace).write(to:index,options:.atomic)
    }

    func file(for id: UUID) -> URL { folder.appendingPathComponent(id.uuidString+".asset") }

    func saveBytes(_ delivery: MuseDelivery) throws {
        guard let bytes = delivery.bytes else { return }
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        try bytes.write(to:file(for:delivery.id),options:.atomic)
    }

    func importQueued(_ queue: MuseShareQueue, history: inout MuseHistory) throws {
        for url in try queue.pending() {
            let delivery = try queue.read(url)
            try saveBytes(delivery)
            history.receive(MuseCard(delivery:delivery))
            try save(history.workspace)
            try queue.acknowledge(delivery.id)
        }
    }

    /// Purge detached bytes only after a successful reopen. Undo snapshots may
    /// still need the previous data while the original editing session is alive.
    func cleanAssets(_ workspace: MuseWorkspace) throws {
        guard FileManager.default.fileExists(atPath:index.path) else { return }
        let active = Set(workspace.cards.values.compactMap(\.asset))
        for url in try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:nil)
        where url.pathExtension == "asset" {
            if let id = UUID(uuidString:url.deletingPathExtension().lastPathComponent), !active.contains(id) {
                try FileManager.default.removeItem(at:url)
            }
        }
    }
}

extension MuseWorkspace {
    static var fieldNotes: MuseWorkspace {
        var data = MuseWorkspace(title:"Field notes")
        let root = data.root
        let plate = data.store(MuseCard(.plate,"Finches of the coast"),capture:true)
        let link = data.store(MuseCard(.link,"Evolution and natural selection • Biology 2e",
                                        text:"https://openstax.org/books/biology-2e/pages/18-1-understanding-evolution"),capture:true)
        let paper = data.store(MuseCard(.fieldPaper,"Field observations on beak shape"),capture:true)
        let source = data.store(MuseCard(.board,"Beaks & seeds"))
        let study = data.store(MuseCard(.board,"Research paper"))
        let measures = data.store(MuseCard(.measurements,"Measurements"))
        let intro = data.store(MuseCard(.text,"Morphology",text:"A beak is a tool. Look for differences in depth and curvature between birds feeding on hard seeds and birds probing for insects."))
        let question = data.store(MuseCard(.text,"Next visit",text:"Follow a single flock. How often does it change food sources?",tone:.lemon))
        let hypothesis = data.store(MuseCard(.text,"Field hypothesis",text:"The deeper beaks may be better at splitting large seeds. Compare diet with the sketches from the cove.",tone:.mint))

        func pin(_ card: UUID, on board: UUID, _ x: Double, _ y: Double, _ w: Double, _ h: Double) {
            data.place(card,on:board,frame:CGRect(x:x,y:y,width:w,height:h))
        }

        pin(source,on:root,36,65,290,173)
        pin(intro,on:root,359,16,346,222)
        pin(measures,on:root,54,281,543,386)
        pin(study,on:root,745,227,278,210)
        pin(question,on:root,709,502,286,153)
        pin(link,on:source,21,24,320,94)
        pin(paper,on:source,12,167,392,311)
        pin(plate,on:source,12,521,435,333)
        pin(hypothesis,on:source,466,52,350,207)
        pin(measures,on:source,477,307,444,313)
        pin(question,on:source,491,673,291,150)
        pin(paper,on:study,40,89,421,590)
        pin(intro,on:study,497,82,337,244)
        pin(plate,on:study,503,376,369,283)
        data.boards[root]?.ink = [
            BoardInk(color:"lemon",width:19,points:[CGPoint(x:409,y:80),CGPoint(x:561,y:78)],highlight:true),
            BoardInk(color:"mint",width:18,points:[CGPoint(x:77,y:420),CGPoint(x:545,y:420)],highlight:true)
        ]
        data.boards[source]?.ink = [
            BoardInk(color:"forest",width:3,points:[
                CGPoint(x:58,y:553),CGPoint(x:96,y:512),CGPoint(x:181,y:484),CGPoint(x:302,y:487),CGPoint(x:344,y:520)
            ]),
            BoardInk(color:"forest",width:3,points:[CGPoint(x:332,y:516),CGPoint(x:344,y:522),CGPoint(x:343,y:507)])
        ]
        return data
    }
}
