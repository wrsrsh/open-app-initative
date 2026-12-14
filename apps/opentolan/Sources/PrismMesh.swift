import Foundation

/// Mica's stone has two offset octagonal cuts. Each has a different edge
/// profile, so even a single 45° accessibility step reveals a different face.
struct PrismMesh {
    enum Band: CaseIterable { case crown, shoulder, waist, base }

    struct Surface {
        let a: CGPoint
        let b: CGPoint
        let c: CGPoint
        let band: Band
        let index: Int
        let near: Bool
        let depth: Double
        let light: Double
        let sheen: Double

        var high: Double { min(a.y, b.y, c.y) }
        var low: Double { max(a.y, b.y, c.y) }

        /// Lighter crowns let the top light through. The lower tips catch
        /// cooler light reflected off the floor. Back faces remain translucent.
        func glass(rose: Bool) -> Glass {
            let blush = [0xffdaf2, 0xf6a4d9, 0xe16ea9, 0xaf487a]
            let lagoon = [0xe0fdff, 0xa6e2f3, 0x79bbd0, 0x587fb0]
            let palette = rose ? blush : lagoon
            let base: Int
            let bright: Double
            switch band {
            case .crown: base = palette[0]; bright = 0.48
            case .shoulder: base = palette[1]; bright = 0.14
            case .waist: base = palette[2]; bright = 0.08
            case .base: base = palette[3]; bright = 0.02
            }
            let glint = [0.03, 0.31, 0.10, 0.01, 0.25, 0.12, 0.04, 0.21][index]
            let reflection = rose ? 0x9ea4ff : 0xffcab8
            let cool = rose ? 0xab497f : 0x4382b5
            let edge = Self.mix(base, reflection, amount: glint)
            let diffuse = light * 0.42 + bright
            let shine = min(1, diffuse + sheen * 0.77)
            let top = Self.mix(edge, 0xfffffe, amount: shine)
            let shadow = Self.mix(edge, cool, amount: (1 - light) * (band == .crown ? 0.16 : 0.44))
            let bottom = Self.mix(shadow, 0xe0eeff, amount: 0.05 + 0.22 * sheen)
            return Glass(top: top, bottom: bottom, opacity: near ? 0.77 + 0.21 * sheen : 0.44)
        }

        private static func mix(_ a: Int, _ b: Int, amount: Double) -> Int {
            let t = min(1, max(0, amount))
            func channel(_ offset: Int) -> Int {
                let value = Double((a >> offset) & 255) * (1 - t) + Double((b >> offset) & 255) * t
                return Int(value.rounded()) << offset
            }
            return channel(16) | channel(8) | channel(0)
        }
    }

    struct Glass {
        let top: Int
        let bottom: Int
        let opacity: Double
    }

    private struct Vertex {
        let x: Double
        let y: Double
        let z: Double
        static let distance = 2_250.0

        var point: CGPoint {
            let scale = Self.distance / (Self.distance - z)
            return CGPoint(x: x * scale, y: y * scale)
        }
        func dot(_ rhs: Vertex) -> Double { x * rhs.x + y * rhs.y + z * rhs.z }
        func cross(_ rhs: Vertex) -> Vertex {
            Vertex(x: y * rhs.z - z * rhs.y, y: z * rhs.x - x * rhs.z, z: x * rhs.y - y * rhs.x)
        }
        func minus(_ rhs: Vertex) -> Vertex { Vertex(x: x - rhs.x, y: y - rhs.y, z: z - rhs.z) }
        func scale(_ n: Double) -> Vertex { Vertex(x: x * n, y: y * n, z: z * n) }
        var unit: Vertex { scale(1 / max(0.000001, sqrt(dot(self)))) }
    }

    let faces: [Surface]

    init(time: Double, angle: Double) {
        let clock = time.isFinite ? time : 0
        let degrees = angle.isFinite ? angle.truncatingRemainder(dividingBy: 360) : 0
        let azimuth = clock * 0.21 + degrees * .pi / 180
        let tilt = 0.30 + 0.035 * sin(clock * 0.62)
        let ct = cos(tilt)
        let st = sin(tilt)
        func rotate(_ radius: Double, _ height: Double, _ angle: Double) -> Vertex {
            let depth = sin(angle + azimuth) * radius
            return Vertex(x: radius * cos(angle + azimuth),
                          y: height * ct + depth * st,
                          z: depth * ct - height * st)
        }
        let offsets = [0.0, -0.049, 0.023, -0.026, 0.052, 0.005, -0.033, 0.019]
        let upperRadius = [145.0, 138, 149, 144, 137, 143, 138, 151]
        let upperHeight = [-60.0, -68, -63, -71, -56, -69, -58, -64]
        let lowerRadius = [116.0, 124, 112, 122, 111, 121, 113, 119]
        let lowerHeight = [54.0, 63, 51, 60, 48, 59, 56, 53]
        var upper: [Vertex] = []
        var lower: [Vertex] = []
        for i in 0..<8 {
            let a = Double(i) * .pi / 4 + offsets[i]
            upper.append(rotate(upperRadius[i], upperHeight[i], a))
            lower.append(rotate(lowerRadius[i], lowerHeight[i], a + 0.14))
        }
        let crown = rotate(11, -176, -0.65)
        let tip = rotate(7, 173, 2.85)
        let key = Vertex(x: -0.49, y: -0.73, z: 0.48).unit
        let highlight = Vertex(x: -0.27, y: -0.41, z: 0.87).unit
        var collection: [Surface] = []
        collection.reserveCapacity(32)
        func add(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ band: Band, _ index: Int) {
            var normal = b.minus(a).cross(c.minus(a)).unit
            if normal.dot(a) < 0 { normal = normal.scale(-1) }
            let near = normal.z * Vertex.distance > normal.dot(a)
            let visible = near ? normal : normal.scale(-1)
            let light = min(1, max(0, visible.dot(key)))
            let sheen = pow(min(1, max(0, visible.dot(highlight))), 13)
            let depth = (a.z + b.z + c.z) / 3
            let cut = Surface(a: a.point, b: b.point, c: c.point, band: band, index: index,
                              near: near, depth: depth, light: light, sheen: sheen)
            collection.append(cut)
        }
        for i in 0..<8 {
            let j = (i + 1) % 8
            add(crown, upper[i], upper[j], .crown, i)
            // Alternate the diagonal at the two high ridges so both halves
            // of these asymmetric cuts face outward as the rim rotates.
            if i == 0 || i == 2 {
                add(upper[i], upper[j], lower[j], .shoulder, i)
                add(upper[i], lower[j], lower[i], .waist, i)
            } else {
                add(upper[i], lower[i], upper[j], .shoulder, i)
                add(lower[i], lower[j], upper[j], .waist, i)
            }
            add(lower[i], tip, lower[j], .base, i)
        }
        faces = collection.sorted {
            if $0.near != $1.near { return !$0.near }
            return $0.depth < $1.depth
        }
    }
}
