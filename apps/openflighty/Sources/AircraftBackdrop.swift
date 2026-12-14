import SwiftUI

/// Decorative profile for the aircraft report. The label comes from the
/// selected registration. The airframe drawing is intentionally generic.
struct RegistrationProfile: View {
    let registration: String
    let ink: Color
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 224, size.height / 142)
            context.translateBy(x: (size.width - 224 * scale) * 0.5, y: (size.height - 142 * scale) * 0.5)
            context.scaleBy(x: scale, y: scale)
            func line(_ points: [CGPoint], width: CGFloat = 0.9) {
                var path = Path()
                path.addLines(points)
                context.stroke(path, with: .color(ink), lineWidth: width)
            }
            var hull = Path()
            hull.move(to: CGPoint(x: -2, y: 66))
            hull.addCurve(to: CGPoint(x: 194, y: 81),
                          control1: CGPoint(x: 81, y: 65), control2: CGPoint(x: 167, y: 70))
            hull.addQuadCurve(to: CGPoint(x: 194, y: 87), control: CGPoint(x: 202, y: 84))
            hull.addCurve(to: CGPoint(x: -2, y: 136),
                          control1: CGPoint(x: 98, y: 121), control2: CGPoint(x: 40, y: 136))
            context.stroke(hull, with: .color(ink), lineWidth: 0.95)

            line([CGPoint(x: 14, y: 66), CGPoint(x: 72, y: 51), CGPoint(x: 131, y: 5),
                  CGPoint(x: 153, y: 5), CGPoint(x: 144, y: 73)])
            line([CGPoint(x: 71, y: 51), CGPoint(x: 119, y: 69), CGPoint(x: 133, y: 6)], width: 0.46)
            line([CGPoint(x: 130, y: 87), CGPoint(x: 209, y: 64),
                  CGPoint(x: 217, y: 64), CGPoint(x: 172, y: 84), CGPoint(x: 130, y: 87)])
            line([CGPoint(x: 112, y: 121), CGPoint(x: 112, y: 70)], width: 0.55)
            line([CGPoint(x: 149, y: 77), CGPoint(x: 149, y: 100)], width: 0.55)
            for i in 0..<5 {
                let rect = CGRect(x: CGFloat(i * 8), y: 87, width: 4, height: 8)
                context.stroke(Path(roundedRect: rect, cornerRadius: 1.1), with: .color(ink), lineWidth: 0.5)
            }
            let door = CGRect(x: 44, y: 80, width: 16, height: 34)
            context.stroke(Path(roundedRect: door, cornerRadius: 3), with: .color(ink), lineWidth: 0.7)
            line([CGPoint(x: 45, y: 99), CGPoint(x: 59, y: 99)], width: 0.5)
            let mark = CGRect(x: 66, y: 72, width: 60, height: 43)
            context.stroke(Path(roundedRect: mark, cornerRadius: 1), with: .color(ink),
                           style: StrokeStyle(lineWidth: 0.9, dash: [3, 2]))
            context.fill(Path(ellipseIn: CGRect(x: 73, y: 78, width: 6, height: 6)), with: .color(ink))
            context.fill(Path(roundedRect: CGRect(x: 84, y: 78, width: 9, height: 6), cornerRadius: 1), with: .color(ink))
            let text = Text(verbatim: registration).font(.system(size: 10, weight: .medium, design: .monospaced))
            let rect = CGRect(x: 69, y: 87, width: 55, height: 14)
            var label = context.resolve(text)
            label.shading = .color(ink)
            context.draw(label, in: rect)
            line([CGPoint(x: 73, y: 105), CGPoint(x: 104, y: 105)], width: 2.5)
        }
        .aspectRatio(224.0 / 142.0, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

struct AircraftBackdrop: View {
    var body: some View {
        LinearGradient(colors: [
            Color(red: 0.75, green: 0.80, blue: 1.00),
            Color(red: 0.60, green: 0.80, blue: 0.96),
            Color(red: 0.18, green: 0.55, blue: 0.82),
            Color(red: 0.03, green: 0.42, blue: 0.72),
            Color(red: 0.03, green: 0.39, blue: 0.68)
        ], startPoint: .top, endPoint: .bottom)
        .overlay {
            Canvas { context, size in
                var grid = Path()
                for x in stride(from: CGFloat.zero, to: size.width, by: 8) {
                    grid.move(to: CGPoint(x: x, y: size.height * 0.42))
                    grid.addLine(to: CGPoint(x: x, y: size.height))
                }
                for y in stride(from: size.height, through: size.height * 0.42, by: -8) {
                    grid.move(to: CGPoint(x: 0, y: y))
                    grid.addLine(to: CGPoint(x: size.width, y: y))
                }
                let top = CGPoint(x: 0, y: size.height * 0.42)
                let bottom = CGPoint(x: 0, y: size.height * 0.83)
                context.stroke(grid, with: .linearGradient(Gradient(colors: [.clear, .white.opacity(0.20)]),
                                                            startPoint: top, endPoint: bottom), lineWidth: 0.45)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
