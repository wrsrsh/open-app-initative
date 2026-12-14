import SwiftUI

/// Original side elevations. Profiles and accents distinguish aircraft
/// families. They do not depict a particular operator, livery or seat plan.
struct AirframeIllustration: View {
    var type: String
    var neutral = false

    var body: some View {
        Canvas { graphics, size in
            let scale = min(size.width / 350, size.height / 92)
            guard scale > 0 else { return }
            graphics.translateBy(x: (size.width - 350 * scale) / 2, y: (size.height - 92 * scale) / 2)
            graphics.scaleBy(x: scale, y: scale)
            if let profile = AirframeProfile(model: type) {
                AirframePainter(profile: profile, neutral: neutral).draw(in: &graphics)
            } else {
                // No model in the catalog. Use a generic symbol rather than
                // assigning a specific body or engine configuration.
                let mark = Image(systemName: "airplane").resizable()
                graphics.draw(mark, in: CGRect(x: 151, y: 22, width: 48, height: 48))
            }
        }
        .aspectRatio(350.0 / 92, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct AirframePainter {
    let profile: AirframeProfile
    let neutral: Bool
    private let metal = Color(red: 0.37, green: 0.41, blue: 0.48)
    private let carbon = Color(red: 0.075, green: 0.105, blue: 0.15)
    private let pearl = Color(red: 0.89, green: 0.92, blue: 0.95)
    private var colors: (Color, Color, Color) {
        if neutral { return (.white, pearl, metal) }
        switch profile {
        case .a380, .b747:
            return (Color(red: 1.00, green: 0.74, blue: 0.20), Color(red: 0.97, green: 0.22, blue: 0.24),
                    Color(red: 0.30, green: 0.09, blue: 0.44))
        case .a220, .a320, .a321, .a350:
            return (Color(red: 0.58, green: 0.97, blue: 0.86), Color(red: 0.00, green: 0.62, blue: 0.76),
                    Color(red: 0.04, green: 0.18, blue: 0.39))
        case .b737, .b757:
            return (Color(red: 1.00, green: 0.89, blue: 0.42), Color(red: 0.98, green: 0.44, blue: 0.10),
                    Color(red: 0.58, green: 0.14, blue: 0.10))
        case .b767, .b777, .b787:
            return (Color(red: 0.40, green: 0.80, blue: 0.99), Color(red: 0.13, green: 0.36, blue: 0.88),
                    Color(red: 0.20, green: 0.10, blue: 0.40))
        }
    }

    private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private func polygon(_ points: [CGPoint]) -> Path {
        var p = Path()
        p.addLines(points)
        p.closeSubpath()
        return p
    }

    func draw(in g: inout GraphicsContext) {
        let (light, accent, dark) = colors
        let top = profile.crown + (profile == .a220 ? 1.25 : 0)
        let bottom: CGFloat = 62
        let tall = profile.deck == .double
        let hump = profile.deck == .upperNose
        let cockpit: CGFloat = hump ? 32 : tall ? 39 : top + 7
        let center: CGFloat = tall ? 47 : top + (bottom - top) * 0.39
        let tailY: CGFloat = tall ? 1 : profile == .b757 || profile == .a220 ? 10 : profile == .b787 ? 8 : 5

        if neutral { cloudBank(in: &g) }
        let fin = polygon([point(253, top + 6), point(272, top - 3), point(305, tailY + 1),
                           point(323, tailY), point(307, 43)])
        g.fill(fin, with: .linearGradient(Gradient(colors: [light, accent, dark]),
                                         startPoint: point(287, tailY), endPoint: point(306, 42)))
        g.stroke(fin, with: .color(metal.opacity(0.50)), lineWidth: 0.52)
        let pattern = polygon([point(281, top - 3), point(318, 12), point(316, 18), point(270, top + 4)])
        g.fill(pattern, with: .color((neutral ? Color.white : light).opacity(neutral ? 0.19 : 0.9)))
        let rudder = polygon([point(314, tailY + 1), point(322, tailY + 1), point(307, 42), point(293, 40)])
        g.fill(rudder, with: .color(carbon.opacity(0.10)))
        g.stroke(rudder, with: .color(carbon.opacity(0.27)), lineWidth: 0.36)

        // Vary the upper contour itself, including the forward upper deck.
        var hull = Path()
        hull.move(to: point(5, 53))
        hull.addQuadCurve(to: point(15, cockpit + 4), control: point(7, max(49, cockpit + 5)))
        hull.addCurve(to: point(50, hump ? 23 : top), control1: point(22, cockpit - 4),
                      control2: point(30, hump ? 23 : top))
        if hump {
            hull.addLine(to: point(102, 23))
            hull.addCurve(to: point(162, top), control1: point(131, 23), control2: point(129, top))
        }
        hull.addLine(to: point(258, top))
        hull.addCurve(to: point(341, 46), control1: point(287, top), control2: point(302, 42))
        hull.addCurve(to: point(267, bottom), control1: point(324, 51), control2: point(294, bottom))
        hull.addLine(to: point(44, bottom))
        hull.addCurve(to: point(5, 53), control1: point(21, bottom), control2: point(5, 60))
        hull.closeSubpath()
        g.fill(hull, with: .linearGradient(Gradient(colors: [pearl, .white, .white, pearl,
                                                             Color(white: 0.76), Color(white: 0.54)]),
                                          startPoint: point(0, hump ? 23 : top), endPoint: point(0, bottom)))
        g.stroke(hull, with: .color(metal.opacity(0.57)), lineWidth: 0.58)

        if !neutral {
            var sweep = Path()
            sweep.move(to: point(244, 62))
            sweep.addCurve(to: point(311, 39.6), control1: point(290, 60), control2: point(282, 41))
            sweep.addLine(to: point(339, 46))
            sweep.addCurve(to: point(259, 61.5), control1: point(308, 55), control2: point(289, 62))
            sweep.closeSubpath()
            g.fill(sweep, with: .linearGradient(Gradient(colors: [light, accent, dark]),
                                               startPoint: point(267, 56), endPoint: point(319, 40)))
        }

        let glass = polygon([point(15, cockpit + 4), point(21, cockpit - 1), point(33, cockpit - 1),
                             point(35, cockpit + 3), point(30, cockpit + 4), point(18, cockpit + 5)])
        if profile == .a350 || profile == .a220 {
            let mask = CGRect(x: 16.5, y: cockpit - 1.7, width: 21, height: 6.6)
            g.fill(Path(roundedRect: mask, cornerRadius: 3.3), with: .color(carbon.opacity(0.84)))
        }
        g.fill(glass, with: .linearGradient(Gradient(colors: [metal, carbon]), startPoint: point(24, cockpit - 1),
                                           endPoint: point(24, cockpit + 4)))
        for i in 0..<3 {
            let x = 21 + CGFloat(i) * 4.4
            let d = CGFloat(i) - 0.8
            g.fill(polygon([point(x, cockpit - 1), point(x + 0.62, cockpit - 1),
                            point(x + d + 0.62, cockpit + 4), point(x + d, cockpit + 4)]), with: .color(.white))
        }
        let doors: [CGFloat] = tall ? [44, 100, 157, 224, 270] : [44, 112, 192, 270]
        windowRow(in: &g, y: center, start: 51, end: 266, doors: doors)
        if tall || hump {
            windowRow(in: &g, y: hump ? 31 : 33, start: 53, end: hump ? 107 : 263,
                      doors: hump ? [44] : [44, 112, 203, 262])
        }
        let fairing = polygon([point(289, 46), point(341, 37), point(346, 37), point(309, 50)])
        g.fill(fairing, with: .linearGradient(Gradient(colors: [.white, metal, carbon]),
                                             startPoint: point(316, 39), endPoint: point(317, 51)))
        g.stroke(fairing, with: .color(metal.opacity(0.64)), lineWidth: 0.6)
        wing(in: &g)
        if tall || hump { engine(in: &g, x: 167, y: 65, radius: profile.engineRadius * 0.92) }
        engine(in: &g, x: tall || hump ? 107 : 117, y: 67, radius: profile.engineRadius)
    }

    private func windowRow(in g: inout GraphicsContext, y: CGFloat, start: CGFloat,
                           end: CGFloat, doors: [CGFloat]) {
        let spacing: CGFloat = [.a220, .a320, .b737].contains(profile) ? 5.4 : 4.2
        let glass = GraphicsContext.Shading.linearGradient(Gradient(colors: [carbon, metal]),
                                                            startPoint: point(0, y - 2), endPoint: point(0, y + 2))
        for x in stride(from: start, through: end, by: spacing) where doors.allSatisfy({ abs($0 - x) > 4.5 }) {
            let rect = CGRect(x: x - 1.1, y: y - 1.7, width: 2.2, height: 3.4)
            let window = Path(roundedRect: rect, cornerRadius: 1.05)
            g.fill(window, with: glass)
            g.stroke(window, with: .color(.white.opacity(0.84)), lineWidth: 0.27)
        }
        for x in doors {
            let rect = CGRect(x: x - 2.6, y: y - 4.2, width: 5.2, height: 11.5)
            let door = Path(roundedRect: rect, cornerRadius: 1.1)
            g.stroke(door, with: .color(metal.opacity(0.9)), lineWidth: 0.58)
            let port = CGRect(x: x - 0.8, y: y - 1.6, width: 1.6, height: 2.5)
            g.fill(Path(roundedRect: port, cornerRadius: 0.6), with: .color(metal))
            let handle = CGRect(x: x - 1.4, y: y + 2.9, width: 2.8, height: 0.6)
            g.fill(Path(roundedRect: handle, cornerRadius: 0.2), with: .color(carbon.opacity(0.54)))
        }
    }

    private func wing(in g: inout GraphicsContext) {
        let end: CGFloat = profile.sweptWing ? 267 : 230
        let rise: CGFloat = profile.sweptWing ? 28 : 36
        var plan = Path()
        plan.move(to: point(103, 55))
        plan.addQuadCurve(to: point(205, 42), control: point(150, 53))
        plan.addQuadCurve(to: point(end, rise), control: point(end - 8, rise + 4))
        plan.addLine(to: point(end + 3, rise))
        plan.addCurve(to: point(167, 62), control1: point(end - 8, rise + 11), control2: point(180, 57))
        plan.addLine(to: point(129, 62))
        plan.closeSubpath()
        g.fill(plan, with: .linearGradient(Gradient(colors: [pearl, metal, carbon]),
                                          startPoint: point(144, 46), endPoint: point(146, 65)))
        g.stroke(plan, with: .color(metal.opacity(0.86)), lineWidth: 0.46)
        var edge = Path()
        edge.move(to: point(106, 55))
        edge.addQuadCurve(to: point(205, 42), control: point(151, 53))
        edge.addQuadCurve(to: point(end, rise), control: point(end - 8, rise + 4))
        g.stroke(edge, with: .color(.white.opacity(0.87)), lineWidth: 1.0)
        if !profile.sweptWing {
            let endcap = polygon([point(end - 10, rise + 4), point(end + 1, rise - 8),
                                  point(end + 4, rise - 8), point(end + 3, rise)])
            g.fill(endcap, with: .linearGradient(Gradient(colors: [colors.0, colors.2]),
                                                startPoint: point(end, rise - 7), endPoint: point(end, rise + 2)))
        }
        for i in 0..<4 {
            let x = 161 + CGFloat(i) * 14
            let y = 59 - CGFloat(i) * 3.2
            let flap = polygon([point(x - 7, y), point(x + 10, y - 2), point(x + 14, y - 1), point(x + 2, y + 1)])
            g.fill(flap, with: .color(carbon.opacity(0.7)))
        }
    }

    private func engine(in g: inout GraphicsContext, x: CGFloat, y: CGFloat, radius r: CGFloat) {
        let (light, accent, dark) = colors
        let back = x + r * 3.5
        let mount = polygon([point(x + 11, y - 7), point(x + 33, y - 17),
                             point(x + 43, y - 15), point(x + 28, y)])
        g.fill(mount, with: .color(metal))
        let cone = polygon([point(back - 8, y - 5), point(back + 13, y - 2),
                            point(back + 11, y + 2), point(back - 8, y + 6)])
        g.fill(cone, with: .linearGradient(Gradient(colors: [metal, carbon, metal]),
                                          startPoint: point(0, y - 6), endPoint: point(0, y + 5)))
        var pod = Path()
        pod.move(to: point(x, y - r))
        pod.addCurve(to: point(back, y - 0.68 * r), control1: point(x + 14, y - r - 1),
                     control2: point(back - 8, y - 0.9 * r))
        if profile == .b787 {
            for step in 1...10 {
                let tooth = step.isMultiple(of: 2) ? back : back - 3
                pod.addLine(to: point(tooth, y - r * 0.68 + CGFloat(step) * r * 0.133))
            }
        } else {
            pod.addQuadCurve(to: point(back, y + r * 0.65), control: point(back + 2, y))
        }
        pod.addQuadCurve(to: point(x, y + r), control: point(x + 7, y + r + 1))
        pod.closeSubpath()
        g.fill(pod, with: .linearGradient(Gradient(colors: [light, accent, accent, dark, carbon]),
                                         startPoint: point(x, y - r), endPoint: point(x, y + r)))
        g.stroke(pod, with: .color(metal.opacity(0.57)), lineWidth: 0.5)
        let lip: CGFloat = neutral ? 2.7 : 3.5
        let intake = Path(ellipseIn: CGRect(x: x - lip, y: y - r, width: lip * 2, height: r * 2))
        g.fill(intake, with: .color(carbon))
        g.stroke(intake, with: .color(pearl), lineWidth: 1.26)
        for i in 0..<10 {
            let theta = CGFloat(i) * .pi / 5
            var vane = Path()
            vane.move(to: point(x, y))
            vane.addQuadCurve(to: point(x + (lip - 0.6) * cos(theta), y + (r - 0.8) * sin(theta)),
                              control: point(x + lip * 0.5 * cos(theta + 0.6), y + r * 0.6 * sin(theta + 0.6)))
            g.stroke(vane, with: .color(.white.opacity(0.4)), lineWidth: 0.4)
        }
        let cap = CGRect(x: x - 1.3, y: y - 1.6, width: 2.6, height: 3.2)
        g.fill(Path(ellipseIn: cap), with: .color(pearl))
    }

    private func cloudBank(in g: inout GraphicsContext) {
        for row in 0..<3 {
            let base = CGFloat(68 + row * 7)
            var bank = Path()
            bank.move(to: point(0, 92))
            bank.addLine(to: point(0, base))
            var x: CGFloat = 0
            for i in 0..<20 where x < 350 {
                let width = min(350 - x, CGFloat(18 + (i * 19 + row * 7) % 36))
                let height = CGFloat((i * 11 + row * 7) % 15)
                let endY = base + CGFloat((i * 3 + row * 7) % 8)
                bank.addCurve(to: point(x + width, endY),
                              control1: point(x + width * 0.28, base - height),
                              control2: point(x + width * 0.72, base - height * 0.42))
                x += width
            }
            bank.addLine(to: point(350, 92))
            bank.closeSubpath()
            g.fill(bank, with: .linearGradient(Gradient(colors: [metal.opacity(0.02), metal.opacity(0.12), .white.opacity(0)]),
                                               startPoint: point(0, base - 6), endPoint: point(0, 92)))
        }
    }
}
