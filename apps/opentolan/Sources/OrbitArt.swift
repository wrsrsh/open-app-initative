import SwiftUI

extension Color {
    static func orbit(_ value: Int) -> Color {
        Color(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }
    static let midnight = orbit(0x191b30)
    static let ivory = orbit(0xfbfaf3)
}

private struct SmallLights: View {
    var body: some View {
        Canvas { c, s in
            var seed: UInt64 = 137
            func number() -> Double {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return Double(seed >> 32) / Double(UInt32.max)
            }
            for _ in 0..<460 {
                let x = s.width * number()
                let y = s.height * number()
                let d = 0.55 + pow(number(), 5) * 1.75
                c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(.white.opacity(0.12 + number() * 0.5)))
            }
        }.accessibilityHidden(true)
    }
}

struct Night: View {
    var orbit = false
    var body: some View {
        ZStack {
            Color.orbit(orbit ? 0x19243e : 0x1c1d2c)
            SmallLights()
        }.ignoresSafeArea()
    }
}

struct SkyClock<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    var paused = false
    @ViewBuilder var content: (Double) -> Content
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: paused || reduce || phase != .active)) { tick in
            content(reduce ? 0 : tick.date.timeIntervalSinceReferenceDate)
        }
    }
}

private extension GraphicsContext {
    func spot(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ colors: [Int]) {
        let path = Path(ellipseIn: CGRect(x: x - w/2, y: y - h/2, width: w, height: h))
        let gradient = Gradient(colors: colors.map { Color.orbit($0) })
        fill(path, with: .radialGradient(gradient, center: CGPoint(x: x - w * 0.23, y: y - h * 0.3),
                                         startRadius: 0, endRadius: max(w, h) * 0.87))
    }
    func shard(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ color: Color) {
        var p = Path()
        p.move(to: a)
        p.addLine(to: b)
        p.addLine(to: c)
        p.closeSubpath()
        fill(p, with: .color(color))
        stroke(p, with: .color(color.opacity(0.75)), lineWidth: 0.55)
    }
}

struct LittlePlanet: View {
    var time: Double
    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [.cyan, .blue.opacity(0.65), .clear], center: .center, startRadius: 44, endRadius: 126))
            Canvas { c, s in
                let scale = min(s.width, s.height) / 230
                c.translateBy(x: s.width / 2, y: s.height / 2)
                c.scaleBy(x: scale, y: scale)
                c.rotate(by: .degrees(-15))
                c.spot(0, 0, 154, 154, [0x96fffc, 0x08dbe3, 0x0797ff, 0x0659c7, 0x51e6ff])
                // Project elliptical islands and cloud clusters on rotating latitude bands.
                for cloud in [false, true] {
                    for i in 0..<(cloud ? 10 : 18) {
                        let dist = cloud ? 94.0 : 76.0
                        let lat = sin(Double(i) * 6.99 + (cloud ? 2.3 : 0)) * 1.21
                        let lon = Double(i) * 2.39 + time * (cloud ? 0.17 : 0.105)
                        let z = cos(lat) * cos(lon)
                        if z < (cloud ? -0.45 : 0.02) { continue }
                        let x = dist * cos(lat) * sin(lon)
                        let y = dist * sin(lat)
                        var layer = c
                        layer.translateBy(x: x, y: y)
                        layer.rotate(by: .radians(atan2(y, x)))
                        layer.scaleBy(x: max(0.32, abs(z)), y: 1)
                        let land = i % 3 == 0 ? [0xfff463, 0xf49e16, 0xe16a0e] : [0xc4f758, 0x1bc979, 0x00835e]
                        let shades = cloud ? [0xffffff, 0xfffdf4, 0x93caff] : land
                        let r = cloud ? 10.0 : 19.0 + Double(i % 4)
                        layer.spot(0, 0, r * 1.55, r * 2.25, shades)
                        layer.spot(-3, r * 0.66, r * 1.13, r * 1.43, shades)
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore).accessibilityLabel("A small ocean planet with drifting clouds")
    }
}

struct StarPrism: View {
    var time: Double
    var pink: Bool
    var body: some View {
        ZStack {
            Ellipse().fill(pink ? Color.pink : .cyan).opacity(0.45).blur(radius: 38)
            Canvas { c, s in
                let scale = min(s.width / 330, s.height / 365)
                c.translateBy(x: s.width / 2, y: s.height / 2)
                c.scaleBy(x: scale, y: scale)
                let apex = CGPoint(x: 15 * sin(time / 2), y: -172)
                let base = CGPoint(x: -6, y: 166)
                let turn = time * 0.21
                func ring(_ i: Int, _ top: Bool) -> CGPoint {
                    let a = Double(i) * .pi / 4 + turn + (top ? 0 : 0.16)
                    let r = top ? 143.0 : 115.0
                    return CGPoint(x: cos(a) * r, y: (top ? -63 : 54) + sin(a) * (top ? 48 : 37))
                }
                for front in [false, true] {
                    for i in 0..<8 {
                        let a = (Double(i) + 0.5) * .pi / 4 + turn
                        if (sin(a) >= 0) != front { continue }
                        let p = ring(i, true), q = ring(i + 1, true)
                        let r = ring(i, false), t = ring(i + 1, false)
                        let hue = pink ? 0.938 : 0.508
                        let light = (cos(a + 2.8) + 1) * 0.5
                        func tint(_ saturation: Double, _ brightness: Double) -> Color {
                            Color(hue: hue + light * 0.052, saturation: saturation,
                                  brightness: min(1, brightness + light * 0.27)).opacity(front ? 0.9 : 0.6)
                        }
                        c.shard(apex, p, q, tint(0.11, 0.92))
                        c.shard(p, r, q, tint(0.21, 0.80))
                        c.shard(r, t, q, tint(0.28, 0.68))
                        c.shard(r, base, t, tint(0.32, 0.55))
                    }
                }
            }
            .shadow(color: .white.opacity(0.6), radius: 12, y: -10)
        }
        .aspectRatio(0.92, contentMode: .fit).accessibilityElement(children: .ignore)
        .accessibilityLabel("A floating \(pink ? "rose" : "sea glass") crystal")
    }
}

struct Mica: View {
    var time: Double
    var speaking = false
    var body: some View {
        Canvas { c, s in
            let ratio = min(s.width, s.height) / 340
            c.translateBy(x: s.width / 2, y: s.height / 2 + sin(time * 2) * 5)
            c.scaleBy(x: ratio, y: ratio)
            let coral = [0xffeca0, 0xff9657, 0xe84942]
            let warm = [0xfffae4, 0xffd276, 0xee804e]
            let dark = [0x55618d, 0x2c274c, 0x191532]
            let mint = [0xe7fff5, 0x81f3d9, 0x26bca5]
            for side in [-1.0, 1.0] {
                var half = c
                half.scaleBy(x: side, y: 1)
                half.spot(37, 134, 55, 34, coral)
                half.spot(39, -134, 23, 24, mint)
                var stem = Path()
                stem.move(to: CGPoint(x: 24, y: -97))
                stem.addQuadCurve(to: CGPoint(x: 39, y: -132), control: CGPoint(x: 18, y: -120))
                half.stroke(stem, with: .color(Color.orbit(0xffab65)), lineWidth: 6)
                var wing = half
                wing.translateBy(x: 54, y: 31)
                wing.rotate(by: .degrees(44 + 13 * cos(time * 3)))
                wing.spot(26, -27, 74, 122, mint)
                wing.spot(26, -45, 41, 58, [0xfffffa, 0xffeda3])
                wing.spot(54, 33, 73, 62, mint)
            }
            c.spot(0, 69, 135, 143, coral)
            c.spot(0, 76, 88, 93, warm)
            c.spot(0, 29, 149, 44, dark)
            c.spot(0, -37, 208, 157, warm)
            c.spot(0, -27, 176, 119, [0xfffef2, 0xfff8da, 0xffdc9b])
            let blink = sin(time * 2.4) > 0.989 ? 0.1 : 1.0
            for side in [-1.0, 1.0] {
                let x = side * 39
                c.spot(side * 57, -10, 30, 14, [0xffceb1, 0xff997e])
                c.spot(x, -38, 26, 36 * blink, dark)
                if blink == 1 { c.spot(x - 4, -47, 9, 10, [0xffffff, 0xfffaeb]) }
            }
            if speaking {
                c.spot(0, -12, 22, 14 + 8 * sin(time * 12), dark)
            } else {
                var smile = Path()
                smile.move(to: CGPoint(x: -11, y: -16))
                smile.addQuadCurve(to: CGPoint(x: 11, y: -16), control: CGPoint(x: 0, y: -5))
                c.stroke(smile, with: .color(.midnight), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            }
        }.aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore).accessibilityLabel("Mica, a honey-colored moth with mint wings")
    }
}
