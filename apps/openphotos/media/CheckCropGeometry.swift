import Foundation

@main struct CheckCropGeometry {
    static func main() throws {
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
