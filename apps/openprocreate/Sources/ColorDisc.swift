import Foundation

/// Saturation and brightness each span 0...1. The elliptic grid transform
/// puts every edge of that square on the rim of a unit circle, preserving
/// the axes and leaving all four corners reachable. Use its inverse both to
/// draw each pixel and to turn a touch into the corresponding pigment.
struct DiscTone: Equatable {
    let saturation: Double
    let brightness: Double

    init(_ saturation: Double, _ brightness: Double) {
        self.saturation = saturation.isFinite ? max(0, min(1, saturation)) : 0
        self.brightness = brightness.isFinite ? max(0, min(1, brightness)) : 0
    }

    var location: CGPoint {
        let x = saturation * 2 - 1
        let y = 1 - brightness * 2
        return CGPoint(x: x * sqrt(1 - y * y / 2), y: y * sqrt(1 - x * x / 2))
    }

    init(at point: CGPoint) {
        let radius = hypot(point.x, point.y)
        guard radius.isFinite else { self.init(0, 0); return }
        let x = point.x / max(1, radius)
        let y = point.y / max(1, radius)
        let delta = x * x - y * y
        func axis(_ value: Double, bias: Double) -> Double {
            let k = 2 * sqrt(2.0) * value
            return (sqrt(max(0, 2 + bias + k)) - sqrt(max(0, 2 + bias - k))) * 0.5
        }
        self.init((axis(x, bias: delta) + 1) * 0.5, (1 - axis(y, bias: -delta)) * 0.5)
    }

    var snapped: Self {
        Self((saturation * 2).rounded() / 2, (brightness * 2).rounded() / 2)
    }

    /// Premultiplied neutral ink over a fully saturated hue. A single
    /// reusable overlay can show the whole range without rerasterizing
    /// during a drag. Each channel is (1 - S) × V + pureHue × S × V.
    var neutral: (gray: UInt8, alpha: UInt8) {
        let gray = UInt8((brightness * (1 - saturation) * 255).rounded())
        let alpha = UInt8(((1 - brightness * saturation) * 255).rounded())
        return (gray, alpha)
    }

    static func overlay(side: Int) -> [UInt8] {
        guard side > 0, side <= 1024 else { return [] }
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let increment = 2.0 / Double(side)
        for y in 0..<side {
            let v = (Double(y) + 0.5) * increment - 1
            for x in 0..<side {
                let u = (Double(x) + 0.5) * increment - 1
                let ink = Self(at: CGPoint(x: u, y: v)).neutral
                let offset = (y * side + x) * 4
                pixels[offset] = ink.gray
                pixels[offset + 1] = ink.gray
                pixels[offset + 2] = ink.gray
                pixels[offset + 3] = ink.alpha
            }
        }
        return pixels
    }
}

enum HarmonyScheme: String, CaseIterable {
    case complementary = "Complementary"
    case split = "Split Complementary"
    case analogous = "Analogous"
    case triadic = "Triadic"
    case tetradic = "Tetradic"

    var angles: [Int] {
        switch self {
        case .complementary: [0, 180]
        case .split: [0, 150, 210]
        case .analogous: [0, 30, 330]
        case .triadic: [0, 120, 240]
        case .tetradic: [0, 90, 180, 270]
        }
    }

    func hues(_ first: Double) -> [Double] {
        angles.map { angle in
            let turns = (first.isFinite ? first : 0) + Double(angle) / 360
            return turns - floor(turns)
        }
    }

    static func point(hue: Double, saturation: Double) -> CGPoint {
        let turns = hue.isFinite ? hue - floor(hue) : 0
        let k = saturation.isFinite ? max(0, min(1, saturation)) : 0
        return CGPoint(x: cos(2 * .pi * turns) * k, y: sin(2 * .pi * turns) * k)
    }

    static func values(at point: CGPoint, keeping hue: Double) -> (hue: Double, saturation: Double) {
        let distance = hypot(point.x, point.y)
        guard distance.isFinite, distance > 1e-8 else {
            return (hue.isFinite ? hue - floor(hue) : 0, 0)
        }
        let angle = atan2(point.y, point.x) / (2 * .pi)
        return (angle - floor(angle), min(1, distance))
    }
}
