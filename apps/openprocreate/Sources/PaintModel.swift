import Foundation

struct Pigment: Codable, Hashable {
    var red: Double
    var green: Double
    var blue: Double

    init(_ hex: Int) {
        red = Double(hex >> 16 & 255) / 255
        green = Double(hex >> 8 & 255) / 255
        blue = Double(hex & 255) / 255
    }

    init?(hex text: String) {
        var digits = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if digits.hasPrefix("#") { digits.removeFirst() }
        guard digits.utf8.count == 3 || digits.utf8.count == 6,
              digits.utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) })
        else { return nil }
        if digits.utf8.count == 3 { digits = digits.map { String(repeating: $0, count: 2) }.joined() }
        guard let rgb = Int(digits, radix: 16) else { return nil }
        self.init(rgb)
    }

    init(hue: Double, saturation: Double, value: Double) {
        let h = (hue - floor(hue)) * 6
        let c = saturation * value
        let x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1))
        let m = value - c
        let components: (Double, Double, Double)
        switch Int(h) {
        case 0: components = (c, x, 0)
        case 1: components = (x, c, 0)
        case 2: components = (0, c, x)
        case 3: components = (0, x, c)
        case 4: components = (x, 0, c)
        default: components = (c, 0, x)
        }
        red = components.0 + m
        green = components.1 + m
        blue = components.2 + m
    }

    var hsv: (h: Double, s: Double, v: Double) {
        let value = max(red, green, blue)
        let c = value - min(red, green, blue)
        guard c > 0 else { return (0, 0, value) }
        var hue = (green - blue) / c
        if value != red {
            hue = value == green ? 2 + (blue - red) / c : 4 + (red - green) / c
        }
        return ((hue + 6).truncatingRemainder(dividingBy: 6) / 6, c / value, value)
    }

    var hex: String {
        [red, green, blue].map { String(format: "%02X", Int((min(1, max(0, $0)) * 255).rounded())) }.joined()
    }

    func blend(_ other: Pigment, by ratio: Double) -> Self {
        var result = self
        result.red += (other.red - red) * ratio
        result.green += (other.green - green) * ratio
        result.blue += (other.blue - blue) * ratio
        return result
    }
}

enum Nib: String, Codable, CaseIterable {
    case pencil = "Graphite"
    case studio = "Studio pen"
    case liner = "Fineliner"
    case script = "Brush script"
    case gouache = "Dry gouache"
    case wash = "Water wash"
    case spray = "Airbrush"
    case scatter = "Stardust"

    var family: String {
        switch self {
        case .pencil, .liner: "Sketching"
        case .studio, .script: "Inking"
        case .gouache, .wash: "Painting"
        case .spray, .scatter: "Spraypaints"
        }
    }
    var width: Double {
        switch self {
        case .pencil: 0.10
        case .liner: 0.055
        case .studio: 0.16
        case .script: 0.29
        case .gouache: 0.50
        case .wash, .spray: 0.65
        case .scatter: 0.40
        }
    }
}

enum PaintTool: String, Codable, CaseIterable { case brush, smudge, eraser, sample, drop, select, transform }
enum LayerBlend: String, Codable, CaseIterable { case normal, multiply, screen, overlay, darken, lighten, difference }

struct InkPoint: Codable, Equatable {
    var x: Double
    var y: Double
    var force: Double = 1

    func distance(_ other: InkPoint) -> Double { hypot(other.x - x, other.y - y) }

    func interpolated(_ next: InkPoint, _ t: Double) -> Self {
        Self(x: x + (next.x - x) * t, y: y + (next.y - y) * t, force: force + (next.force - force) * t)
    }
}

struct SwatchBook: Codable, Equatable {
    var color = Pigment(0x0C73E3)
    var nib = Nib.studio
    var width = Nib.studio.width
    var flow = 1.0
    var smoothing = 0.25
    var recent: [Pigment] = []
    var custom: [Pigment] = []
    var rightHandedRail = false
    var pencilOnly = false
    var showGrid = false
    // Optional entries keep earlier gallery archives readable.
    var threshold: Int?
    var activeTip: PaintTool?
    var setups: [String:BrushSetup]?
    var responses: [String: BrushDynamics]?
    var savedBrushes: [BrushPreset]?
    var lastColorTab: String?
    var harmonyScheme: String?

    mutating func keepColor(_ pigment: Pigment) {
        let code = pigment.hex
        guard !custom.contains(where: { $0.hex == code }) else { return }
        custom.append(pigment)
    }

    mutating func removeColor(_ pigment: Pigment) {
        let code = pigment.hex
        custom.removeAll { $0.hex == code }
    }

    mutating func remember(_ pigment: Pigment) {
        color = pigment
        let code = pigment.hex
        recent.removeAll { $0.hex == code }
        recent.insert(pigment, at: 0)
        recent = Array(recent.prefix(10))
    }
}

struct InkStroke: Codable, Equatable {
    var nib: Nib
    var color: Pigment
    var diameter: Double
    var flow: Double
    var erase: Bool
    var points: [InkPoint]
    var seed: UInt32 = .random(in: 1 ... .max)

    mutating func append(_ point: InkPoint, smoothing: Double, final: Bool = false) {
        guard let tail = points.last else { points.append(point); return }
        let distance = point.distance(tail)
        guard distance >= (final ? 0.05 : 0.35) else { return }
        let progress = final ? 1.0 : 1.0 - smoothing * 0.78
        points.append(tail.interpolated(point, progress))
    }

    mutating func straighten() {
        if let shape = StrokeAssist.recognize(points,scale:1) { points = shape.path }
    }
}

enum Study: String, CaseIterable, Codable {
    case cove = "Golden hour"
    case crane = "Paper wings"
    case garden = "Wild garden"
    case city = "Night market"
    case surf = "Saltwater"
    case arch = "Early light"
    case reef = "Living coral"
    case moon = "After dark"

    var landscape: Bool { [.cove, .city, .surf, .moon].contains(self) }
}

struct PaintLayer: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var visible = true
    var locked = false
    var opacity = 1.0
    var mode = LayerBlend.normal
    var study: Study?
    var plane: Int = 0
    var bitmap: Data?
    var fill: Pigment?
    var marks: [InkStroke] = []

    var isEmpty: Bool { study == nil && bitmap == nil && fill == nil && marks.isEmpty }
    var editable: Bool { visible && !locked }

    // The source raster does not include visibility, compositing or names.
    func samePixels(as other: PaintLayer) -> Bool {
        study == other.study && plane == other.plane && bitmap == other.bitmap
            && fill == other.fill && marks == other.marks
    }

    func accepts(_ proposal: PaintLayer) -> Bool {
        guard locked else { return true }
        var allowed = self
        allowed.visible = proposal.visible
        allowed.locked = proposal.locked
        return allowed == proposal
    }

    mutating func replace(with image: Data? = nil, fill: Pigment? = nil) {
        study = nil
        bitmap = image
        self.fill = fill
        marks.removeAll()
    }
}

struct Artwork: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var width: Int
    var height: Int
    var dpi: Int
    var paper: Pigment? = Pigment(0xffffff)
    var layers: [PaintLayer]
    var selected: UUID
    var stack: String?

    init(_ name: String, width: Int, height: Int, dpi: Int = 300, study: Study? = nil, image: Data? = nil) {
        self.name = name
        self.width = min(max(width, 32), 4096)
        self.height = min(max(height, 32), 4096)
        self.dpi = min(max(dpi, 36), 1200)
        var layer = PaintLayer(name: study?.rawValue ?? (image == nil ? "Layer 1" : "Image"))
        layer.study = study
        layer.bitmap = image
        layers = [layer]
        if let study {
            layers[0].name = "Ground"
            layers.append(PaintLayer(name: study.rawValue, study: study, plane: 1))
            layers.append(PaintLayer(name: "Details", study: study, plane: 2))
        }
        selected = layers.last?.id ?? layer.id
    }

    var dimensions: String { "\(width) × \(height)px" }
    var index: Int { layers.firstIndex { $0.id == selected } ?? 0 }
    var active: PaintLayer {
        get { layers[index] }
        set { layers[index] = newValue }
    }
    var strokeCount: Int { layers.reduce(0) { $0 + $1.marks.count } }
    var layerLimit: Int { min(64, max(3, 64_000_000 / (width * height))) }

    @discardableResult
    mutating func insert(_ layer: PaintLayer? = nil) -> Bool {
        guard layers.count < layerLimit else { return false }
        let new = layer ?? PaintLayer(name: "Layer \(layers.count + 1)")
        layers.insert(new, at: index + 1)
        selected = new.id
        return true
    }

    mutating func duplicateLayer() {
        var copy = active
        copy.id = UUID()
        copy.locked = false
        copy.name += " copy"
        insert(copy)
    }

    mutating func removeLayer() {
        guard layers.count > 1, !active.locked else { return }
        let position = index
        layers.remove(at: position)
        selected = layers[max(0, position - 1)].id
    }

    mutating func moveLayer(by delta: Int) {
        let (destination, overflow) = index.addingReportingOverflow(delta)
        guard !overflow, layers.indices.contains(destination) else { return }
        moveLayer(selected, onto: layers[destination].id)
    }

    @discardableResult
    mutating func moveLayer(_ id: UUID, onto target: UUID) -> Bool {
        guard id != target,
              let start = layers.firstIndex(where: { $0.id == id }),
              !layers[start].locked,
              let destination = layers.firstIndex(where: { $0.id == target }) else { return false }
        let moved = layers.remove(at: start)
        layers.insert(moved, at: destination)
        selected = id
        return true
    }

    var valid: Bool {
        (32...4096).contains(width) && (32...4096).contains(height) && (36...1200).contains(dpi)
            && (1...64).contains(layers.count) && Set(layers.map(\.id)).count == layers.count
            && layers.allSatisfy { (0...1).contains($0.opacity) }
            && layers.contains { $0.id == selected }
    }
}

struct EditingHistory {
    private(set) var artwork: Artwork
    private var previous: [(String, Artwork)] = []
    private var future: [(String, Artwork)] = []
    var canUndo: Bool { !previous.isEmpty }
    var canRedo: Bool { !future.isEmpty }

    init(_ artwork: Artwork) { self.artwork = artwork }

    mutating func select(_ id: UUID) {
        if artwork.layers.contains(where: { $0.id == id }) { artwork.selected = id }
    }

    @discardableResult
    mutating func edit(_ action: String, _ update: (inout Artwork) -> Void) -> Bool {
        var next = artwork
        update(&next)
        guard next.valid, next != artwork else { return false }
        // Keep edits atomic when a paste, merge or gesture overlaps a locked layer.
        for prior in artwork.layers where prior.locked {
            guard let proposed = next.layers.first(where: { $0.id == prior.id }),
                  prior.accepts(proposed) else { return false }
        }
        previous.append((action, artwork))
        if previous.count > 60 { previous.removeFirst() }
        future.removeAll()
        artwork = next
        return true
    }

    mutating func undo() -> String? {
        guard let (action, last) = previous.popLast() else { return nil }
        future.append((action, artwork))
        artwork = last
        return action
    }

    mutating func redo() -> String? {
        guard let (action, next) = future.popLast() else { return nil }
        previous.append((action, artwork))
        artwork = next
        return action
    }
}

struct StudioShelf: Codable {
    var works: [Artwork]
    var swatches = SwatchBook()
    var templates: [CanvasTemplate] = []

    mutating func remember(_ template: CanvasTemplate) {
        guard template.valid else { return }
        if let existing = templates.firstIndex(where: { $0.id == template.id }) {
            templates[existing] = template
        } else {
            templates.insert(template,at:0)
        }
    }

    static var examples: StudioShelf {
        StudioShelf(works: Study.allCases.map { art in
            Artwork(art.rawValue, width: art.landscape ? 1600 : 1152, height: art.landscape ? 1200 : 1440, study: art)
        })
    }

    mutating func duplicate(_ ids: Set<UUID>) {
        works = works.flatMap { item -> [Artwork] in
            guard ids.contains(item.id) else { return [item] }
            var copy = item
            copy.id = UUID()
            copy.name += " copy"
            return [copy, item]
        }
    }

    mutating func group(_ ids: Set<UUID>, into stack: String?) {
        for index in works.indices where ids.contains(works[index].id) {
            works[index].stack = stack
        }
    }
}

/// Atomic manifest and per-artwork documents. A stroke doesn't rewrite unrelated canvases.
struct StudioArchive {
    let directory: URL
    private struct Index: Codable {
        var order: [UUID]
        var swatches: SwatchBook
        var templates: [CanvasTemplate]?
    }
    private var index: URL { directory.appendingPathComponent("Gallery.plist") }
    private func url(_ id: UUID) -> URL { directory.appendingPathComponent(id.uuidString + ".drawing") }

    func load() throws -> StudioShelf {
        guard FileManager.default.fileExists(atPath: index.path) else { return .examples }
        let decoder = PropertyListDecoder()
        let manifest = try decoder.decode(Index.self, from: Data(contentsOf: index))
        var works: [Artwork] = []
        for id in manifest.order {
            let art = try decoder.decode(Artwork.self, from: Data(contentsOf: url(id)))
            guard art.valid, art.id == id else { throw CocoaError(.fileReadCorruptFile) }
            works.append(art)
        }
        let presets = manifest.templates ?? []
        guard manifest.swatches.validBrushes, presets.allSatisfy(\.valid),
              Set(presets.map(\.id)).count == presets.count else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return StudioShelf(works: works, swatches: manifest.swatches, templates: presets)
    }

    func save(_ shelf: StudioShelf, changed: Set<UUID>? = nil) throws {
        guard shelf.swatches.validBrushes, shelf.templates.allSatisfy(\.valid),
              Set(shelf.templates.map(\.id)).count == shelf.templates.count,
              shelf.works.allSatisfy(\.valid) else { throw CocoaError(.fileWriteUnknown) }
        let files = FileManager.default
        try files.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        for art in shelf.works {
            let path = url(art.id)
            if changed?.contains(art.id) != false || !files.fileExists(atPath: path.path) {
                try encoder.encode(art).write(to: path, options: .atomic)
            }
        }
        let manifest = Index(order: shelf.works.map(\.id), swatches: shelf.swatches, templates: shelf.templates)
        try encoder.encode(manifest).write(to: index, options: .atomic)
        let active = Set(manifest.order)
        for file in try files.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) where file.pathExtension == "drawing" {
            if let id = UUID(uuidString: file.deletingPathExtension().lastPathComponent), !active.contains(id) {
                try files.removeItem(at: file)
            }
        }
    }
}
