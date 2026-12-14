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

/// Image-space values used by both the edit preview and full-resolution export.
/// Trims are relative to the zoomed window. Pan is normalized from -1 (top or
/// left) to +1 (bottom or right) across the remaining source pixels.
struct CropTransform: Sendable {
    var turns = 0
    var flipped = false
    var vertical = 0.0
    var horizontal = 0.0
    var angle = 0.0
    var ratio: Double?
    var zoom = 1.0
    var x = 0.0
    var y = 0.0
    var trim: CropBox?

    var radians: Double { -angle * .pi / 180 }

    func orientedSize(_ size: CGSize) -> CGSize {
        turns.isMultiple(of: 2) ? size : CGSize(width: size.height, height: size.width)
    }

    func perspectiveInset(in size: CGSize) -> CGSize {
        CGSize(width: horizontal * size.width / 1000, height: vertical * size.height / 1000)
    }

    /// Extent following mirror, quarter turns and perspective correction.
    func canvas(for size: CGSize) -> CGRect {
        let rotated = orientedSize(size)
        let inset = perspectiveInset(in: rotated)
        return CGRect(origin: .zero, size: rotated).insetBy(dx: abs(inset.width), dy: abs(inset.height))
    }

    private struct Window {
        var permitted: CGRect
        var size: CGSize
    }

    private func window(in box: CGRect) -> Window {
        var w = box.width
        var h = box.height
        if let ratio, ratio > 0 {
            if w / h > ratio { w = h * ratio } else { h = w / ratio }
        }
        var allowed = box
        if radians != 0 {
            // Restrict the whole panning window to the inscribed rectangle,
            // so zooming out or dragging cannot reveal an empty corner.
            let c = abs(cos(radians)), s = abs(sin(radians))
            let fit = min(box.width / (w * c + h * s), box.height / (w * s + h * c))
            w *= fit
            h *= fit
            allowed = CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h)
        }
        return Window(permitted: allowed, size: CGSize(width: w, height: h))
    }

    /// Returns a Core Image rectangle in the supplied canvas, including its
    /// origin. Core Image images need not start at (0, 0).
    func imageRect(in canvas: CGRect) -> CGRect {
        guard canvas.width > 0, canvas.height > 0 else { return .zero }
        let view = window(in: canvas)
        let allowed = view.permitted
        let w = view.size.width / max(1, zoom)
        let h = view.size.height / max(1, zoom)
        let region = CGRect(x: allowed.midX - w / 2 + x * (allowed.width - w) / 2,
                            y: allowed.midY - h / 2 - y * (allowed.height - h) / 2,
                            width: w, height: h)
        return trim?.imageRect(region) ?? region
    }

    /// Keep the pixel under the gesture center stationary until the viewport
    /// reaches the edge. Each update is computed from the start of the pinch.
    func magnified(by factor: Double, around anchor: CGPoint, source: CGSize) -> Self {
        guard source.width > 0, source.height > 0, factor.isFinite, factor > 0,
              anchor.x.isFinite, anchor.y.isFinite else { return self }
        let view = window(in: canvas(for: source))
        let start = max(1, zoom)
        let target = min(5, max(1, start * factor))
        guard target != start else { return self }
        let cut = trim ?? CropBox()
        func anchored(_ pan: Double, _ focus: Double, _ ratio: Double) -> Double {
            let old = ratio / start
            let new = ratio / target
            guard new < 1 - 1e-12 else { return 0 }
            let startEdge = (1 + pan) / 2 * (1 - old)
            let edge = startEdge + focus * (old - new)
            return min(1, max(-1, 2 * edge / (1 - new) - 1))
        }
        var result = self
        result.zoom = target
        result.x = anchored(x, cut.x + min(1, max(0, anchor.x)) * cut.width,
                            view.size.width / view.permitted.width)
        result.y = anchored(y, cut.y + min(1, max(0, anchor.y)) * cut.height,
                            view.size.height / view.permitted.height)
        return result
    }

    /// A crop can move within its trimmed edges and within the larger zoom
    /// window. Carry leftover drag into the second window so neither axis gets
    /// stuck when a trim spans the full height or width of the preview.
    func panned(by delta: CGSize, source: CGSize) -> Self {
        guard source.width > 0, source.height > 0, delta.width.isFinite, delta.height.isFinite,
              delta != .zero else { return self }
        let view = window(in: canvas(for: source))
        let cut = trim ?? CropBox()
        let moved = cut.moved(delta)
        func shifted(_ pan: Double, _ rest: Double, _ ratio: Double) -> Double {
            let span = ratio / max(1, zoom)
            guard span < 1 - 1e-12 else { return 0 }
            guard abs(rest) > 1e-12 else { return pan }
            return min(1, max(-1, pan + 2 * rest * span / (1 - span)))
        }
        var result = self
        if trim != nil { result.trim = moved }
        result.x = shifted(x, cut.x - delta.width * cut.width - moved.x, view.size.width / view.permitted.width)
        result.y = shifted(y, cut.y - delta.height * cut.height - moved.y, view.size.height / view.permitted.height)
        return result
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
