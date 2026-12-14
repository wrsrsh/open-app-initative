import Foundation

@main
enum GeometryChecks {
    static func close(_ a: Double, _ b: Double, line: UInt = #line) {
        precondition(abs(a - b) < 1e-7, "\(a) ≠ \(b)", line: line)
    }

    static func same(_ a: CGRect, _ b: CGRect, line: UInt = #line) {
        close(a.minX, b.minX, line: line)
        close(a.minY, b.minY, line: line)
        close(a.width, b.width, line: line)
        close(a.height, b.height, line: line)
    }

    static func main() {
        let size = CGSize(width: 1600, height: 960)
        let canvas = CGRect(x: 12, y: -20, width: 1600, height: 960)
        let box = CropBox(x: 0.3, y: 0.1, width: 0.6, height: 0.35)
        same(box.previewRect(size), CGRect(x: 480, y: 96, width: 960, height: 336))
        same(box.imageRect(canvas), CGRect(x: 492, y: 508, width: 960, height: 336))
        let turned = box.rotatedLeft().rotatedLeft().rotatedLeft().rotatedLeft()
        same(turned.imageRect(canvas), box.imageRect(canvas))
        for vertical in [true, false] {
            let restored = box.flipped(vertical: vertical).flipped(vertical: vertical)
            same(restored.imageRect(canvas), box.imageRect(canvas))
        }
        let outside = CropBox(x: 0.1, y: 0.1, width: 0.8, height: 0.6)
        same(box.inside(outside).imageRect(canvas), box.imageRect(outside.imageRect(canvas)))
        precondition(CropBox.resized(from: CGPoint(x: 800, y: 480), by: .zero, in: size, locked: true) == nil)
        for x: CGFloat in [0, 800, 1600] {
            for y: CGFloat in [0, 480, 960] where x != 800 || y != 480 {
                for dx: CGFloat in [-3000, -100, 0, 200, 3000] {
                    for dy: CGFloat in [-3000, -300, 0, 200, 3000] {
                        for locked in [true, false] {
                            let change = CropBox.resized(from: CGPoint(x: x, y: y), by: CGSize(width: dx, height: dy),
                                                         in: size, locked: locked, within: box)!
                            let next = change.inside(box)
                            precondition(next.width >= 0.025 - 1e-8 && next.height >= 0.025 - 1e-8)
                            precondition(next.x >= -1e-8 && next.y >= -1e-8)
                            precondition(next.x + next.width <= 1 + 1e-8 && next.y + next.height <= 1 + 1e-8)
                            if locked { close(next.width / next.height, box.width / box.height) }
                        }
                    }
                }
            }
        }
        let drift = CGSize(width: 80, height: -100)
        let pin = CGPoint(x: 0.2, y: 0.75)
        for angle: Double in [-45, -12.2, 0, 11, 45] {
            for ratio: Double? in [nil, 0.75, 1, 1.5, 16 / 9.0] {
                for turns in 0..<4 {
                    let gesture = CropTransform(turns: turns, vertical: 25, horizontal: -40,
                                                angle: angle, ratio: ratio, zoom: 1.3, trim: box)
                    let bounds = gesture.canvas(for: size)
                    let rect = gesture.imageRect(in: bounds)
                    let zoomed = gesture.magnified(by: 2.0, around: pin, source: size)
                    let next = zoomed.imageRect(in: bounds)
                    close(next.width * 2, rect.width)
                    close(next.height * 2, rect.height)
                    close(next.minX + next.width * pin.x, rect.minX + rect.width * pin.x)
                    close(next.maxY - next.height * pin.y, rect.maxY - rect.height * pin.y)
                    let dragged = zoomed.panned(by: drift, source: size)
                    close(dragged.x, -1)
                    close(dragged.y, 1)
                    close(dragged.trim!.x, 0)
                    close(dragged.trim!.y, 1 - box.height)
                    let result = dragged.imageRect(in: bounds)
                    let center = CGPoint(x: bounds.midX, y: bounds.midY)
                    // A point at the edge of the crop must still sample the source.
                    for x in [result.minX, result.maxX] {
                        for y in [result.minY, result.maxY] {
                            let a = x - center.x, b = y - center.y
                            let c = cos(gesture.radians), s = sin(gesture.radians)
                            precondition(abs(a * c + b * s) <= bounds.width / 2 + 1e-7)
                            precondition(abs(b * c - a * s) <= bounds.height / 2 + 1e-7)
                        }
                    }
                }
            }
        }
        let plain = CropTransform()
        precondition(plain.magnified(by: .nan, around: pin, source: size).zoom == 1)
        precondition(plain.magnified(by: 20, around: pin, source: size).zoom == 5)
        precondition(plain.imageRect(in: .zero).isEmpty)
        precondition(HorizonAngle.adjusted(current: 7, a: 0, b: 0) == nil)
        precondition(HorizonAngle.adjusted(current: 10, a: 0, b: 1) == 10)
        precondition(HorizonAngle.adjusted(current: 44, a: 1, b: 0.2) == 45)
        print("Passed 400 edge drags, 100 pinch and pan transforms, image origins and horizon limits")
    }
}
