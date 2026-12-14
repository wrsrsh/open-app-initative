import Foundation

enum PaletteChecks {
    static func run() {
        var checked = 0
        let anchors: [CGPoint?] = [nil, .zero, CGPoint(x: 0.14, y: 0.39),
                                   CGPoint(x: 0.50, y: 0.50), CGPoint(x: 1, y: 1)]
        for width: CGFloat in [684, 744, 816, 934, 1024, 1180, 1210, 1366] {
            for height: CGFloat in [520, 606, 700, 780, 960, 1132] {
                let area = CGSize(width: width, height: height)
                let layout = PaletteLayout(area: area)
                let original = layout.frame(at: nil)
                precondition(original.minY == 8 && original.maxX == width - 8)
                func inside(_ frame: CGRect, _ bounds: CGSize = area) -> Bool {
                    frame.minX >= 7.99999 && frame.minY >= 7.99999
                        && frame.maxX <= bounds.width - 7.99999 && frame.maxY <= bounds.height - 7.99999
                }
                for anchor in anchors {
                    let resting = layout.frame(at: anchor)
                    if anchor != nil { precondition(resting.height < original.height) }
                    for dx: CGFloat in [-7000, -293, -75, 0, 51, 210, 7500] {
                        for dy: CGFloat in [-7500, -166, -12, 0, 27, 62, 204, 6500] {
                            let drag = CGSize(width: dx, height: dy)
                            let live = layout.frame(at: anchor, drag: drag)
                            let position = layout.moved(from: anchor, by: drag)
                            let final = layout.frame(at: position)
                            precondition(inside(final) && inside(live), "\(width) \(height): \(final) \(live)")
                            precondition((0...1).contains(position.x) && (0...1).contains(position.y))
                            let x = min(width - 8 - 147, max(8 + 147, resting.midX + dx))
                            let y = min(height - 8 - 398, max(8, resting.minY + dy))
                            precondition(abs(final.midX - x) < 0.00001 && abs(final.minY - y) < 0.00001)
                            let flipped = PaletteLayout(area: CGSize(width: height, height: width))
                            let rotated = flipped.frame(at: position)
                            precondition(inside(rotated, flipped.area))
                            checked += 1
                        }
                    }
                }
                let invalid = layout.frame(at: CGPoint(x: CGFloat.nan, y: CGFloat.infinity))
                precondition(inside(invalid))
            }
        }
        print("Verified \(checked) palette drags, reachable handles, detached size and rotation")
    }
}
