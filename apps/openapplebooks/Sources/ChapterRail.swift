import SwiftUI

/// Moving the vertical handle gives a live chapter preview. A single tap holds
/// that preview for inspection without losing the current place.
struct ChapterRail: View {
    let count: Int
    let current: Int
    @Binding var preview: Int?
    let jump: (Int) -> Void
    @Environment(\.colorScheme) private var color

    private var target: Int { preview ?? current }
    private var span: Int { max(1, count - 1) }
    private var ink: Color { color == .dark ? .white : .black }

    private func page(at y: CGFloat, in height: CGFloat) -> Int {
        let fraction = min(1, max(0, y / max(1, height)))
        return min(max(0, count - 1), Int((fraction * CGFloat(span)).rounded()))
    }

    var body: some View {
        GeometryReader { bounds in
            let height = bounds.size.height
            let fraction = CGFloat(target) / CGFloat(span)
            ZStack(alignment: .bottom) {
                Capsule().fill(.thickMaterial)
                Capsule().fill(ink.opacity(0.80))
                    .mask(alignment: .bottom) {
                        Rectangle().frame(height: height * (1 - fraction))
                    }
                if preview != nil {
                    Capsule().fill(Color.primary.opacity(0.25))
                        .frame(width: 28, height: 3)
                        .position(x: bounds.size.width / 2, y: min(height - 8, max(8, height * fraction)))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { preview = page(at: $0.location.y, in: height) }
                .onEnded { value in
                    let destination = page(at: value.location.y, in: height)
                    if abs(value.translation.height) > 5 { jump(destination) }
                    else { preview = destination }
                })
        }
        .frame(width: 55, height: 204)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Scrub through book")
        .accessibilityValue("Page \(target + 1) of \(count)")
        .accessibilityIdentifier("reader.rail")
        .accessibilityAdjustableAction { direction in
            let step = max(1, span / 20)
            switch direction {
            case .increment: preview = min(count - 1, target + step)
            case .decrement: preview = max(0, target - step)
            @unknown default: break
            }
        }
        .accessibilityAction { jump(target) }
    }
}
