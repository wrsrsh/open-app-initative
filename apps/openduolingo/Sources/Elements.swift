import SwiftUI

extension Color {
    static let grass = Color(red: 0.35, green: 0.77, blue: 0.025)
    static let forest = Color(red: 0.24, green: 0.58, blue: 0.02)
    static let pool = Color(red: 0.08, green: 0.64, blue: 0.94)
    static let shallows = Color(red: 0.87, green: 0.95, blue: 1)
    static let outline = Color(white: 0.895)
    static let pencil = Color(white: 0.25)
    static let coral = Color(red: 0.99, green: 0.31, blue: 0.32)
    static let gold = Color(red: 1, green: 0.73, blue: 0.06)
}

struct PushStyle: ButtonStyle {
    var color = Color.grass
    var dark = Color.forest
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed && enabled
        return configuration.label
            .font(.system(.subheadline, design: .rounded, weight: .black))
            .textCase(.uppercase).tracking(0.9)
            .foregroundStyle(enabled ? Color.white : Color(white: 0.64))
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(enabled ? color : Color.outline, in: RoundedRectangle(cornerRadius: 15))
            .shadow(color: enabled && !down ? dark : .clear, radius: 0, y: 4)
            .offset(y: down ? 4 : 0)
            .contentShape(Rectangle()).padding(.bottom, 5)
    }
}

struct ChoiceStyle: ButtonStyle {
    var selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed
        let edge = selected ? Color.pool.opacity(0.58) : Color.outline
        return configuration.label
            .foregroundStyle(selected ? Color(red: 0.035, green: 0.52, blue: 0.78) : .pencil)
            .font(.system(.body, design: .rounded, weight: .bold))
            .padding(.horizontal, 16).padding(.vertical, 11)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background(selected ? Color.shallows : .white, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(edge, lineWidth: 2))
            .background(RoundedRectangle(cornerRadius: 14).fill(edge).offset(y: down ? 0 : 2))
            .offset(y: down ? 2 : 0).contentShape(Rectangle())
            .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct Segments: View {
    var fraction: Double
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        GeometryReader { g in
            Capsule().fill(Color.outline)
            if fraction > 0 {
                Capsule().fill(Color.grass)
                    .overlay(alignment: .top) {
                        Capsule().fill(.white.opacity(0.25)).frame(height: 5)
                            .padding(.horizontal, 9).padding(.top, 3)
                    }
                    .frame(width: max(14, min(1, fraction) * g.size.width))
                    .animation(reduce ? nil : .snappy, value: fraction)
            }
        }.frame(height: 16).accessibilityElement()
            .accessibilityLabel("Progress").accessibilityValue(fraction.formatted(.percent.precision(.fractionLength(0))))
    }
}

private extension GraphicsContext {
    func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
        fill(Path(ellipseIn: CGRect(x: x-w/2, y: y-h/2, width: w, height: h)), with: .color(color))
    }
}

/// Pip is an original blue-green gecko. Feet stay planted as the tail and head move.
struct Pip: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    var bright = false
    var face = false
    var body: some View {
        TimelineView(.animation(minimumInterval: 1/20, paused: reduce || phase != .active)) { tick in
            Canvas { c, size in
                let t = reduce ? 0 : tick.date.timeIntervalSinceReferenceDate
                let unit = min(size.width, size.height) / (face ? 130 : 220)
                c.translateBy(x: size.width / 2, y: size.height / 2)
                c.scaleBy(x: unit, y: unit)
                let jade = Color(red: 0.12, green: 0.74, blue: 0.61)
                let back = Color(red: 0.03, green: 0.56, blue: 0.54)
                let belly = Color(red: 0.68, green: 0.96, blue: 0.65)
                if !face {
                    c.oval(0, 89, 131, 15, Color(white: 0.93))
                    var tail = Path()
                    tail.move(to: CGPoint(x: -11, y: 50))
                    tail.addCurve(to: CGPoint(x: -79, y: 30),
                                  control1: CGPoint(x: -74, y: 106), control2: CGPoint(x: -111, y: 42))
                    tail.addQuadCurve(to: CGPoint(x: -70, y: 48 + 3 * sin(t*3)), control: CGPoint(x: -57, y: 23))
                    c.stroke(tail, with: .color(back), style: StrokeStyle(lineWidth: 17, lineCap: .round))
                    for sign in [-1.0, 1] {
                        c.oval(sign * 25, 79, 35, 18, back)
                        c.oval(sign * 26, 83, 28, 9, jade)
                    }
                    c.oval(0, 30, 99, 104, jade)
                    c.oval(0, 35, 74, 81, belly)
                    for sign in [-1.0, 1] {
                        var arm = c
                        arm.translateBy(x: sign*34, y: 17)
                        let angle = bright ? 1.85 + sin(t*6)*0.43 : 0.62 + sin(t*2)*0.09
                        arm.rotate(by: .radians(-sign * angle))
                        arm.oval(0, 19, 21, 59, back)
                        for finger in -1...1 {
                            arm.oval(Double(finger) * 10, finger == 0 ? 46 : 39, 12, 16, jade)
                        }
                    }
                    c.translateBy(x: 0, y: -32 + sin(t*2)*2)
                    c.rotate(by: .degrees(sin(t*1.5) * (bright ? 7 : 2)))
                    c.oval(0, -3, 146, 102, jade)
                    c.oval(0, 17, 137, 65, belly)
                }
                let blink = sin(t * 1.71) > 0.992 ? 0.10 : 1.0
                for side in [-1.0, 1] {
                    let x = side * 34
                    c.oval(x, -30, 63, 74, jade)
                    c.oval(x, -27, 53, 62 * blink, .white)
                    c.oval(x - side * 3, -24, 28, 38 * blink, .pencil)
                    if blink == 1 { c.oval(x - side * 3 - 7, -34, 10, 10, .white) }
                    c.oval(side * 50, 13, 16, 9, .coral.opacity(0.55))
                    c.oval(side * 8, 1, 4, 6, back)
                }
                if bright {
                    c.oval(0, 22, 36, 24, Color(white: 0.19))
                    c.oval(2, 27, 25, 12, .coral)
                } else {
                    var mouth = Path()
                    mouth.move(to: CGPoint(x: -17, y: 14))
                    mouth.addQuadCurve(to: CGPoint(x: 17, y: 14), control: CGPoint(x: 2, y: 29))
                    c.stroke(mouth, with: .color(.pencil), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore).accessibilityLabel("Pip the gecko")
    }
}

struct TalkBox: View {
    let text: String
    var centered = false
    var body: some View {
        Text(text)
            .font(.system(size: 19, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.pencil)
            .multilineTextAlignment(centered ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true).padding(16)
            .background(.white, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.outline, lineWidth: 2))
            .overlay(alignment: centered ? .bottom : .leading) {
                Rectangle().fill(.white).frame(width: 13, height: 13)
                    .overlay {
                        Path { p in
                            p.move(to: .zero)
                            p.addLine(to: CGPoint(x: 0, y: 13))
                            p.addLine(to: CGPoint(x: 13, y: 13))
                        }.stroke(Color.outline, lineWidth: 2)
                    }
                    .rotationEffect(.degrees(centered ? -45 : 45))
                    .offset(x: centered ? 0 : -6, y: centered ? 6 : 0)
            }
    }
}
