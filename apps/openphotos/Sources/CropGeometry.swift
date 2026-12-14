import Foundation

/// A region in top-left, unit coordinates, independent of preview resolution.
struct CropBox: Codable, Hashable, Sendable {
    var x = 0.0
    var y = 0.0
    var width = 1.0
    var height = 1.0

    func imageRect(_ area: CGRect) -> CGRect {
        // Core Image uses a bottom-left origin.
        CGRect(x: area.minX + area.width * x, y: area.minY + area.height * (1 - y - height),
               width: area.width * width, height: area.height * height)
    }

    func previewRect(_ size: CGSize) -> CGRect {
        CGRect(x: size.width * x, y: size.height * y, width: size.width * width, height: size.height * height)
    }

    func inside(_ outer: Self) -> Self {
        Self(x: outer.x + x * outer.width, y: outer.y + y * outer.height,
             width: outer.width * width, height: outer.height * height)
    }

    func moved(_ delta: CGSize) -> Self {
        Self(x: min(1 - width, max(0, x - delta.width * width)),
             y: min(1 - height, max(0, y - delta.height * height)),
             width: width, height: height)
    }

    func rotatedLeft() -> Self { Self(x: y, y: 1 - x - width, width: height, height: width) }

    func flipped(vertical: Bool) -> Self {
        Self(x: vertical ? x : 1 - x - width, y: vertical ? 1 - y - height : y, width: width, height: height)
    }

    /// The result is expressed in the current preview's unit coordinates.
    /// A negative origin exposes a previously trimmed part of the source.
    static func resized(from start: CGPoint, by delta: CGSize, in size: CGSize, locked: Bool,
                        within current: Self = .init()) -> Self? {
        guard size.width > 0, size.height > 0, current.width > 0, current.height > 0 else { return nil }
        let margin = min(26, min(size.width, size.height) * 0.22)
        let leading = start.x <= margin, trailing = start.x >= size.width - margin
        let top = start.y <= margin, bottom = start.y >= size.height - margin
        guard leading || trailing || top || bottom else { return nil }

        let dx = leading ? delta.width / size.width : trailing ? -delta.width / size.width : 0
        let dy = top ? delta.height / size.height : bottom ? -delta.height / size.height : 0
        let left = current.x / current.width, right = (1 - current.x - current.width) / current.width
        let above = current.y / current.height, below = (1 - current.y - current.height) / current.height
        let growX = max(0, leading ? left : trailing ? right : 2 * min(left, right))
        let growY = max(0, top ? above : bottom ? below : 2 * min(above, below))
        let trimX = max(0, min(0.86, 1 - 0.025 / current.width))
        let trimY = max(0, min(0.86, 1 - 0.025 / current.height))
        var cropX = min(trimX, max(-growX, dx))
        var cropY = min(trimY, max(-growY, dy))
        if locked {
            let drag = abs(dx) > abs(dy) ? dx : dy
            cropX = min(trimX, trimY, max(-growX, -growY, drag))
            cropY = cropX
        }
        return Self(x: leading ? cropX : trailing ? 0 : cropX / 2,
                    y: top ? cropY : bottom ? 0 : cropY / 2,
                    width: 1 - cropX, height: 1 - cropY)
    }

    var coversImage: Bool {
        abs(x) < 1e-8 && abs(y) < 1e-8 && abs(width - 1) < 1e-8 && abs(height - 1) < 1e-8
    }
}

enum HorizonAngle {
    /// Vision supplies the observed rotation. The renderer already applies
    /// the inverse of the clockwise value shown in the straighten dial.
    static func adjusted(current: Double, a: Double, b: Double) -> Double? {
        guard current.isFinite, a.isFinite, b.isFinite, hypot(a, b) > 0.0001 else { return nil }
        let degrees = atan2(b, a) * 180 / .pi
        let residual = degrees.remainder(dividingBy: 90)
        let result = min(45, max(-45, current + residual))
        return (result * 10).rounded() / 10
    }
}
