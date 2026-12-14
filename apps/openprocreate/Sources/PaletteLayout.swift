import Foundation

/// A tablet color panel moves by its top handle. Store its position as a
/// fraction of the available travel, so rotation and window resizing cannot
/// strand the handle outside the canvas.
struct PaletteLayout {
    let area: CGSize
    private let margin: CGFloat = 8
    private let docked: CGSize
    private let compact: CGSize

    init(area: CGSize) {
        let width = area.width.isFinite ? max(18, area.width) : 18
        let height = area.height.isFinite ? max(18, area.height) : 18
        self.area = CGSize(width: width, height: height)
        docked = CGSize(width: min(330, width - 16), height: min(562, height - 16))
        compact = CGSize(width: min(294, width - 16), height: min(398, height - 16))
    }

    private func limit(_ value: CGFloat, to extent: CGFloat) -> CGFloat {
        guard value.isFinite else { return 0 }
        return min(max(0, value), max(0, extent))
    }

    private func travel(_ size: CGSize) -> CGSize {
        CGSize(width: max(0, area.width - 2 * margin - size.width),
               height: max(0, area.height - 2 * margin - size.height))
    }

    func frame(at position: CGPoint?, drag: CGSize = .zero) -> CGRect {
        let size = position == nil ? docked : compact
        let available = travel(size)
        let start = position ?? CGPoint(x: 1, y: 0)
        let x = available.width * limit(start.x, to: 1) + drag.width
        let y = available.height * limit(start.y, to: 1) + drag.height
        let origin = CGPoint(x: margin + limit(x, to: available.width),
                             y: margin + limit(y, to: available.height))
        return CGRect(origin: origin, size: size)
    }

    func moved(from position: CGPoint?, by drag: CGSize) -> CGPoint {
        let previous = frame(at: position)
        let available = travel(compact)
        let x = previous.midX - compact.width / 2 - margin + drag.width
        let y = previous.minY - margin + drag.height
        return CGPoint(x: limit(x, to: available.width) / max(1, available.width),
                       y: limit(y, to: available.height) / max(1, available.height))
    }
}
