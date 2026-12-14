import Foundation

@main struct CheckReflectionMask {
    static func main() {
        let size = 67
        let center = CGPoint(x: 32.5, y: 29.5)
        let cyan = ReflectionMask.excess(red: 39, green: 214, blue: 227, alpha: 255)
        let red = ReflectionMask.excess(red: 218, green: 32, blue: 40, alpha: 255)
        precondition(cyan == 0 && red == 1)
        precondition(ReflectionMask.excess(red: 218, green: 32, blue: 40, alpha: 72) == 0)
        var field = Array(repeating: cyan, count: size * size)
        func locate(_ touch: CGPoint = center) -> ReflectionMask? {
            ReflectionMask.locate(width: size, height: size, near: touch, tolerance: 15,
                                  maxDiameter: 23, excess: { field[$0] })
        }
        precondition(locate() == nil)
        for y in 0..<size {
            for x in 0..<size {
                let dx = x - 32, dy = y - 29
                if dx * dx + dy * dy <= 49 { field[y * size + x] = red }
            }
        }
        let glint = 28 * size + 31, adjacent = 29 * size + 42
        field[glint] = 0
        field[adjacent] = red
        field[adjacent + 1] = red
        field[adjacent + size] = red
        field[adjacent + size + 1] = red
        guard let mask = locate() else { preconditionFailure("Pupil missing") }
        precondition(mask.diameter == 15 && mask.center == center)
        precondition(mask.pixels.contains(29 * size + 32))
        precondition(!mask.pixels.contains(glint))
        precondition(!mask.pixels.contains(adjacent))
        precondition(locate(.zero) == nil)
        var channel = Array(repeating: UInt8(218), count: size * size)
        for index in mask.pixels {
            channel[index] = ReflectionMask.corrected(red: channel[index], green: 32, blue: 40, amount: field[index])
        }
        precondition(channel[29 * size + 32] == 36)
        precondition(channel[adjacent] == 218 && channel[glint] == 218)
        precondition(channel.filter { $0 != 218 }.count == 148)
        field = Array(repeating: 1, count: size * size)
        precondition(locate() == nil)
        field = Array(repeating: 0, count: size * size)
        for x in 24...41 { field[29 * size + x] = red }
        precondition(locate() == nil)
        print("Reflection checks passed for pupils, adjacent reds, glints, transparency, broad areas and thin lines")
    }
}
