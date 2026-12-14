import Foundation

enum ImageShape: String, Codable, CaseIterable, Sendable {
    case paper = "Photo", circle = "Circle", round = "Rounded", arch = "Arch", torn = "Torn edge"
}

struct PaperPoint: Equatable, Codable, Sendable {
    var x: Double
    var y: Double
}

enum Scrap: Codable, Equatable, Sendable {
    case photo(String)
    case words(String)
    case line([PaperPoint])
}

struct Cutout: Identifiable, Equatable, Codable, Sendable {
    var id = UUID()
    var content: Scrap
    var shape = ImageShape.paper
    var color = 0x171717
    var x = 0.5
    var y = 0.5
    var width = 0.55
    var angle = 0.0

    var image: String? { if case .photo(let id) = content { id } else { nil } }
    mutating func adjust(x: Double, y: Double, width: Double, angle: Double) {
        guard x.isFinite,y.isFinite,width.isFinite,angle.isFinite else { return }
        self.x = min(0.98,max(0.02,x))
        self.y = min(0.98,max(0.02,y))
        self.width = min(2.5,max(0.13,width))
        self.angle = angle.truncatingRemainder(dividingBy:360)
    }

    func valid(allowed: Set<String>) -> Bool {
        guard x.isFinite,y.isFinite,(0...1).contains(x),(0...1).contains(y),
              (0.13...2.5).contains(width),angle.isFinite,(0...0xFFFFFF).contains(color) else { return false }
        switch content {
        case .photo(let id): return allowed.contains(id)
        case .words(let text): return !text.isEmpty && text.count <= 180
        case .line(let points):
            return (2...5000).contains(points.count) &&
                points.allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) }
        }
    }
}

struct ScrapbookPage: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var title = "Untitled collage"
    var pieces: [Cutout] = []
    var background = 0xFFFFFF
    var updated = Date()

    var images: [String] { pieces.compactMap(\.image) }

    func valid(allowed:Set<String>) -> Bool {
        (1...90).contains(title.count) && (0...0xFFFFFF).contains(background) &&
            Set(pieces.map(\.id)).count == pieces.count &&
            pieces.allSatisfy { $0.valid(allowed:allowed) }
    }

    mutating func insert(_ content: Scrap,color: Int = 0x191919) -> UUID {
        let left = pieces.count.isMultiple(of:2)
        var cutout = Cutout(content:content,color:color)
        switch content {
        case .photo:
            cutout.x = left ? 0.36 : 0.64
            cutout.y = 0.315 + Double(pieces.count%3)*0.16
            cutout.angle = left ? -8 : 9
        case .words:
            cutout.y = pieces.isEmpty ? 0.5 : 0.76
            cutout.width = 0.81
        case .line:
            cutout.width = 1
        }
        pieces.append(cutout)
        return cutout.id
    }

    func piece(_ id: UUID?) -> Cutout? {
        pieces.first { $0.id == id }
    }

    mutating func replace(_ piece: Cutout) {
        if let i = pieces.firstIndex(where:{ $0.id == piece.id }) { pieces[i] = piece }
    }

    mutating func move(_ id: UUID, by delta: Int) {
        guard let old = pieces.firstIndex(where:{ $0.id == id }) else { return }
        let next = min(pieces.count-1,max(0,old+delta))
        guard old != next else { return }
        let item = pieces.remove(at:old)
        pieces.insert(item,at:next)
    }

    mutating func copy(_ id: UUID) -> UUID? {
        guard var piece = piece(id) else { return nil }
        piece.id = UUID()
        piece.x = min(0.86,piece.x+0.065)
        piece.y = min(0.88,piece.y+0.045)
        pieces.append(piece)
        return piece.id
    }
}

struct PageHistory: Equatable, Sendable {
    private(set) var page: ScrapbookPage
    private var past: [ScrapbookPage] = []
    private var future: [ScrapbookPage] = []
    var selected: UUID?
    var focused: Cutout? { page.piece(selected) }
    var canUndo: Bool { !past.isEmpty }
    var canRedo: Bool { !future.isEmpty }

    init(_ page:ScrapbookPage = .init()) {
        self.page = page
    }

    mutating func change(_ action: (inout ScrapbookPage) -> Void) {
        let current = page
        action(&page)
        guard current != page else { return }
        past.append(current)
        if past.count > 60 { past.removeFirst() }
        future.removeAll()
        if focused == nil { selected = nil }
    }

    mutating func append(_ content:Scrap,color: Int = 0x171717) {
        var id: UUID?
        change { id = $0.insert(content,color:color) }
        selected = id
    }

    mutating func undo() {
        guard let last = past.popLast() else { return }
        future.append(page)
        page = last
        if focused == nil { selected = nil }
    }

    mutating func redo() {
        guard let next = future.popLast() else { return }
        past.append(page)
        page = next
        if focused == nil { selected = nil }
    }
}
