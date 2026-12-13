import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xff) / 255,
                  green: Double(hex >> 8 & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
    static let ink = Color(hex: 0x29282c)
    static let paper = Color(hex: 0xfffdfc)
    static let milk = Color(hex: 0xf8f4f2)
    static let action = Color(hex: 0x0061e8)
    static let sunshine = Color(hex: 0xffe252)
    static let zest = Color(hex: 0xff7400)
    static let midnight = Color(hex: 0x070a29)
    static let indigoCard = Color(hex: 0x191d46)
}

extension Font {
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        let family = weight == .regular ? "DMSans-Regular" : (weight == .medium ? "DMSans-Medium" : "DMSans-Bold")
        let relative: Font.TextStyle = size >= 30 ? .largeTitle : size >= 21 ? .title2 : size >= 16 ? .body : .footnote
        return .custom(family, size: size, relativeTo: relative)
    }
}

/// Original drawings on a 360 × 240 artboard. Artwork crops from the center
/// instead of stretching faces on narrow cards and square thumbnails.
struct Artwork: View {
    let art: SceneArt
    var phase: Double
    init(_ art: SceneArt, phase: Double = 0) { self.art = art; self.phase = phase }

    var body: some View {
        Canvas { context, size in
            let ratio = max(size.width / 360, size.height / 240)
            context.translateBy(x: size.width * 0.5, y: size.height * 0.5)
            context.scaleBy(x: ratio, y: ratio)
            context.translateBy(x: -180, y: -120)
            Illustrator(g: context, phase: phase).draw(art)
        }
        .accessibilityHidden(true)
    }
}

private struct Illustrator {
    let g: GraphicsContext
    let phase: Double
    let ink: UInt32 = 0x251e33
    let cream: UInt32 = 0xfff3d8
    let gold: UInt32 = 0xffd340
    let orange: UInt32 = 0xff6a13
    var bob: CGFloat { 6 * sin(phase * 2 * .pi) }

    func c(_ code: UInt32) -> Color { Color(hex: code) }

    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
              _ radius: CGFloat, _ code: UInt32, _ opacity: Double = 1) {
        g.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius),
               with: .color(c(code).opacity(opacity)))
    }

    func background(_ code: UInt32) { rect(-2, -2, 364, 244, 0, code) }

    func sky(_ top: UInt32, _ bottom: UInt32) {
        g.fill(Path(CGRect(x: -2, y: -2, width: 364, height: 244)),
               with: .linearGradient(Gradient(colors: [c(top), c(bottom)]),
                                     startPoint: point(180, 0), endPoint: point(180, 240)))
    }

    func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat,
              _ code: UInt32, _ opacity: Double = 1) {
        let frame = CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry)
        g.fill(Path(ellipseIn: frame), with: .color(c(code).opacity(opacity)))
    }

    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ code: UInt32, _ opacity: Double = 1) {
        oval(x, y, r, r, code, opacity)
    }

    func line(_ points: [CGPoint], _ width: CGFloat, _ color: UInt32, _ opacity: Double = 1) {
        var path = Path()
        path.addLines(points)
        g.stroke(path, with: .color(c(color).opacity(opacity)),
                 style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    func curve(_ a: CGPoint, _ b: CGPoint, _ control: CGPoint, _ width: CGFloat,
               _ code: UInt32, _ opacity: Double = 1) {
        var path = Path()
        path.move(to: a)
        path.addQuadCurve(to: b, control: control)
        g.stroke(path, with: .color(c(code).opacity(opacity)),
                 style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    func polygon(_ points: [CGPoint], _ code: UInt32, _ opacity: Double = 1) {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        g.fill(path, with: .color(c(code).opacity(opacity)))
    }

    func hill(_ left: CGFloat, _ right: CGFloat, _ control: CGFloat, _ color: UInt32) {
        var path = Path()
        path.move(to: point(-2, left))
        path.addQuadCurve(to: point(362, right), control: point(180, control))
        path.addLine(to: point(362, 242))
        path.addLine(to: point(-2, 242))
        g.fill(path, with: .color(c(color)))
    }

    func sparkle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ code: UInt32, _ opacity: Double = 1) {
        let edges = [point(x, y - r), point(x + r, y), point(x, y + r), point(x - r, y), point(x, y - r)]
        var path = Path()
        path.move(to: edges[0])
        for corner in edges.dropFirst() {
            path.addQuadCurve(to: corner, control: point(x, y))
        }
        g.fill(path, with: .color(c(code).opacity(opacity)))
    }

    func smile(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ color: UInt32 = 0x2a2232, open: Bool = false) {
        for offset: CGFloat in [-8, 8] {
            let center = x + offset * s
            if open { oval(center, y, 2.2 * s, 3.5 * s, color) }
            else {
                curve(point(center - 4 * s, y), point(center + 4 * s, y),
                      point(center, y + 6 * s), 2.3 * s, color)
            }
        }
        curve(point(x - 18 * s, y + 5 * s), point(x + 18 * s, y + 5 * s),
              point(x, y + 22 * s), 2.8 * s, color)
    }

    func orb(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ base: UInt32, _ shade: UInt32, _ happy: Bool = true) {
        oval(x, y, r * 0.98, r, shade)
        oval(x + r * 0.07, y - r * 0.10, r * 0.91, r * 0.89, base)
        if happy { smile(x + r * 0.06, y - r * 0.27, r / 42) }
    }

    func cloud(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ code: UInt32) {
        rect(x - 43 * s, y - 10 * s, 86 * s, 20 * s, 10 * s, code)
        circle(x - 17 * s, y - 9 * s, 15 * s, code)
        circle(x + 7 * s, y - 13 * s, 22 * s, code)
    }

    func stars(_ code: UInt32 = 0xfff1cd) {
        for i in 0..<31 {
            let x = CGFloat((i * 109 + 25) % 350)
            let y = CGFloat((i * 73 + 17) % 180)
            if i % 6 == 0 { sparkle(x, y, 5 + CGFloat(i % 9), code, 0.86) }
            else { circle(x, y, 0.8 + CGFloat(i % 4) * 0.44, code, 0.70) }
        }
    }

    func tree(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ code: UInt32) {
        rect(x - 2 * s, y - 52 * s, 4 * s, 52 * s, 2, code)
        oval(x, y - 53 * s, 16 * s, 34 * s, code)
    }

    func draw(_ art: SceneArt) {
        switch art {
        case .glow:
            sky(0xff8b21, 0xf54d14)
            for i in -2...6 {
                let x = CGFloat(i * 69)
                line([point(x - 135, 247), point(x + 60, -6)], 28, 0xffb539, 0.27)
            }
            circle(180, 119, 94, 0xff7c94, 0.68)
            circle(180, 119, 79, 0xff98b7, 0.76)
            circle(180, 119, 65, 0xffb4bb)
            orb(180, 119 + bob, 52, 0xffdf23, 0xffc22c)
            sparkle(127, 64, 14, cream)
            sparkle(238, 162, 9, cream)
        case .dream:
            sky(0x28195a, 0x5942aa)
            stars(0xf6deff)
            circle(170, 100, 58, 0xffdb74)
            circle(191, 79, 53, 0x372477)
            cloud(230 - bob, 153, 1.36, 0x8063ce)
            cloud(77 + bob, 149, 0.86, 0xa48adf)
            hill(163, 161, 237, 0x382976)
            hill(237, 185, 164, 0x191f55)
        case .sunrise:
            sky(0xffde55, 0xffecac)
            circle(175, 136, 107 + bob, 0xffbe26)
            circle(175, 136, 82 + bob, 0xffa314)
            orb(175, 126 - bob, 61, 0xff7012, 0xef5015)
            cloud(50 + bob, 82, 0.73, 0xfff6cc)
            cloud(315 - bob, 109, 1.04, 0xfff6cc)
            hill(142, 188, 238, 0xffbc00)
            hill(222, 139, 194, 0xff7900)
        case .breath:
            background(0xffcf27)
            for (r, col) in [(121,0xffdb48 as UInt32),(93,0xffe67c),(69,0xfff1b8)] {
                circle(180, 119, CGFloat(r) + bob, col)
            }
            orb(180, 120, 43 + bob, 0xff7203, 0xf14d10)
            sparkle(102, 65, 13, cream)
            sparkle(263, 147, 19, cream)
        case .bubbles:
            background(0x154dc6)
            for i in 0..<16 {
                let x = CGFloat((i * 139 + 31) % 340)
                let y = CGFloat((i * 79 + 13) % 253)
                circle(x, y + bob, CGFloat(14 + i * 17 % 65), i % 2 == 0 ? 0x4796ed : 0x2770dc, 0.63)
            }
            circle(180, 120, 55 - bob, 0x80dbf0, 0.8)
            smile(180, 107, 1.4, 0x12397a)
        case .move:
            background(0xde5896)
            for i in 0..<10 {
                let x = CGFloat(i * 89 % 374)
                let y = CGFloat(i * 87 % 221)
                let r = CGFloat(19 + i * 17 % 41)
                polygon([point(x - r, y - r), point(x + r, y), point(x - r, y + r)], 0xffb7cb, 0.51)
            }
            orb(160, 118 - bob, 47, 0xffbe64, 0xff8941)
            curve(point(113, 157), point(204, 176), point(162, 182), 8, 0x7b225e)
        case .forest, .grove, .path:
            sky(0x74cfa3, 0xe2ef9c)
            circle(237, 65, 31, 0xffea76)
            hill(118, 39, 213, 0x3fba86)
            hill(88, 172, 100, 0x147d60)
            for i in 0..<9 {
                let x = CGFloat(i * 41 + 10)
                tree(x, 168 + CGFloat(i * 13 % 30), 0.57 + CGFloat(i * 13 % 8) / 13, 0x0a5747)
            }
            hill(141, 158, 212, 0x62af64)
            hill(199, 169, 162, 0x2e8f5b)
            if art == .path {
                curve(point(86, 238), point(243, 160), point(212, 186), 32, 0xffdb9a)
                curve(point(234, 163), point(202, 133), point(284, 137), 15, 0xffdb9a)
                orb(180, 154, 34, 0xff9c28, 0xff6916)
            } else {
                for i in 0..<11 {
                    sparkle(CGFloat(i * 97 % 360), CGFloat(i * 71 % 110 + 94), CGFloat(i % 5 + 3), 0xffec86)
                }
                if art == .grove {
                    line([point(165, 125), point(165, 72), point(211, 61), point(211, 114)], 8, cream)
                    oval(154, 128, 15, 11, cream)
                    oval(200, 117, 15, 11, cream)
                } else { orb(177, 122, 46, 0xffd845, 0xfaa51a) }
            }
        case .hill:
            sky(0x64c5f1, 0xf5eed3)
            cloud(63 - bob, 74, 1.1, cream)
            cloud(293 + bob, 104, 1.28, cream)
            circle(236, 50, 23, gold)
            hill(155, 118, 53, 0x309e81)
            hill(100, 174, 157, 0x87c94c)
            hill(211, 115, 100, 0x5faa58)
            oval(175, 191, 68, 13, 0x297c4d)
            orb(175, 137 - bob, 54, orange, 0xe74924)
            tree(303, 185, 1.35, 0x14604b)
            tree(32, 176, 0.85, 0x2f7a4a)
            for i in 0..<20 {
                circle(CGFloat((i * 37 + 3) % 360), CGFloat((i * 17) % 40 + 199), 2.5,
                       i % 3 == 0 ? 0xff906b : cream)
            }
        case .harbor, .train, .river, .evening:
            sky(art == .evening ? 0x894c92 : 0x1b236e, art == .evening ? 0xff9970 : 0x9486e3)
            stars()
            circle(228, 58, 29, 0xffe08e)
            hill(134, 97, 11, 0x51478e)
            hill(94, 140, 66, 0x32326d)
            rect(0, 139, 360, 106, 0, 0x343c88)
            for i in 0..<27 {
                let x = CGFloat(i * 131 % 360)
                let y = CGFloat(i * 23 % 90 + 144)
                rect(x + bob, y, CGFloat(10 + i * 7 % 31), 2.5, 1, i % 3 == 1 ? 0xf4b5cb : 0x8988d0, 0.76)
            }
            if art == .train {
                rect(0, 148, 360, 8, 0, 0x191641)
                for i in -1..<4 {
                    let x = CGFloat(i * 102 + 8) + bob
                    rect(x, 99, 98, 47, 8, 0xe86740)
                    rect(x, 108, 98, 23, 0, 0xffc85d)
                    for j in 0..<4 {
                        rect(x + 7 + CGFloat(j * 23), 111, 15, 16, 3, 0xffefb9)
                    }
                    for dx: CGFloat in [14, 82] { circle(x + dx, 143, 6, 0x15153d) }
                }
                tree(295, 230, 2.3, 0x191641)
                tree(52, 218, 1.62, 0x191641)
            } else if art == .harbor {
                for i in 0..<6 {
                    let x = CGFloat(i * 36 + 5)
                    let y = CGFloat(102 + i * 19 % 20)
                    rect(x, y, 30, 142 - y, 0, i % 2 == 0 ? 0xfc9c81 : 0x9480d6)
                    polygon([point(x-3, y), point(x+15, y-19), point(x+33, y)], 0x232255)
                    rect(x+7, y+5, 7, 9, 1, gold)
                    rect(x+20, y+5, 6, 9, 1, cream)
                }
                polygon([point(174, 187+bob), point(255, 187+bob), point(240, 201+bob), point(190, 201+bob)], 0x111439)
                polygon([point(211, 122+bob), point(211, 182+bob), point(176, 182+bob)], 0xfacb91)
                polygon([point(216, 136+bob), point(216, 182+bob), point(248, 182+bob)], 0xf9ede5)
            } else {
                for i in 0..<4 {
                    let y = CGFloat(155 + i * 15)
                    curve(point(-10, y), point(373, y + 8), point(136, y - 34 + bob), 5, 0xb699f2, 0.43)
                }
            }
        case .mug:
            sky(0x6ec1f0, 0xa5e2fc)
            cloud(63, 66, 0.95, 0xe3f6fb)
            cloud(293, 103, 1.04, 0xe3f6fb)
            hill(177, 154, 211, 0xffdf90)
            oval(185, 193, 84, 12, 0xf2ab51)
            circle(243, 126, 29, 0xffb812)
            circle(243, 126, 16, 0x90d5f8)
            rect(114, 76, 128, 114, 37, 0xffad14)
            rect(114, 73, 128, 106, 31, 0xffdc40)
            oval(178, 80, 64, 14, 0xfff5b4)
            oval(178, 82, 57, 10, 0x9e432a)
            smile(177, 125, 1.65)
            for i in 0..<3 {
                let x = CGFloat(i * 24 + 154)
                curve(point(x, 64), point(x+8, 31+bob), point(x-11, 51), 5, 0xffffff, 0.78)
            }
        case .cloud, .rain:
            sky(art == .rain ? 0x211d5c : 0x7bcbec, art == .rain ? 0x726cb4 : 0xc1eaf2)
            if art == .rain { stars() }
            cloud(185, 117 + bob, 2.3, art == .rain ? 0x9b93df : cream)
            for i in 0..<16 {
                let x = CGFloat((i * 57) % 176 + 97)
                let y = CGFloat((i * 27) % 62 + 152)
                line([point(x, y+bob), point(x-4, y+8+bob)], 4, art == .rain ? 0xb9defb : 0x1884d4)
            }
            smile(184, 93 + bob, 1.7)
        case .thought:
            background(0x72bfda)
            cloud(61, 65, 0.66, cream)
            cloud(284, 88, 0.83, cream)
            circle(186, 72, 38, gold)
            hill(109, 148, 144, 0x3d92ca)
            hill(186, 101, 82, 0x2476b5)
            hill(177, 147, 225, 0x1953ad)
            polygon([point(113, 143+bob), point(246, 143+bob), point(220, 166+bob), point(134, 166+bob)], 0xff7146)
            polygon([point(172, 58+bob), point(172, 138+bob), point(118, 138+bob)], cream)
            polygon([point(178, 80+bob), point(178, 138+bob), point(231, 138+bob)], 0xffdb73)
            for x: CGFloat in [86, 149, 257] {
                curve(point(x, 180), point(x+42, 184), point(x+20, 175), 4, 0x7acce6, 0.68)
            }
        case .blossom:
            background(0xff9fa3)
            for i in 0..<10 {
                let angle = Double(i) * .pi / 5 + phase * .pi / 12
                circle(180 + cos(angle)*63, 120 + sin(angle)*63, 31, 0xffd6bc)
            }
            orb(180, 120, 49, gold, 0xffaa25)
            sparkle(58, 65, 15, cream)
            sparkle(309, 184, 19, cream)
        case .book:
            sky(0x346ed6, 0x274aba)
            stars(0x9ac8f1)
            polygon([point(64, 87), point(170, 105), point(184, 199), point(58, 178)], orange)
            polygon([point(184, 106), point(293, 76), point(302, 170), point(184, 199)], orange)
            polygon([point(74, 74), point(182, 95), point(182, 186), point(76, 162)], cream)
            polygon([point(182, 95), point(281, 66), point(285, 152), point(182, 186)], 0xffddbe)
            for i in 0..<4 {
                let y = CGFloat(99 + i * 14)
                line([point(94, y), point(159, y+13)], 3, 0xa66c5e, 0.58)
                line([point(205, y+9), point(264, y-7)], 3, 0xa66c5e, 0.58)
            }
            sparkle(181, 52+bob, 38, gold)
        case .starlight, .radiance:
            let dark = art == .starlight
            sky(dark ? 0x22145c : 0x00432e, dark ? 0x4a1c94 : 0x13854f)
            for i in 0..<6 {
                let r = CGFloat(200 - 29 * i)
                let color: UInt32 = dark ? 0x3883de : 0x56cf8a
                var p = Path()
                p.move(to: point(180, 120 - r))
                p.addQuadCurve(to: point(180+r, 120), control: point(180+0.32*r, 120-0.32*r))
                p.addQuadCurve(to: point(180, 120+r), control: point(180+0.32*r, 120+0.32*r))
                p.addQuadCurve(to: point(180-r, 120), control: point(180-0.32*r, 120+0.32*r))
                p.addQuadCurve(to: point(180, 120-r), control: point(180-0.32*r, 120-0.32*r))
                g.fill(p, with: .color(c(color).opacity(0.12)))
            }
            if dark { stars(0xa7dbff) }
            sparkle(180, 120, 50 + bob, dark ? 0x85d6ff : gold)
            sparkle(180, 120, 20 + bob, cream)
        case .bell:
            background(0xffb326)
            for index in 0..<5 {
                let r = CGFloat(125 - 17 * index)
                circle(180, 117, r+bob, index % 2 == 0 ? 0xffdc5c : 0xffc243)
            }
            circle(180, 166, 13, 0xc44038)
            oval(180, 113, 48, 57, 0xf26731)
            rect(122, 144, 116, 20, 10, 0xec5324)
            smile(181, 110, 1.32)
            sparkle(249, 58, 20, cream)
        case .hands:
            background(0xea6497)
            for i in 0..<2 {
                let x: CGFloat = i == 0 ? 95 : 190
                let y = i == 0 ? 0 : bob + 16
                let col: UInt32 = i == 0 ? 0xffbe8e : 0x973f35
                rect(x, 95+y, 79, 91, 35, col)
                rect(x+18, 160+y, 44, 100, 6, col)
                for j in 0..<4 {
                    let dy = CGFloat(abs(j-1) * 10)
                    rect(x+CGFloat(j*20), 34+y+dy, 19, 88-dy, 10, col)
                }
                let thumb: CGFloat = i == 0 ? -1 : 1
                let edge = i == 0 ? x + 14 : x + 66
                line([point(edge, 144+y), point(edge+thumb*38, 100+y)], 20, col)
                smile(x+39, 129+y, 1.13, i == 0 ? ink : cream)
            }
        case .orbit:
            sky(0xea325f, 0xff8655)
            for i in 0..<9 {
                let x = CGFloat(i * 50 - 17)
                circle(x, 120 + 42 * sin(Double(i) * .pi / 4), 35 + bob, 0xffccb2, 0.49)
            }
            orb(180, 119 - bob, 52, 0xffdf43, 0xffb427)
            sparkle(275, 53, 16, cream)
        }
    }
}
