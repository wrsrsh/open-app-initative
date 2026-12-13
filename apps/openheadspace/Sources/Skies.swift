import SwiftUI

/// Scalable sky, clouds, and stage art. The drawings use normalized coordinates
/// so the graphic landmarks stay aligned with the controls at each screen size.
struct SkyArt: View {
    enum Style { case welcome, launch, blue, everyday, profile, meditation, course, firstBreaths, breathingFlower, perspective }
    var style: Style
    var phase: Double = 0
    init(_ style: Style, phase: Double = 0) { self.style = style; self.phase = phase }

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let ink = Color(hex: 0x292835)
            let yellow = Color(hex: 0xffbd00)
            let orange = Color(hex: 0xff7800)
            let cream = Color(hex: 0xfff8f3)
            let lift = CGFloat(phase) * 0.024

            func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }
            func fill(_ color: Color) {
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color))
            }
            func grad(_ colors: [Color], end: CGFloat = 1) {
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                    Gradient(colors: colors), startPoint: .zero, endPoint: p(0, end)))
            }
            func mound(_ y: CGFloat, _ height: CGFloat, _ color: Color) {
                var path = Path()
                path.move(to: p(-0.01, y))
                path.addQuadCurve(to: p(1.01, y), control: p(0.5, y - height * 2))
                path.addLine(to: p(1.01, 1.01)); path.addLine(to: p(-0.01, 1.01))
                ctx.fill(path, with: .color(color))
            }
            func disc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ color: Color) {
                let side = radius * w
                ctx.fill(Path(ellipseIn: CGRect(x: w * x - side, y: h * y - side, width: 2 * side, height: 2 * side)), with: .color(color))
            }
            func stripe(_ a: CGPoint, _ b: CGPoint, _ width: CGFloat, _ color: Color) {
                var path = Path()
                path.move(to: a); path.addLine(to: b)
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            func face(_ x: CGFloat, _ y: CGFloat, _ f: CGFloat, _ color: Color = Color(hex: 0x20202c)) {
                let scale = w * f
                func line(_ x1: CGFloat, _ x2: CGFloat, _ offset: CGFloat, _ bend: CGFloat, _ thickness: CGFloat) {
                    var path = Path()
                    path.move(to: CGPoint(x: x * w + x1 * scale, y: h * y + offset * scale))
                    path.addQuadCurve(to: CGPoint(x: x * w + x2 * scale, y: y * h + offset * scale),
                                      control: CGPoint(x: x * w + 0.5 * (x1+x2) * scale, y: y * h + (offset + bend) * scale))
                    ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: thickness * scale, lineCap: .round))
                }
                line(-0.068, -0.013, 0, 0.044, 0.016)
                line(0.013, 0.068, 0, 0.044, 0.016)
                line(-0.126, 0.126, 0.022, 0.103, 0.015)
            }
            func sparkle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
                let scale = r * w
                let center = p(x, y)
                var path = Path()
                path.move(to: CGPoint(x: center.x, y: center.y-scale))
                for pair: (CGFloat, CGFloat) in [(1,0),(0,1),(-1,0),(0,-1)] {
                    path.addQuadCurve(to: CGPoint(x: center.x+pair.0*scale, y: center.y+pair.1*scale), control: center)
                }
                ctx.fill(path, with: .color(color))
            }
            func cloud(_ x: CGFloat, _ y: CGFloat, _ f: CGFloat, _ solid: Bool = false) {
                let scale = w * f
                let center = p(x, y)
                var path = Path()
                for (dx,dy,r): (CGFloat, CGFloat, CGFloat) in [(-0.115,-0.054,0.084),(-0.038,-0.105,0.112),(0.086,-0.075,0.071),(0.145,-0.045,0.053)] {
                    let mid = CGPoint(x: center.x+dx*scale,y: center.y+dy*scale)
                    path.addEllipse(in: CGRect(x: mid.x-r*scale, y: mid.y-r*scale, width: 2*r*scale, height: 2*r*scale))
                }
                path.addRoundedRect(in: CGRect(x: center.x-0.197*scale, y: center.y-0.101*scale,
                                               width: 0.394*scale, height: 0.111*scale), cornerSize: CGSize(width: 0.053*scale, height: 0.053*scale))
                let stops = solid ? [Color.white, Color.white] : [Color.white, Color(hex: 0xf9d1e2)]
                ctx.fill(path, with: .linearGradient(Gradient(colors: stops),
                                                    startPoint: CGPoint(x: center.x, y: center.y - 0.17*scale), endPoint: center))
            }

            switch style {
            case .welcome:
                fill(yellow)
                sparkle(0.30, 0.145, 0.060, .white)
                disc(0.373, 0.228, 0.014, .white)
                sparkle(0.656, 0.300, 0.024, .white)
                cloud(-0.015, 0.59, 1.43)
                cloud(1.02, 0.52, 1.64)
                cloud(0.06, 0.83, 1.7)
                cloud(0.93, 0.8, 1.54)
                mound(0.84, 0.137, .white)
                disc(0.5, 0.65 - lift, 0.295, orange)
                face(0.5, 0.47 - lift, 1)
            case .launch:
                fill(.white)
                mound(0.72 - lift, 0.055, Color(hex: 0xf37b30))
                face(0.5, 0.702 - lift, 1.08, ink)
            case .blue:
                grad([Color(hex: 0x99dcff), Color(hex: 0x48a4fa)])
                cloud(0.104, 0.665, 1.28)
                cloud(0.63, 0.248, 0.64)
                cloud(0.715, 0.915, 1.2)
                cloud(0.96, 0.85, 0.88)
                sparkle(0.375, 0.33, 0.047, .sunshine)
                mound(1, 0.174, .white)
            case .everyday:
                grad([Color(hex: 0x63c0f4), Color(hex: 0xd7efe6), Color(hex: 0xffdfd0)])
                cloud(-0.012, 1, 0.78)
                cloud(1.01, 0.97, 0.85)
                cloud(0.73, 0.34, 0.26, true)
                mound(1.01, 0.148, .white)
            case .profile:
                fill(Color(hex: 0xff4b1e))
                mound(0.30, 0.15, Color(hex: 0xff6609))
                mound(0.535, 0.15, Color(hex: 0xff8500))
                mound(0.77, 0.16, Color(hex: 0xffac00))
                mound(1, 0.215, .white)
            case .meditation:
                fill(Color(hex: 0xffbc05))
                mound(0.235-lift, 0.017, Color(hex: 0xffd000))
                mound(0.45+lift, 0.025, Color(hex: 0xffe452))
                mound(0.69-lift, 0.028, Color(hex: 0xff8219))
            case .course:
                fill(Color(hex: 0xffbd38))
                mound(0.71, 0.21, Color(hex: 0xf58130))
                face(0.5, 0.595, 1.55, ink)
            case .firstBreaths:
                grad([Color(hex: 0x008ef5), Color(hex: 0x1f99f8), Color(hex: 0x9967e3)])
                cloud(0.01, 0.23, 1.13)
                cloud(1.008, 0.374, 1.08)
                cloud(0.05, 1.05, 1.86, true)
                cloud(0.93, 1.04, 1.36, true)
                sparkle(0.665, 0.16, 0.043, .sunshine)
                sparkle(0.235, 0.747, 0.051, .sunshine)
                sparkle(0.773, 0.704, 0.046, .white)
            case .breathingFlower:
                fill(Color(hex: 0xffe44b))
                let stem = Color(hex: 0x009a58)
                let center = 0.56 + lift
                stripe(p(0.5, 1.02), p(0.47, 0.53), w * 0.115, stem)
                stripe(p(0.49, 0.789), p(0.35, 0.745-lift), w * 0.083, stem)
                stripe(p(0.49, 0.886), p(0.606, 0.856-lift), w * 0.062, stem)
                for index in 0..<16 {
                    let theta = Double(index) * .pi / 8
                    disc(0.5 + 0.25 * cos(theta), center + 0.25 * sin(theta)*w/h, 0.061, .white)
                }
                disc(0.5, center, 0.222, Color(hex: 0xffa5cb))
                face(0.5, center-0.019, 1.05, Color(hex: 0xff71b3))
            case .perspective:
                fill(cream)
                rectRoom(ctx: ctx, w: w, h: h)
                disc(0.55, 0.35, 0.082, Color(hex: 0xffcd63))
                face(0.55, 0.345, 0.34)
                stripe(p(0.55, 0.48), p(0.55, 0.647), w * 0.158, Color(hex: 0xffce66))
                for x: CGFloat in [0.514, 0.586] {
                    stripe(p(x, 0.658), p(x, 0.908), w * 0.031, .white)
                    stripe(p(x, 0.751), p(x, 0.762), w * 0.031,  .sunshine)
                    stripe(p(x, 0.90), p(x+0.013, 0.90), w * 0.034, .white)
                }
                stripe(p(0.452, 0.35), p(0.452, 0.413), w * 0.033, Color.zest)
                stripe(p(0.648, 0.35), p(0.648, 0.413), w * 0.033, .zest)
                stripe(p(0.464, 0.677), p(0.636, 0.677), w * 0.032, Color(hex: 0x36517d))
            }
        }.accessibilityHidden(true)
    }

    private func rectRoom(ctx: GraphicsContext, w: CGFloat, h: CGFloat) {
        func block(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ r: CGFloat, _ code: UInt32) {
            ctx.fill(Path(roundedRect: CGRect(x: x*w, y: y*h, width: width*w, height: height*h), cornerRadius: r*w), with: .color(Color(hex: code)))
        }
        block(0, 0.78, 1, 0.22, 0, 0x8bcfca)
        block(0.145, 0.34, 0.01, 0.48, 0, 0x808ab3)
        block(0.101, 0.815, 0.1, 0.02, 0, 0x808ab3)
        block(0.097, 0.264, 0.107, 0.16, 0.012, 0xffffff)
        block(0.716, 0.234, 0.16, 0.201, 0.01, 0x6977a3)
        block(0.73, 0.25, 0.131, 0.168, 0.01, 0xfaf8f3)
        block(0.75, 0.293, 0.071, 0.12, 0.036, 0x95ce91)
        block(0.80, 0.25, 0.061, 0.09, 0.03, 0xf5b043)
        block(0.277, 0.46, 0.529, 0.357, 0.08, 0xf7a66e)
        block(0.242, 0.58, 0.117, 0.251, 0.038, 0xe97a32)
        block(0.725, 0.58, 0.117, 0.251, 0.038, 0xe97a32)
        block(0.325, 0.73, 0.427, 0.096, 0.023, 0xee8435)
        block(0.34, 0.55, 0.098, 0.129, 0.023, 0xffdfbe)
    }
}

struct EbbFace: View {
    var voice = 0
    var body: some View {
        Circle()
            .fill(LinearGradient(colors: [.sunshine, .zest, Color(hex: 0xfc7db3)], startPoint: .top, endPoint: .bottomTrailing))
            .overlay {
                Circle().fill(RadialGradient(colors: [Color(hex: 0xff79c1), .clear],
                                             center: .bottomLeading, startRadius: 0, endRadius: 190))
                    .opacity(0.9)
                Canvas { ctx, size in
                    let s = size.width
                    let y = s * (voice == 0 ? 0.205 : 0.23)
                    func arc(_ x: CGFloat, _ outer: CGFloat, _ offset: CGFloat) {
                        var path = Path()
                        path.move(to: CGPoint(x: s*(x-outer), y: y+s*offset))
                        path.addQuadCurve(to: CGPoint(x: s*(x+outer), y: y+s*offset), control: CGPoint(x: s*x, y: y+s*(offset+outer)))
                        ctx.stroke(path, with: .color(.ink), style: StrokeStyle(lineWidth: s*0.022, lineCap: .round))
                    }
                    arc(0.43,0.045,0); arc(0.57,0.045,0)
                    arc(0.5,voice == 0 ? 0.155 : 0.082,0.05)
                }
            }.accessibilityHidden(true)
    }
}
