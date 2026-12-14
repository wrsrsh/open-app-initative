import Foundation

/// A named copy captures the tip, stroke settings and pressure response.
/// Its pigment and drawing tool are supplied by the current canvas.
struct BrushPreset: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    let tip: BrushSetup
    let response: BrushDynamics

    init(name: String, settings: SwatchBook) {
        self.id = UUID()
        self.name = Self.clean(name)
        tip = BrushSetup(nib: settings.nib, width: settings.width,
                         flow: settings.flow, smoothing: settings.smoothing)
        response = settings.dynamics
    }

    static func clean(_ name: String) -> String {
        name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    var valid: Bool {
        (1...48).contains(name.count) && name == Self.clean(name)
            && (0.01...1).contains(tip.width) && (0.01...1).contains(tip.flow)
            && (0...1).contains(tip.smoothing) && response == response.normalized
    }

    func matches(_ settings: SwatchBook) -> Bool {
        settings.nib == tip.nib && settings.width == tip.width && settings.flow == tip.flow
            && settings.smoothing == tip.smoothing && settings.dynamics == response
    }

    /// Reusing an earlier setup leaves the saved version unchanged. Later
    /// edits belong to the selected tip until explicitly saved as a new copy.
    func applied(to settings: SwatchBook) -> SwatchBook {
        guard valid else { return settings }
        var result = settings
        result.use(tip.nib)
        result.width = tip.width
        result.flow = tip.flow
        result.smoothing = tip.smoothing
        result.dynamics = response
        return result
    }
}

extension SwatchBook {
    var brushes: [BrushPreset] { savedBrushes ?? [] }

    var validBrushes: Bool {
        let items = brushes
        return items.allSatisfy(\.valid)
            && Set(items.map(\.id)).count == items.count
            && Set(items.map { $0.name.lowercased() }).count == items.count
    }

    func availableBrushName(_ candidate: String, excluding id: UUID? = nil) -> Bool {
        let value = BrushPreset.clean(candidate)
        return (1...48).contains(value.count) && !brushes.contains {
            $0.id != id && $0.name.lowercased() == value.lowercased()
        }
    }

    @discardableResult
    mutating func keepBrush(named name: String, settings: SwatchBook) -> UUID? {
        guard availableBrushName(name) else { return nil }
        let item = BrushPreset(name: name, settings: settings)
        guard item.valid else { return nil }
        var items = brushes
        items.insert(item, at: 0)
        savedBrushes = items
        return item.id
    }

    @discardableResult
    mutating func renameBrush(_ id: UUID, to name: String) -> Bool {
        guard availableBrushName(name, excluding: id),
              let index = brushes.firstIndex(where: { $0.id == id }) else { return false }
        savedBrushes?[index].name = BrushPreset.clean(name)
        return true
    }

    mutating func removeBrush(_ id: UUID) {
        let retained = brushes.filter { $0.id != id }
        savedBrushes = retained.isEmpty ? nil : retained
    }
}
