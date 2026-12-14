import SwiftUI

/// The tip color and band follow the actual stored ink of each tool.
struct MarkupInstrument: View {
    enum Form { case pen, pencil, marker, eraser }
    let form: Form
    let color: Color
    let selected: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Canvas { context, _ in
            let body = Gradient(colors: [Color(white: 0.78), Color(white: 0.94), .white,
                                         Color(white: 0.97), Color(white: 0.81)])
            let silver = Gradient(colors: [Color(white: 0.46), .white, Color(white: 0.55)])
            let enamel = GraphicsContext.Shading.linearGradient(body,
                startPoint: CGPoint(x: 3, y: 40), endPoint: CGPoint(x: 27, y: 40))
            let metal = GraphicsContext.Shading.linearGradient(silver,
                startPoint: CGPoint(x: 4, y: 40), endPoint: CGPoint(x: 26, y: 40))
            let top: CGFloat = form == .eraser ? 20 : form == .marker ? 30 : 46
            let barrel = Path(roundedRect: CGRect(x: 4, y: top - 1, width: 22, height: 99 - top),
                              cornerRadius: 2)
            context.fill(barrel, with: enamel)
            context.stroke(barrel, with: .color(.black.opacity(0.09)), lineWidth: 0.5)
            switch form {
            case .pen:
                context.fill(polygon([(13, 4), (17, 4), (18, 14), (12, 14)]), with: .color(color))
                context.fill(polygon([(11, 13), (19, 13), (26, 46), (4, 46)]), with: enamel)
                context.fill(Path(CGRect(x: 4, y: 45, width: 22, height: 5)), with: .color(color))
                context.fill(Path(CGRect(x: 4, y: 51, width: 22, height: 1)), with: metal)
            case .pencil:
                context.fill(polygon([(15, 2), (18, 13), (12, 13)]), with: .color(color))
                context.fill(polygon([(12, 12), (18, 12), (25, 34), (5, 34)]), with: enamel)
                context.fill(Path(CGRect(x: 5, y: 33, width: 20, height: 12)), with: .color(Color(white: 0.95)))
                context.fill(Path(CGRect(x: 5, y: 33, width: 20, height: 1)), with: metal)
                context.fill(Path(CGRect(x: 4, y: 44, width: 22, height: 3)), with: metal)
                context.fill(Path(CGRect(x: 4, y: 61, width: 22, height: 2)), with: .color(color))
            case .marker:
                context.fill(polygon([(8, 10), (22, 3), (22, 18), (8, 18)]), with: .color(color))
                context.fill(polygon([(7, 16), (23, 16), (26, 30), (4, 30)]), with: enamel)
                context.fill(Path(CGRect(x: 4, y: 33, width: 22, height: 11)), with: .color(color))
                context.fill(Path(CGRect(x: 4, y: 57, width: 22, height: 1)), with: metal)
            case .eraser:
                let eraser = Gradient(colors: [Color(red: 0.77, green: 0.37, blue: 0.39),
                                              Color(red: 1, green: 0.73, blue: 0.73),
                                              Color(red: 0.91, green: 0.52, blue: 0.54)])
                let tip = Path(roundedRect: CGRect(x: 4, y: 3, width: 22, height: 22), cornerRadius: 4)
                context.fill(tip, with: .linearGradient(eraser, startPoint: .init(x: 4, y: 15), endPoint: .init(x: 26, y: 15)))
                context.fill(Path(CGRect(x: 4, y: 23, width: 22, height: 3)), with: metal)
            }
        }
        .frame(width: 30, height: 96)
        .shadow(color: .black.opacity(selected ? 0.12 : 0.05), radius: 3, x: 1, y: 1)
        .offset(y: selected ? 6 : 18)
        .animation(reduceMotion ? nil : .snappy(duration: 0.18), value: selected)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func polygon(_ coordinates: [(CGFloat, CGFloat)]) -> Path {
        Path { path in
            guard let first = coordinates.first else { return }
            path.move(to: CGPoint(x: first.0, y: first.1))
            for point in coordinates.dropFirst() { path.addLine(to: CGPoint(x: point.0, y: point.1)) }
            path.closeSubpath()
        }
    }
}
