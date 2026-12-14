import Foundation

@main struct CheckCropGeometry {
    private static func checkPinchAndDrag() {
        func close(_ result: CGFloat, _ target: CGFloat) {
            precondition(abs(result - target) < 1e-7, "Expected \(target), got \(result)")
        }
        func rect(_ t: CropTransform, _ source: CGSize) -> CGRect {
            t.imageRect(in: t.canvas(for: source))
        }
        func location(_ frame: CGRect, _ anchor: CGPoint) -> CGPoint {
            CGPoint(x: frame.minX + frame.width * anchor.x, y: frame.maxY - frame.height * anchor.y)
        }
        let source = CGSize(width: 1200, height: 900)
        let trimmed = CropTransform(trim: CropBox(x: 0, y: 0, width: 0.75, height: 1))
        let zoomed = trimmed.magnified(by: 2, around: CGPoint(x: 0.2, y: 0.25), source: source)
        let before = rect(zoomed, source)
        close(before.minX, 90)
        close(before.minY, 337.5)
        close(before.width, 450)
        close(before.height, 450)

        // A full-height trim used to consume vertical drags while leaving the
        // zoomed source stationary. Both axes must now follow the user's hand.
        let panned = zoomed.panned(by: CGSize(width: -0.10, height: -0.25), source: source)
        let after = rect(panned, source)
        close(after.minX, 135)
        close(after.minY, 225)
        let extreme = zoomed.panned(by: CGSize(width: 200, height: -200), source: source)
        close(rect(extreme, source).minX, 0)
        close(rect(extreme, source).minY, 0)

        let middle = CGPoint(x: 0.5, y: 0.5)
        precondition(zoomed.magnified(by: .infinity, around: middle, source: source).zoom == 2)
        precondition(zoomed.magnified(by: 0.001, around: middle, source: source).zoom == 1)
        precondition(zoomed.magnified(by: 400, around: middle, source: source).zoom == 5)
        precondition(zoomed.magnified(by: 3, around: middle, source: .zero).zoom == 2)
        var checked = 0
        for angle in [-37.0, -8, 0, 19, 45] {
            for turns in 0...3 {
                for ratio in [nil, 0.45, 1, 1.75] as [Double?] {
                    for trim in [nil, trimmed.trim, CropBox(x: 0.1, y: 0.12, width: 0.6, height: 0.75)] {
                        let start = CropTransform(turns: turns, vertical: -28, horizontal: 32,
                                                  angle: angle, ratio: ratio, zoom: 1.125,
                                                  x: -0.4, y: 0.66, trim: trim)
                        let base = rect(start, source)
                        for x in 0...8 {
                            for y in 0...8 {
                                let anchor = CGPoint(x: Double(x)/8, y: Double(y)/8)
                                let next = start.magnified(by: 1.21, around: anchor, source: source)
                                let output = rect(next, source)
                                close(output.width * 1.21, base.width)
                                close(output.height * 1.21, base.height)
                                close(location(output, anchor).x, location(base, anchor).x)
                                close(location(output, anchor).y, location(base, anchor).y)
                                let restored = next.magnified(by: 1/1.21, around: anchor, source: source)
                                close(rect(restored, source).minX, base.minX)
                                close(rect(restored, source).minY, base.minY)
                                let moved = next.panned(by: CGSize(width: x-4, height: y-4), source: source)
                                let box = next.canvas(for: source).insetBy(dx: -1e-7, dy: -1e-7)
                                precondition(box.contains(rect(moved, source)))
                                checked += 1
                            }
                        }
                    }
                }
            }
        }
        print("Checked \(checked) anchored pinch and pan combinations, including trimmed images and rotated canvases")
    }

    static func main() throws {
        checkPinchAndDrag()
        let canvas = CGSize(width: 1000, height: 500)
        let left = CGPoint(x: 0, y: 250)
        let center = CGPoint(x: 500, y: 250)
        func pull(_ point: CGPoint, _ dx: Double, _ dy: Double = 0,
                  locked: Bool = false, outer: CropBox = CropBox()) -> CropBox {
            guard let frame = CropBox.resized(from: point, by: CGSize(width: dx, height: dy),
                                              in: canvas, locked: locked, within: outer) else {
                preconditionFailure("Handle expected")
            }
            return frame.inside(outer)
        }
        precondition(CropBox.resized(from: center, by: .zero, in: canvas, locked: false) == nil)
        precondition(CropBox.resized(from: left, by: .zero, in: .zero, locked: false) == nil)
        let initial = pull(left, 250)
        precondition(initial == CropBox(x: 0.25, y: 0, width: 0.75, height: 1))
        let recovered = pull(left, -900, outer: initial)
        precondition(recovered.coversImage)
        let locked = pull(left, 250, locked: true)
        precondition(locked == CropBox(x: 0.25, y: 0.125, width: 0.75, height: 0.75))
        precondition(pull(left, -900, locked: true, outer: locked).coversImage)
        precondition(locked.rotatedLeft().rotatedLeft().rotatedLeft().rotatedLeft() == locked)
        precondition(locked.flipped(vertical: false).flipped(vertical: false) == locked)
        precondition(locked.flipped(vertical: true).flipped(vertical: true) == locked)
        precondition(locked.moved(CGSize(width: 7, height: -7)).x == 0)
        precondition(locked.moved(CGSize(width: 7, height: -7)).y == 0.25)
        let upperLeft = CropBox(x: 0, y: 0, width: 0.5, height: 0.5)
        precondition(upperLeft.imageRect(CGRect(origin: .zero, size: canvas)) == CGRect(x: 0, y: 250, width: 500, height: 250))
        precondition(upperLeft.previewRect(canvas) == CGRect(x: 0, y: 0, width: 500, height: 250))
        let encoded = try JSONEncoder().encode(locked)
        let decoded = try JSONDecoder().decode(CropBox.self, from: encoded)
        precondition(decoded == locked)

        var iterations = 0
        for point in [left, .zero, CGPoint(x: 1000, y: 0), CGPoint(x: 1000, y: 500), CGPoint(x: 500, y: 500)] {
            for dx in stride(from: -1250.0, through: 1250, by: 50) {
                for dy in stride(from: -600.0, through: 600, by: 100) {
                    for fixed in [false, true] {
                        let frame = pull(point, dx, dy, locked: fixed, outer: locked)
                        precondition(frame.x >= -1e-8 && frame.y >= -1e-8)
                        precondition(frame.width > 0 && frame.height > 0)
                        precondition(frame.x + frame.width <= 1.00000001 && frame.y + frame.height <= 1.00000001)
                        if fixed { precondition(abs(frame.width - frame.height) < 1e-8) }
                        iterations += 1
                    }
                }
            }
        }
        precondition(HorizonAngle.adjusted(current: 0, a: 0, b: 0) == nil)
        precondition(HorizonAngle.adjusted(current: 0, a: 0, b: .nan) == nil)
        precondition(HorizonAngle.adjusted(current: 0, a: cos(.pi / 12), b: sin(.pi / 12)) == 15)
        precondition(HorizonAngle.adjusted(current: 12, a: cos(.pi / 12), b: -sin(.pi / 12)) == -3)
        precondition(HorizonAngle.adjusted(current: 40, a: cos(.pi / 12), b: sin(.pi / 12)) == 45)
        print("Checked \(iterations) edge drags, recovery, ratio lock, rotation, pan, persistence and horizon calibration")
    }
}
