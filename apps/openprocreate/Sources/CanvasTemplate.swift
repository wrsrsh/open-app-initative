import Foundation

enum CanvasUnit: String, CaseIterable, Codable {
    case millimeters = "mm", centimeters = "cm", inches = "in", pixels = "px"

    private func pixelsPerUnit(_ dpi: Int) -> Double {
        switch self {
        case .pixels: 1
        case .inches: Double(dpi)
        case .centimeters: Double(dpi) / 2.54
        case .millimeters: Double(dpi) / 25.4
        }
    }

    func pixels(_ text: String, dpi: Int) -> Int? {
        let digits = text.trimmingCharacters(in:.whitespacesAndNewlines)
            .replacingOccurrences(of:",",with:".")
        guard (36...1200).contains(dpi), !digits.isEmpty, digits.utf8.count <= 32,
              digits.allSatisfy({ "0123456789.".contains($0) }),
              let value = Double(digits), value.isFinite,
              self != .pixels || !digits.contains(".") else { return nil }
        let result = (value * pixelsPerUnit(dpi)).rounded()
        guard (32...4096).contains(result) else { return nil }
        return Int(result)
    }

    func length(_ pixels: Int, dpi: Int) -> String {
        guard self != .pixels, dpi > 0 else { return String(pixels) }
        let size = Double(pixels) / pixelsPerUnit(dpi)
        var text = String(format:"%.5f",locale:Locale(identifier:"en_US_POSIX"),size)
        while text.last == "0" { text.removeLast() }
        if text.last == "." { text.removeLast() }
        return text
    }
}

struct CanvasTemplate: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var width = 2048
    var height = 2048
    var dpi = 300
    var transparent = false
    var unit = CanvasUnit.pixels

    var valid: Bool {
        (32...4096).contains(width) && (32...4096).contains(height) && (36...1200).contains(dpi)
    }

    var dimensions: String { "\(width) × \(height) px" }
    var name: String { title.isEmpty ? dimensions : title }

    func artwork() -> Artwork {
        var work = Artwork(title.isEmpty ? "Untitled Artwork" : title,width:width,height:height,dpi:dpi)
        if transparent { work.paper = nil }
        return work
    }
}

struct CanvasDraft {
    let id: UUID
    var title: String
    var width: String
    var height: String
    var dpi: String
    var transparent: Bool
    private(set) var unit: CanvasUnit

    init(_ source: CanvasTemplate = CanvasTemplate()) {
        id = source.id
        title = source.title
        unit = source.unit
        width = source.unit.length(source.width,dpi:source.dpi)
        height = source.unit.length(source.height,dpi:source.dpi)
        dpi = String(source.dpi)
        transparent = source.transparent
    }

    var resolution: Int? {
        guard dpi.utf8.count <= 4,dpi.allSatisfy({ "0123456789".contains($0) }),
              let number = Int(dpi),(36...1200).contains(number) else { return nil }
        return number
    }

    var template: CanvasTemplate? {
        guard let resolution, let w = unit.pixels(width,dpi:resolution),
              let h = unit.pixels(height,dpi:resolution) else { return nil }
        let name = title.trimmingCharacters(in:.whitespacesAndNewlines)
        return CanvasTemplate(id:id,title:name,width:w,height:h,dpi:resolution,transparent:transparent,unit:unit)
    }

    var error: String? {
        guard let resolution else { return "Choose a resolution from 36 to 1,200 DPI." }
        let low = unit.length(32,dpi:resolution)
        let high = unit.length(4096,dpi:resolution)
        let limits = "between \(low) and \(high) \(unit.rawValue)"
        if unit.pixels(width,dpi:resolution) == nil { return "Set a width \(limits)." }
        if unit.pixels(height,dpi:resolution) == nil { return "Set a height \(limits)." }
        return nil
    }

    @discardableResult
    mutating func convert(to next: CanvasUnit) -> Bool {
        guard let valid = template else { return false }
        width = next.length(valid.width,dpi:valid.dpi)
        height = next.length(valid.height,dpi:valid.dpi)
        unit = next
        return true
    }

    mutating func rotate() {
        (width,height) = (height,width)
    }
}
