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
    var angle: Double = 0
    var body: some View {
        ZStack {
            Ellipse().fill(Color.orbit(0x8ebdff)).opacity(0.55).blur(radius: 39)
            Rectangle()
                .fill(LinearGradient(colors: [.white, .orbit(0xb5ecff), .orbit(0x886dfc)],
                                     startPoint: .top, endPoint: .bottom))
                .opacity(0.35)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .scaleEffect(0.67)
                .rotationEffect(.degrees(37 + 23 * sin(time * 0.37 + angle * .pi / 180)))
                .blur(radius: 2)
            Canvas { c, s in
                let scale = min(s.width / 330, s.height / 365)
                c.translateBy(x: s.width / 2, y: s.height / 2)
                c.scaleBy(x: scale, y: scale)
                let apex = CGPoint(x: 15 * sin(time / 2), y: -172)
                let base = CGPoint(x: -6, y: 166)
                let turn = time * 0.21 + angle * .pi / 180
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
                        let hue = pink ? 0.886 : 0.494
                        let light = (cos(a + 2.8) + 1) * 0.5
                        func tint(_ saturation: Double, _ brightness: Double) -> Color {
                            Color(hue: hue + light * 0.052, saturation: saturation,
                                  brightness: min(1, brightness + light * 0.24)).opacity(front ? 0.78 : 0.53)
                        }
                        c.shard(apex, p, q, tint(0.082, 0.98))
                        c.shard(p, r, q, tint(pink ? 0.32 : 0.18, 0.83))
                        c.shard(r, t, q, tint(pink ? 0.46 : 0.21, 0.70))
                        c.shard(r, base, t, tint(pink ? 0.51 : 0.27, 0.56))
                    }
                }
            }
            .overlay(alignment: .top) {
                Circle().fill(.white.opacity(0.87)).scaleEffect(0.42).blur(radius: 25)
                    .offset(y: -26).allowsHitTesting(false)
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
    var hovering = false
    var salute = false
    var body: some View {
        Canvas { c, s in
            if hovering {
                let scale = min(s.width / (salute ? 294 : 252), s.height / 375)
                c.translateBy(x: s.width / 2, y: s.height / 2 + sin(time * 2) * 4 * scale)
                c.scaleBy(x: scale, y: scale)
                c.lanternMoth(time: time, speaking: speaking, salute: salute)
                return
            }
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
        }.aspectRatio(hovering ? (salute ? 0.79 : 0.675) : 1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hovering ? "Mica, a honey-colored moth with folded wings" : "Mica, a honey-colored moth with mint wings")
    }
}

// Mica glides with open upper wings in the valley and folds them into a
// lantern-like silhouette while hovering on the small theatre stage.
private extension GraphicsContext {
    func lanternMoth(time: Double, speaking: Bool, salute: Bool) {
        let plum = [0x475678, 0x322448, 0x21172e]
        let gold = [0xffe982, 0xffab51, 0xda593b]
        let teal = [0x80f6e1, 0x13cfca, 0x047583]
        let cocoa = [0x7c4f42, 0x3d2930]
        let beat = sin(time * 3.7)
        let head = sin(time * 1.4)
        let flutter = salute ? -18.0 + beat * 5 : 7.0 + beat * 2
        for side in [-1.0, 1.0] {
            var half = self
            half.scaleBy(x: side, y: 1)
            var blade = half
            blade.translateBy(x: 33, y: 20)
            blade.rotate(by: .degrees(flutter))
            blade.spot(36, 24, 69, 170, [0xffcb6d, 0xff9749, 0xcf6332])
            blade.spot(39, 25, 47, 136, [0xffd983, 0xffab50, 0xed793c])
            blade.spot(41, 59, 24, 33, [0xf9ffe9, 0xf5d56f, 0xe18a42])
            blade.spot(29, 80, 12, 18, teal)
            var arm = half
            arm.translateBy(x: 35, y: 32)
            arm.rotate(by: .degrees(salute ? 145 + side * beat * 8 : 29 + beat * 7))
            arm.spot(0, 39, 27, 89, gold)
            arm.spot(0, 79, 29, 28, gold)
            var foot = half
            foot.translateBy(x: 22, y: 116)
            foot.rotate(by: .degrees(5 * sin(time * 2.6 + side)))
            foot.spot(0, 14, 32, 60, gold)
            foot.spot(5, 39, 43, 22, [0xffbf67, 0xe37a43, 0x9f4637])
        }
        spot(0, 66, 102, 152, gold)
        spot(0, 45, 84, 104, [0xfff394, 0xffba56, 0xf88640])
        spot(0, 64, 52, 28, [0xffffbe, 0xffd662, 0xffad41])
        spot(0, 4, 118, 47, teal)
        spot(0, -6, 110, 34, teal)
        spot(-34, 11, 16, 16, [0xfffbe6, 0xffc44d, 0xe87441])

        var face = self
        face.translateBy(x: 0, y: -75)
        face.rotate(by: .degrees(3 * head))
        for side in [-1.0, 1.0] {
            var half = face
            half.scaleBy(x: side, y: 1)
            var whisker = Path()
            whisker.move(to: CGPoint(x: 27, y: -49))
            whisker.addQuadCurve(to: CGPoint(x: 46 + 3 * beat, y: -86),
                                 control: CGPoint(x: 17, y: -82))
            half.stroke(whisker, with: .color(.orbit(0xffcd61)),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round))
            half.spot(46 + 3 * beat, -86, 24, 24, [0xfffded, 0xffc881, 0xf58176])
            half.spot(46 + 3 * beat, -86, 14, 14, teal)
        }
        face.spot(0, 0, 163, 133, [0xffed8e, 0xffac4e, 0xc35638])
        face.spot(0, -8, 156, 111, [0xfff6ae, 0xffdf67, 0xffac52])
        let blink = sin(time * 2.4) > 0.987 ? 0.08 : 1.0
        for side in [-1.0, 1.0] {
            let x = side * 27
            face.spot(side * 49, 7, 24, 12, [0xffae86, 0xff7c5f])
            face.spot(x, -35 - head, 20, 6, cocoa)
            if blink == 1 { face.spot(x, -13, 31, 32, [0xffffff, 0xfffce0]) }
            face.spot(x + 2 * head, -15, 19, 24 * blink, plum)
            if blink == 1 { face.spot(x - 2, -20, 6, 7, [0xffffff, 0xeefcf4]) }
        }
        if speaking {
            let height = 10 + 8 * sin(time * 12)
            face.spot(0, 11, 21, height, plum)
            if height > 8 { face.spot(0, 10 + height * 0.29, 14, height * 0.26, [0xfba1a2, 0xef685f]) }
        } else {
            var smile = Path()
            smile.move(to: CGPoint(x: -10, y: 7))
            smile.addQuadCurve(to: CGPoint(x: 10, y: 7), control: CGPoint(x: 0, y: 17))
            face.stroke(smile, with: .color(.midnight), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
    }
}
