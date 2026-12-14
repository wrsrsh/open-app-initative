import Foundation

/// A repair follows the connected flash reflection. Red paint, clothing and
/// other disconnected details inside its feathering radius stay untouched.
struct ReflectionMask: Sendable {
    let center: CGPoint
    let diameter: Double
    let pixels: Set<Int>

    static func excess(red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) -> Double {
        guard red > 74, alpha > 200 else { return 0 }
        let rest = Double(max(green, blue))
        return min(1, max(0, (Double(red) - rest * 1.35 - 16) / 52))
    }

    static func corrected(red: UInt8, green: UInt8, blue: UInt8, amount: Double) -> UInt8 {
        let neutral = (Double(green) + Double(blue)) / 2
        let value = Double(red) + (neutral - Double(red)) * max(0, min(1, amount))
        return UInt8(clamping: Int(value.rounded()))
    }

    static func locate(width: Int, height: Int, near tap: CGPoint, tolerance: Double,
                       maxDiameter: Double, excess: (Int) -> Double) -> Self? {
        guard width > 2, height > 2, width <= Int.max / height,
              tap.x.isFinite, tap.y.isFinite, tolerance > 0 else { return nil }
        let strong = (0..<(width * height)).map { excess($0) > 0.32 }
        var nearest: Int?
        var distance = tolerance
        for index in strong.indices where strong[index] {
            let delta = hypot(Double(index % width) + 0.5 - tap.x, Double(index / width) + 0.5 - tap.y)
            if delta <= distance {
                nearest = index
                distance = delta
            }
        }
        guard let nearest else { return nil }
        var queue = [nearest]
        var seen: Set<Int> = [nearest]
        var edge = Set<Int>()
        var left = width, top = height, right = -1, bottom = -1
        while let index = queue.popLast() {
            let x = index % width, y = index / width
            guard x > 0, y > 0, x + 1 < width, y + 1 < height else { return nil }
            left = min(left, x); top = min(top, y); right = max(right, x); bottom = max(bottom, y)
            guard Double(max(right - left, bottom - top) + 1) <= maxDiameter else { return nil }
            for dy in -1...1 {
                for dx in -1...1 {
                    let neighbor = index + dy * width + dx
                    if strong[neighbor] {
                        if seen.insert(neighbor).inserted { queue.append(neighbor) }
                    } else if excess(neighbor) > 0 {
                        edge.insert(neighbor)
                    }
                }
            }
        }
        let dx = Double(right - left + 1), dy = Double(bottom - top + 1)
        let diameter = max(dx, dy)
        guard seen.count >= 4, diameter <= 2.4 * min(dx, dy),
              Double(seen.count) >= 0.28 * dx * dy else { return nil }
        let center = CGPoint(x: Double(left + right + 1) * 0.5, y: Double(top + bottom + 1) * 0.5)
        return Self(center: center, diameter: diameter, pixels: seen.union(edge))
    }
}
