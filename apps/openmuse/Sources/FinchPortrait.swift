import Foundation

/// A small natural-history illustration in ink and translucent washes. Each
/// profile has its own outline, mandible, iris, ear coverts and feather grain.
/// Coordinates are local to one 420 × 290 plate, independent of display size.
struct FinchPortrait: Sendable {
    enum Segment: Sendable {
        case move(Double, Double)
        case line(Double, Double)
        case curve(Double, Double, Double, Double, Double, Double)
        case close
    }
    typealias Trace = [Segment]

    enum Mask: Int, Sendable { case none, plumage, beak }

    struct Mark: Sendable {
        let path: Trace
        let mask: Mask
        let colors: [Int]
        let start: CGPoint
        let end: CGPoint
        let width: Double
        let opacity: Double
    }

    let head: Trace
    let bill: Trace
    let marks: [Mark]
    static let studies = (0..<4).map { FinchPortrait($0) }

    private static func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Trace {
        let k = 0.55228475
        let a = w * k
        let b = h * k
        return [.move(x - w, y),
                .curve(x - w, y - b, x - a, y - h, x, y - h),
                .curve(x + a, y - h, x + w, y - b, x + w, y),
                .curve(x + w, y + b, x + a, y + h, x, y + h),
                .curve(x - a, y + h, x - w, y + b, x - w, y), .close]
    }

    private init(_ species: Int) {
        let ink = 0x120F0A
        let ivory = 0xFFF9DE
        let base: [[Int]] = [
            [0x171C1A, 0x343637, 0x131317, 0x312E2D],
            [0x261E17, 0x45382D, 0x201C19, 0x3E352A],
            [0x353E33, 0x706942, 0x97814C, 0xE3C273],
            [0x454725, 0x84833B, 0xB4A735, 0xECC331]
        ]
        let crowns: [Trace] = [
            [.move(100, 126), .curve(125, 62, 167, 21, 242, 17),
             .curve(319, 12, 385, 58, 405, 127),
             .curve(388, 151, 369, 194, 362, 248),
             .curve(291, 229, 231, 247, 177, 278),
             .curve(169, 237, 136, 215, 101, 186), .close],
            [.move(87, 116), .curve(120, 52, 183, 8, 255, 24),
             .curve(324, 26, 368, 87, 386, 145),
             .curve(360, 162, 343, 194, 333, 247),
             .curve(273, 224, 209, 244, 167, 265),
             .curve(145, 214, 122, 207, 85, 178), .close],
            [.move(96, 141), .curve(108, 78, 153, 30, 234, 24),
             .curve(310, 16, 378, 68, 395, 145),
             .curve(360, 158, 344, 200, 341, 240),
             .curve(274, 224, 222, 251, 178, 270),
             .curve(139, 200, 127, 204, 93, 179), .close],
            [.move(128, 140), .curve(153, 42, 189, 18, 263, 28),
             .curve(337, 34, 370, 90, 389, 143),
             .curve(361, 170, 340, 203, 335, 248),
             .curve(299, 225, 227, 256, 189, 278),
             .curve(173, 224, 146, 206, 112, 184), .close]
        ]
        let mandibles: [Trace] = [
            [.move(4, 166), .curve(16, 136, 56, 98, 121, 77),
             .curve(144, 69, 154, 103, 146, 139),
             .curve(158, 157, 151, 191, 134, 216),
             .curve(102, 216, 44, 174, 4, 171), .close],
            [.move(21, 163), .curve(38, 119, 61, 101, 107, 91),
             .curve(132, 87, 137, 115, 133, 138),
             .curve(143, 149, 139, 185, 116, 199),
             .curve(86, 192, 39, 167, 21, 168), .close],
            [.move(13, 173), .curve(38, 139, 75, 127, 112, 110),
             .curve(132, 109, 143, 125, 136, 143),
             .curve(144, 150, 138, 173, 122, 186),
             .curve(75, 179, 44, 173, 13, 177), .close],
            [.move(5, 182), .curve(31, 151, 115, 121, 141, 122),
             .curve(155, 124, 165, 136, 155, 148),
             .curve(163, 158, 143, 177, 129, 182),
             .curve(76, 170, 45, 178, 5, 185), .close]
        ]
        let face = crowns[species]
        let beak = mandibles[species]
        var result: [Mark] = []
        func wash(_ path: Trace, _ colors: [Int], from start: CGPoint, to end: CGPoint,
                  opacity: Double = 1, mask: Mask = .none) {
            result.append(Mark(path: path, mask: mask, colors: colors, start: start,
                               end: end, width: 0, opacity: opacity))
        }
        func draw(_ path: Trace, _ color: Int, _ width: Double = 0,
                  _ opacity: Double = 1, mask: Mask = .none) {
            result.append(Mark(path: path, mask: mask, colors: [color], start: .zero,
                               end: .zero, width: width, opacity: opacity))
        }
        var seed = UInt64(310_517 + 17_989 * species)
        func vary(_ limit: Double = 1) -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double(seed >> 32) / 4_294_967_296 * limit
        }

        let ex = [218.0, 192, 203, 220][species]
        let ey = [100.0, 104, 105, 112][species]
        let gold = species > 1
        wash(face, base[species], from: CGPoint(x: 258, y: 23), to: CGPoint(x: 207, y: 257))
        let ear: Trace = [.move(ex + 14, ey + 3),
                          .curve(269, 83, 318, 111, 365, 169),
                          .curve(370, 218, 276, 199, 211, 153), .close]
        draw(ear, gold ? 0x37341C : ink, 0, 0.34, mask: .plumage)
        let throat: Trace = [.move(111, 140), .curve(170, 164, 230, 217, 314, 190),
                             .curve(292, 239, 262, 252, 180, 284), .line(111, 218), .close]
        draw(throat, gold ? 0xFFDC6E : 0x8C7F61, 0, gold ? 0.42 : 0.15, mask: .plumage)
        let brow: Trace = [.move(120, 117), .curve(158, 60, 253, 34, 343, 96),
                           .curve(282, 82, 222, 52, 120, 117), .close]
        draw(brow, gold ? 0xFCE797 : 0xCAB899, 0, 0.26, mask: .plumage)

        // Group fine strands by glaze so a full plate is a few hundred
        // strokes in the graphics context instead of thousands of draws.
        for pass in 0..<24 {
            var quills = Trace()
            let broad = pass < 6
            let count = broad ? 128 : 185
            for _ in 0..<count {
                let x = 90 + vary(316)
                let y = 14 + vary(256)
                let slope = atan2(y - ey + 9, x - ex + 82)
                let angle = 0.24 + 0.77 * slope + vary(0.46) - 0.23
                let length = (broad ? 17.0 : 5.0) + vary(broad ? 43 : 28)
                let dx = cos(angle) * length
                let dy = sin(angle) * length
                let curl = 0.05 + vary(0.14)
                quills.append(.move(x, y))
                quills.append(.curve(x + dx * 0.22 - dy * curl, y + dy * 0.22 + dx * curl,
                                      x + dx * 0.76, y + dy * 0.76, x + dx, y + dy))
            }
            let shadow = pass % 3 != 1
            let color = shadow ? ink : (gold ? 0xFFF1B3 : 0xFFF4CD)
            let alpha = shadow ? (gold ? 0.24 : 0.52) : (gold ? 0.29 : 0.23)
            draw(quills, color, broad ? 3.5 : 0.53 + vary(0.67), broad ? alpha * 0.43 : alpha, mask: .plumage)
        }
        draw(face, ink, 1.05, 0.84)
        // Feather the nape and throat against the paper. Tangents follow
        // the actual silhouette, even where the crown turns sharply.
        var last = CGPoint.zero
        var edge = Trace()
        var detail = Trace()
        for (index, segment) in face.enumerated() {
            switch segment {
            case let .move(x, y): last = CGPoint(x: x, y: y)
            case let .curve(x1, y1, x2, y2, x3, y3):
                for _ in 0..<(index < 3 ? 165 : 240) {
                    let t = vary()
                    let u = 1 - t
                    let a = u * u * u
                    let b = 3 * u * u * t
                    let c = 3 * u * t * t
                    let d = t * t * t
                    let x = last.x * a + x1 * b + x2 * c + x3 * d
                    let y = last.y * a + y1 * b + y2 * c + y3 * d
                    let tx = u * u * (x1 - last.x) + 2 * u * t * (x2 - x1) + t * t * (x3 - x2)
                    let ty = u * u * (y1 - last.y) + 2 * u * t * (y2 - y1) + t * t * (y3 - y2)
                    let k = max(1, hypot(tx, ty))
                    let taper = min(1, min(t, u) * 16)
                    let trail = (tx >= 0 ? 1.0 : -1.0) * (3 + vary(10)) * taper
                    let span = (index > 2 ? 0.9 + vary(3.5) : 0.25 + vary(1.75)) * taper
                    let from = Segment.move(x - 5 * ty / k, y + 5 * tx / k)
                    let to = Segment.line(x + (span * ty + trail * tx) / k, y + (trail * ty - span * tx) / k)
                    if vary() < 0.62 {
                        edge.append(from)
                        edge.append(to)
                    } else {
                        detail.append(from)
                        detail.append(to)
                    }
                }
                last = CGPoint(x: x3, y: y3)
            default: break
            }
        }
        draw(edge, gold ? 0x4F411E : 0x1C1911, 0.82, 0.66)
        draw(detail, gold ? 0xD9B55B : 0x675F4D, 0.77, 0.65)
        // Horn ridges follow the curvature from each tip into the cheek.
        let bx = [4.0, 21, 13, 5][species]
        let by = [168.0, 165, 175, 183][species]
        let hinge = [149.0, 135, 140, 157][species]
        let depth = [69.0, 54, 37, 30][species]
        let mid = [142.0, 140, 147, 151][species]
        let horn = gold ? [0x211911, 0x79654E, 0xE6CA8B, 0x8A6947, 0x28221B] :
                           [0x211E18, 0xA07B55, 0xF0D999, 0xD9B874, 0x432E1D]
        wash(beak, horn, from: CGPoint(x: 81, y: mid - depth),
             to: CGPoint(x: 111, y: mid + depth))
        for layer in 0..<8 {
            var ridges = Trace()
            for _ in 0..<24 {
                let relative = vary(2) - 1
                let h = mid + depth * relative
                let y0 = by + vary(9) - 5
                ridges.append(.move(bx + vary(8), y0))
                ridges.append(.curve(43, h * 0.78 + y0 * 0.22, 98, h - 13, hinge + 5, h))
            }
            draw(ridges, layer % 3 == 0 ? ivory : ink, 0.25 + vary(0.95), 0.33, mask: .beak)
        }
        draw(beak, ink, 2.1)
        let seam: Trace = [.move(bx, by),
                           .curve(49, mid + 6, 99, mid - 12, hinge + 3, mid - 2),
                           .curve(101, mid - 6, 67, mid + 5, bx, by), .close]
        draw(seam, ink)
        draw([.move(bx + 4, by + 0.6), .curve(49, mid + 7, 94, mid - 3, hinge - 4, mid)],
             ivory, 1.7, 0.75, mask: .beak)
        draw(Self.oval(hinge - 26, mid - depth * 0.46, 12, 3), ink, 0, 0.82)
        draw(Self.oval(hinge - 25, mid - depth * 0.46 + 2.5, 9, 0.7), ivory, 0, 0.68)

        // Tapered small feathers interrupt the otherwise clean base of the
        // beak. Two subtly different rows keep the lower jaw distinct.
        for row in 0..<3 {
            var tuft = Trace()
            for _ in 0..<51 {
                let d = (vary(2) - 1) * depth
                let x = hinge - abs(d) * 0.27 - vary(4)
                let y = mid + d
                tuft.append(.move(x + 7 + vary(11), y + 4))
                tuft.append(.line(x - 2 - vary(10), y + vary(10) - 5))
            }
            draw(tuft, row == 2 ? (gold ? 0xE7CC73 : 0x696456) : ink, 1.2, row == 2 ? 0.51 : 0.70)
        }

        let radius = [16.8, 17.3, 16.8, 15.9][species]
        draw(Self.oval(ex, ey + 2, 29, 24), 0x181208, 0, 0.30)
        draw(Self.oval(ex, ey, radius + 4, radius + 3), 0x120E0B)
        draw(Self.oval(ex, ey + 0.7, radius + 1.5, radius + 1.4), gold ? 0xC89E49 : 0xC4A87F)
        let eye = Self.oval(ex, ey, radius, radius)
        wash(eye, [0x060503, 0x160D09, 0x78532A], from: CGPoint(x: ex, y: ey - 16),
             to: CGPoint(x: ex, y: ey + 15))
        draw(Self.oval(ex - 1.4, ey - 1, radius * 0.81, radius * 0.81), 0x050605)
        draw(Self.oval(ex - 6.6, ey - 7, 4.1, 3.3), 0xFFFFFF, 0, 0.96)
        draw(Self.oval(ex + 5.6, ey + 9.4, 1.9, 1.3), ivory, 0, 0.7)
        var ring = Trace()
        for i in 0..<53 {
            let a = Double(i) * .pi * 2 / 53
            let x = cos(a)
            let y = sin(a)
            let span = 22.1 + vary(7.5)
            ring.append(.move(ex + x * 19.4, ey + y * 18.8))
            ring.append(.line(ex + x * span + 2, ey + y * span))
        }
        draw(ring, gold ? 0xF6E2A0 : 0xDED0B2, 0.87, 0.40)
        draw([.move(ex - 27, ey + 4), .curve(ex - 13, ey + 34, ex + 24, ey + 27, ex + 31, ey + 3)],
             gold ? 0x49341D : ink, 2, 0.73)
        head = face
        bill = beak
        marks = result
    }
}
