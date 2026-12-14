import Foundation

@main enum PrismChecks {
    static func main() {
        var reel = MicaReel()
        reel.hold(true, at: 10)
        var poses = Set<[Int]>()
        for _ in 0..<8 {
            let mesh = PrismMesh(time: 0, angle: reel.angle())
            verifySeams(mesh)
            precondition(poses.insert(signature(mesh)).inserted)
            reel.adjust(clockwise: true)
        }
        precondition(poses.count == 8 && reel.angle() == 0)
        precondition(poses.contains(signature(PrismMesh(time: 0, angle: reel.angle()))))
        for _ in 0..<8 {
            reel.adjust(clockwise: false)
            precondition(poses.contains(signature(PrismMesh(time: 0, angle: reel.angle()))))
        }
        precondition(reel.angle() == 0)
        precondition(signature(PrismMesh(time: 0, angle: 0)) == signature(PrismMesh(time: .nan, angle: .infinity)))
        for degree in 0..<360 {
            verifySilhouette(PrismMesh(time: 0, angle: Double(degree)))
        }
        var frames = 0
        for frame in 0..<15 {
            for degree in stride(from: 0, to: 360, by: 2) {
                let t = Double(frame) * 1.71
                let mesh = PrismMesh(time: t, angle: Double(degree))
                let near = mesh.faces.filter(\.near)
                precondition((8...24).contains(near.count))
                precondition(mesh.faces.count == 32)
                precondition(mesh.faces.suffix(near.count).allSatisfy(\.near))
                precondition(near.contains { $0.band == .crown })
                for face in mesh.faces {
                    precondition((0...1).contains(face.light) && (0...1).contains(face.sheen))
                    for point in [face.a, face.b, face.c] {
                        precondition(abs(point.x) <= 165 && abs(point.y) <= 182)
                    }
                    for rose in [true, false] {
                        let glass = face.glass(rose: rose)
                        precondition((0...0xffffff).contains(glass.top) && (0...0xffffff).contains(glass.bottom))
                        precondition((0.42...1).contains(glass.opacity))
                    }
                }
                frames += 1
            }
        }
        print("Checked \(frames) crystal projections, 360 silhouettes, both palettes and eight distinct reversible accessibility turns.")
    }

    // The visible triangles of this convex stone must cover exactly its
    // projected outline. This catches a diagonal cutting through a ridge.
    private static func verifySilhouette(_ mesh: PrismMesh) {
        func area(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Double {
            (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        }
        func chain(_ points: [CGPoint]) -> [CGPoint] {
            var result: [CGPoint] = []
            for point in points where result.last != point {
                while result.count > 1 && area(result[result.count - 2], result[result.count - 1], point) <= 0 {
                    result.removeLast()
                }
                result.append(point)
            }
            result.removeLast()
            return result
        }
        let points = mesh.faces.flatMap { [$0.a, $0.b, $0.c] }
        let sorted = points.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        let outline = chain(sorted) + chain(Array(sorted.reversed()))
        var outlineArea = 0.0
        for i in outline.indices {
            outlineArea += area(.zero, outline[i], outline[(i + 1) % outline.count])
        }
        let painted = mesh.faces.filter(\.near).reduce(0.0) { $0 + abs(area($1.a, $1.b, $1.c)) }
        precondition(abs(abs(outlineArea) - painted) < 0.00001)
    }

    // Sort screen coordinates independently of face IDs. Uniform, rotationally
    // symmetric facets fail the uniqueness check even if their indices change.
    private static func signature(_ mesh: PrismMesh) -> [Int] {
        var vertices = Set<Int>()
        for face in mesh.faces {
            for p in [face.a, face.b, face.c] {
                vertices.insert(Int(p.x.rounded()) * 1000 + Int(p.y.rounded()))
            }
        }
        return vertices.sorted()
    }

    private static func verifySeams(_ mesh: PrismMesh) {
        func key(_ p: CGPoint) -> String { "\(p.x),\(p.y)" }
        var edges = [String: Int]()
        var corners = Set<String>()
        for face in mesh.faces {
            for (a, b) in [(face.a, face.b), (face.b, face.c), (face.c, face.a)] {
                let edge = [key(a), key(b)].sorted().joined(separator: "/")
                edges[edge, default: 0] += 1
                corners.insert(key(a))
            }
        }
        precondition(corners.count == 18)
        precondition(edges.count == 48 && edges.values.allSatisfy { $0 == 2 })
    }
}
