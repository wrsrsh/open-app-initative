import Foundation

/// Only world coordinates are saved. A board can be reopened on a different
/// screen without dragging a cached view-sized rectangle across devices.
struct BoardPosition: Codable, Equatable {
    var center: CGPoint
    var scale: CGFloat
    var valid: Bool {
        center.x.isFinite && center.y.isFinite && scale.isFinite && (0.001...4).contains(scale)
    }
}

struct BoardCamera: Equatable {
    var size: CGSize
    var center: CGPoint
    var scale: CGFloat

    var saved: BoardPosition { BoardPosition(center: center, scale: scale) }

    static func fit(_ bounds: CGRect, in size: CGSize) -> Self {
        let factor = min((size.width - 42) / max(1, bounds.width),
                         (size.height - 105) / max(1, bounds.height))
        let center = CGPoint(x: bounds.midX, y: bounds.midY + 18)
        return Self(size: size, center: center, scale: max(0.001, min(1.35, factor)))
    }

    static func restore(_ position: BoardPosition?, bounds: CGRect, size: CGSize) -> Self {
        guard let position, position.valid else { return fit(bounds, in: size) }
        return Self(size: size, center: position.center, scale: position.scale)
    }

    func project(_ point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - center.x) * scale + size.width / 2,
                y: (point.y - center.y) * scale + size.height / 2)
    }

    func world(_ point: CGPoint) -> CGPoint {
        CGPoint(x: center.x + (point.x - size.width / 2) / scale,
                y: center.y + (point.y - size.height / 2) / scale)
    }

    /// At low zoom, group subdivisions so the visible dots never alias.
    var gridStep: CGFloat { 8 * max(1, (14 / (8 * scale)).rounded(.up)) }

    func moved(_ frame: CGRect, by delta: CGSize, snap: Bool, grid: Bool) -> CGRect {
        guard delta != .zero, delta.width.isFinite, delta.height.isFinite else { return frame }
        var result = frame.offsetBy(dx: delta.width / scale, dy: delta.height / scale)
        if snap {
            let step = grid ? gridStep : 8
            result.origin.x = (result.origin.x / step).rounded() * step
            result.origin.y = (result.origin.y / step).rounded() * step
        }
        return result
    }

    func resized(_ frame: CGRect, by delta: CGSize) -> CGRect {
        guard delta.width.isFinite, delta.height.isFinite else { return frame }
        let w = min(1800, max(92, frame.width + delta.width / scale))
        let h = min(1800, max(52, frame.height + delta.height / scale))
        return CGRect(origin: frame.origin, size: CGSize(width: w, height: h))
    }

    func panned(_ translation: CGSize) -> Self {
        guard translation.width.isFinite, translation.height.isFinite else { return self }
        var result = self
        result.center = CGPoint(x: center.x - translation.width / scale, y: center.y - translation.height / scale)
        return result
    }

    /// The same board point stays under the two fingertips at any zoom,
    /// including when the requested magnification reaches the scale limits.
    func zoomed(_ factor: CGFloat, at anchor: CGPoint) -> Self {
        guard anchor.x.isFinite, anchor.y.isFinite, factor.isFinite, factor > 0 else { return self }
        let point = CGPoint(x: anchor.x * size.width, y: anchor.y * size.height)
        let focus = world(point)
        var result = self
        result.scale = min(4, max(min(0.08, scale), scale * factor))
        let after = result.project(focus)
        return result.panned(CGSize(width: point.x - after.x, height: point.y - after.y))
    }
}
