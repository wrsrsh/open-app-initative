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
    var waveSeconds: Double? = nil

    var body: some View {
        let setting: MicaPose.Setting = salute ? .salute : hovering ? .stage : .flight
        let pose = MicaPose(setting: setting, time: time, speaking: speaking, waveSeconds: waveSeconds)
        Canvas { context, size in
            let scale = min(size.width / pose.width, size.height / pose.height)
            context.translateBy(x: size.width / 2, y: size.height / 2 + pose.lift * scale)
            context.scaleBy(x: scale, y: scale)
            context.lanternMoth(pose)
        }
        .aspectRatio(pose.width / pose.height, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(hovering ? "Mica, a honey-colored moth with folded wings" : "Mica, a honey-colored moth with mint wings")
    }
}

// Mica carries the same scarf, antennae and wing markings from the theatre
// into the valley. Only the wings unfurl when there is space to fly.
private extension GraphicsContext {
    func lanternMoth(_ pose: MicaPose) {
        let gold = [0xffed97, 0xffac4c, 0xd65c36]
        let ocean = [0x99fff3, 0x18d8ce, 0x04788c]
        for side in [-1.0, 1.0] {
            var half = self
            half.scaleBy(x: side, y: 1)
            if pose.setting == .flight {
                half.openWing(beat: pose.beat)
            } else {
                var wing = half
                wing.translateBy(x: 35, y: 31)
                let angle = pose.setting == .salute ? -15 + pose.beat * 4 : 4 + pose.beat * 2
                wing.rotate(by: .degrees(angle))
                wing.spot(35, 16, 69, 170, [0xffdd83, 0xff9b42, 0xc65330])
                wing.spot(36, 18, 54, 146, [0xffdf97, 0xffab50, 0xe9743d])
                wing.spot(39, 60, 25, 34, [0xffffea, 0xffdb73, 0xe59548])
                wing.spot(27, 77, 13, 17, ocean)
                wing.spot(47, 30, 11, 12, [0xfffbe6, 0xffc44d])
            }
            var foot = half
            foot.translateBy(x: 22, y: 113)
            foot.rotate(by: .degrees(4 * sin(pose.clock * 2.6 + side) + 5 * pose.wave))
            foot.spot(0, 15, 35, 68, gold)
            foot.spot(5, 47, 45, 25, [0xffcc73, 0xf28745, 0xa74534])
            foot.spot(13, 43, 13, 7, [0xffeba4, 0xffbd66])
        }

        spot(0, 66, 110, 151, gold)
        spot(0, 54, 89, 110, [0xfff394, 0xffcb64, 0xf48b3f])
        spot(0, 62, 65, 27, [0xfff6a5, 0xffdf7e, 0xffae4d])
        spot(0, 92, 47, 17, [0xffef94, 0xffd262, 0xffab41])
        for side in [-1.0, 1.0] {
            var half = self
            half.scaleBy(x: side, y: 1)
            half.sleeve(pose.arm(onRight: side > 0))
        }
        var ribbon = self
        ribbon.translateBy(x: -49, y: 5)
        ribbon.rotate(by: .degrees(31 + pose.beat * 4))
        ribbon.spot(0, 19, 20, 57, ocean)
        spot(0, 5, 122, 46, [0x76ede4, 0x0fbfbf, 0x075e78])
        spot(0, -4, 115, 37, ocean)
        spot(-39, 12, 17, 17, [0xfffbe6, 0xffc44d, 0xe87441])
        face(pose)
    }

    func openWing(beat: Double) {
        var wing = self
        wing.translateBy(x: 38, y: 15)
        wing.rotate(by: .degrees(4 * beat))
        wing.scaleBy(x: 0.97 + beat * 0.03, y: 1)
        var shape = Path()
        shape.move(to: .zero)
        shape.addCurve(to: CGPoint(x: 126, y: -104),
                       control1: CGPoint(x: 17, y: -40), control2: CGPoint(x: 85, y: -132))
        shape.addCurve(to: CGPoint(x: 88, y: 12),
                       control1: CGPoint(x: 174, y: -66), control2: CGPoint(x: 138, y: -1))
        shape.addCurve(to: CGPoint(x: 75, y: 95),
                       control1: CGPoint(x: 133, y: 20), control2: CGPoint(x: 133, y: 85))
        shape.addCurve(to: .zero, control1: CGPoint(x: 36, y: 102), control2: CGPoint(x: 10, y: 67))
        shape.closeSubpath()
        let color = Gradient(colors: [.orbit(0xf5fff1), .orbit(0x9ff2d2), .orbit(0x42d8cc), .orbit(0x0d84a8)])
        wing.fill(shape, with: .linearGradient(color, startPoint: CGPoint(x: 99, y: -110), endPoint: CGPoint(x: 53, y: 106)))
        wing.stroke(shape, with: .color(.white.opacity(0.55)), lineWidth: 2.5)
        wing.clip(to: shape)
        var veins = Path()
        veins.move(to: .zero)
        veins.addQuadCurve(to: CGPoint(x: 127, y: -67), control: CGPoint(x: 58, y: -25))
        veins.move(to: .zero)
        veins.addQuadCurve(to: CGPoint(x: 106, y: 15), control: CGPoint(x: 50, y: 1))
        veins.move(to: .zero)
        veins.addQuadCurve(to: CGPoint(x: 75, y: 97), control: CGPoint(x: 56, y: 43))
        wing.stroke(veins, with: .color(.white.opacity(0.35)), lineWidth: 4)
        wing.spot(100, -63, 56, 58, [0xffffff, 0xffec9a, 0xefad55])
        wing.spot(100, -63, 31, 32, [0xc1ffed, 0x36cdbb, 0x089494])
        wing.spot(118, -20, 14, 15, [0xfffcee, 0xffefad])
        wing.spot(88, 52, 28, 32, [0xfefef1, 0xb9f5d2, 0x6ad9c2])
    }

    func sleeve(_ arm: MicaPose.Arm) {
        var line = Path()
        line.move(to: arm.shoulder)
        line.addLine(to: arm.elbow)
        line.addLine(to: arm.hand)
        let shadow = StrokeStyle(lineWidth: 34, lineCap: .round, lineJoin: .round)
        stroke(line, with: .color(.orbit(0xc96c39)), style: shadow)
        let warm = Gradient(colors: [.orbit(0xffdb79), .orbit(0xffb24f), .orbit(0xef773f)])
        stroke(line, with: .linearGradient(warm, startPoint: arm.shoulder, endPoint: arm.hand),
               style: StrokeStyle(lineWidth: 31, lineCap: .round, lineJoin: .round))
        var rim = self
        rim.translateBy(x: 6, y: -4)
        rim.stroke(line, with: .color(.orbit(0xffdf88).opacity(0.40)),
               style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
        spot(arm.hand.x, arm.hand.y, 34, 34, [0xffd170, 0xff9c46, 0xe66938])
    }

    func face(_ pose: MicaPose) {
        let plum = [0x475678, 0x322448, 0x21172e]
        let cocoa = [0x7c4f42, 0x3d2930]
        var face = self
        face.translateBy(x: 0, y: -75)
        face.rotate(by: .degrees(pose.lean))
        for side in [-1.0, 1.0] {
            var half = face
            half.scaleBy(x: side, y: 1)
            let x = 46 + 3 * pose.beat
            var whisker = Path()
            whisker.move(to: CGPoint(x: 27, y: -49))
            whisker.addQuadCurve(to: CGPoint(x: x, y: -82), control: CGPoint(x: 16, y: -80))
            half.stroke(whisker, with: .color(.orbit(0xffcd61)),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round))
            half.spot(x, -82, 25, 25, [0xfffded, 0xffc881, 0xf58176])
            half.spot(x, -82, 15, 15, [0x99fff3, 0x18d8ce, 0x04788c])
        }
        face.spot(0, 0, 163, 133, [0xffed8e, 0xffac4e, 0xc35638])
        face.spot(0, -8, 156, 111, [0xfff6ae, 0xffdf67, 0xffac52])
        for side in [-1.0, 1.0] {
            let x = side * 27
            face.spot(side * 49, 7, 24, 12, [0xffae86, 0xff7c5f])
            face.spot(x, -35 - pose.wave * 3, 20, 6, cocoa)
            let pupil = x + pose.lean * 0.45
            if pose.eyes > 0.25 {
                face.spot(x, -13, 31, 32 * pose.eyes, [0xffffff, 0xfffce0])
            }
            face.spot(pupil, -14, 20, max(3, 24 * pose.eyes), plum)
            if pose.eyes > 0.7 { face.spot(pupil - 4, -20, 6, 7, [0xffffff, 0xeefcf4]) }
        }
        if pose.mouth > 3 {
            face.spot(0, 11, 21, pose.mouth, plum)
            if pose.mouth > 8 {
                face.spot(0, 10 + pose.mouth * 0.29, 14, pose.mouth * 0.26, [0xfba1a2, 0xef685f])
            }
        } else {
            var smile = Path()
            smile.move(to: CGPoint(x: -10, y: 7))
            smile.addQuadCurve(to: CGPoint(x: 10, y: 7), control: CGPoint(x: 0, y: 17))
            face.stroke(smile, with: .color(.midnight), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
    }
}
