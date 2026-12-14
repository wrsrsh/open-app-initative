import Foundation

/// A canvas pose is relative to the size that fits the entire page. Its
/// coordinate space stays independent of image resolution and device scale.
struct CanvasViewport: Equatable {
    private(set) var zoom: CGFloat = 1
    private(set) var angle: CGFloat = 0
    private(set) var shift = CGPoint.zero

    func scale(page: CGSize, in view: CGRect) -> CGFloat {
        guard page.width > 0, page.height > 0, !view.isEmpty else { return 1 }
        return min(view.width / page.width, view.height / page.height) * zoom
    }

    func center(in view: CGRect) -> CGPoint {
        CGPoint(x: view.midX + shift.x, y: view.midY + shift.y)
    }

    func location(of point: CGPoint, page: CGSize, in view: CGRect) -> CGPoint {
        let size = scale(page: page, in: view)
        let center = center(in: view)
        let dx = (point.x - page.width / 2) * size
        let dy = (point.y - page.height / 2) * size
        return CGPoint(x: center.x + dx * cos(angle) - dy * sin(angle),
                       y: center.y + dx * sin(angle) + dy * cos(angle))
    }

    func documentPoint(at point: CGPoint, page: CGSize, in view: CGRect) -> CGPoint {
        let size = scale(page: page, in: view)
        let center = center(in: view)
        let dx = (point.x - center.x) / size
        let dy = (point.y - center.y) / size
        return CGPoint(x: page.width / 2 + dx * cos(angle) + dy * sin(angle),
                       y: page.height / 2 - dx * sin(angle) + dy * cos(angle))
    }

    /// A rotated page can be entirely offscreen while its bounding box still
    /// intersects the view. Test the separating axes of both rectangles. Only
    /// shorten the pan if the page would leave the reachable part of the view.
    mutating func keepVisible(page: CGSize, in view: CGRect) {
        guard !view.isEmpty else { return }
        let margin = min(52, min(view.width, view.height) / 4)
        let x = view.width / 2 - margin, y = view.height / 2 - margin
        let size = scale(page: page, in: view)
        let w = page.width * size / 2, h = page.height * size / 2
        let c = cos(angle), s = sin(angle)
        var limit: CGFloat = 1
        func constrain(_ distance: CGFloat, _ reach: CGFloat) {
            if abs(distance) > reach { limit = min(limit, reach / abs(distance)) }
        }
        constrain(shift.x, x + abs(c) * w + abs(s) * h)
        constrain(shift.y, y + abs(s) * w + abs(c) * h)
        constrain(c * shift.x + s * shift.y, w + abs(c) * x + abs(s) * y)
        constrain(c * shift.y - s * shift.x, h + abs(s) * x + abs(c) * y)
        shift.x *= limit
        shift.y *= limit
    }

    struct Pair {
        let a: CGPoint
        let b: CGPoint
        var center: CGPoint { CGPoint(x: (a.x + b.x) / 2,y: (a.y + b.y) / 2) }
        var angle: CGFloat { atan2(b.y - a.y, b.x - a.x) }
        var span: CGFloat { hypot(b.x - a.x, b.y - a.y) }
    }

    /// Derive every frame from the two initial contacts, including final
    /// snapping. Applying independent deltas accumulates errors at zoom limits.
    func moving(_ first: Pair, to next: Pair, page: CGSize, in view: CGRect,
                ending: Bool = false, duration: TimeInterval = 0) -> Self {
        guard !view.isEmpty, first.span > 3, next.span > 3 else { return self }
        let ratio = next.span / first.span
        if ending && duration > 0 && duration < 0.27 &&
            first.span - next.span > 52 && ratio < 0.6 { return Self() }
        let anchor = documentPoint(at: first.center, page: page, in: view)
        var result = self
        result.zoom = min(14, max(0.16, zoom * ratio))
        result.angle = (angle + next.angle - first.angle).remainder(dividingBy: 2 * .pi)
        if ending {
            let cardinal = (result.angle / (.pi / 2)).rounded() * (.pi / 2)
            if abs(cardinal - result.angle) < 0.038 { result.angle = cardinal }
        }
        let after = result.location(of: anchor, page: page, in: view)
        result.shift.x += next.center.x - after.x
        result.shift.y += next.center.y - after.y
        result.keepVisible(page: page, in: view)
        return result
    }
}
