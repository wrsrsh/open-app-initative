import SwiftUI

/// The stage stays still under the moving cast. Its seating, landing lights
/// and footsteps share coordinates, so Mica lands at the edge of each step.
struct NightStage: View {
    let step: Arrival.Step
    private var wide: Bool { step != .greeting }
    private var bright: Bool { step == .unveiling }
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            ZStack {
                LinearGradient(colors: [.midnight, .orbit(wide ? 0x202e50 : 0x111f40), .midnight],
                               startPoint: .top, endPoint: .bottom)
                switch step {
                case .greeting, .gathering, .unveiling:
                    auditorium
                    deck(w, h)
                default:
                    Ellipse().fill(Color.orbit(0x9da4ff).opacity(0.65))
                        .frame(width: w * 0.59, height: h * 0.081)
                        .blur(radius: 36)
                        .position(x: w / 2, y: h * 0.845)
                    Ellipse().fill(Color.orbit(0xb5bdf3).opacity(0.38))
                        .frame(width: w * 0.43, height: h * 0.037)
                        .blur(radius: 16)
                        .position(x: w / 2, y: h * 0.845)
                }
            }
        }.accessibilityHidden(true).allowsHitTesting(false)
    }

    private var auditorium: some View {
        Canvas { c, size in
            let w = size.width, h = size.height
            let high = h * (wide ? 0.385 : 0.02)
            let base = h * (wide ? 0.722 : 0.46)
            let rows = max(1, Int((base - high) / 5.7))
            let columns = max(1, Int(w / 5.7))
            var seed: UInt64 = 7136
            func dice() -> Double {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return Double(seed >> 32) / Double(UInt32.max)
            }
            for row in 0..<rows {
                let z = (Double(row) + 0.5) / Double(rows)
                for i in 0...columns {
                    let x = w * (Double(i) + dice()) / Double(columns)
                    let y = high + z * (base - high) + 5 * dice()
                    let brightness = bright ? 0.99 : 0.42 + 0.45 * dice()
                    let light = Color(hue: dice(), saturation: bright ? 0.26 : 0.65, brightness: brightness)
                    let d = 2.6 + dice() * 5.2
                    let dot = CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)
                    c.fill(Path(ellipseIn: dot), with: .color(light.opacity(0.06 + dice() * 0.49)))
                }
            }
        }
        .blur(radius: 2)
        .drawingGroup()
    }

    @ViewBuilder private func deck(_ w: Double, _ h: Double) -> some View {
        if step == .greeting {
            Rectangle().fill(Color.orbit(0x081e39))
                .frame(width: w, height: h * 0.53)
                .position(x: w / 2, y: h * 0.73)
            Ellipse().stroke(Color.orbit(0x203b5e), lineWidth: 3)
                .frame(width: w * 3.1, height: h * 0.15)
                .position(x: w / 2, y: h * 0.615)
            Ellipse().fill(Color.orbit(0x14efec))
                .frame(width: 3.8 * w, height: h * 0.42)
                .shadow(color: .cyan.opacity(0.72), radius: 8, y: -6)
                .position(x: w / 2, y: h)
            Ellipse().fill(Color.orbit(0x018291).opacity(0.22))
                .frame(width: w * 0.48, height: h * 0.032).blur(radius: 9)
                .position(x: w / 2, y: h * 0.899)
        } else if step == .gathering {
            Rectangle().fill(Color.orbit(0x03192e))
                .frame(width: w, height: h * 0.28)
                .position(x: w / 2, y: h * 0.86)
            ForEach(0..<4, id: \.self) { value in
                let j = Double(value)
                Ellipse().fill(Color.orbit(0x061c33))
                    .overlay(Ellipse().stroke(Color.orbit(0x00ecff).opacity(0.13 + 0.09 * j),
                                              lineWidth: 3 + j))
                    .frame(width: w * (2.30 - j * 0.15), height: h * 0.105)
                    .shadow(color: .cyan.opacity(0.24), radius: 8)
                    .position(x: w * 1.125, y: h * (0.897 - j * 0.04))
            }
        } else {
            LinearGradient(colors: [.clear, .orbit(0x8adfff), .orbit(0x246299),
                                    .orbit(0x082242), .orbit(0x0ebccf)],
                           startPoint: .top, endPoint: .bottom)
                .frame(width: w, height: h * 0.36)
                .position(x: w / 2, y: h * 0.82)
            Ellipse().stroke(Color.white.opacity(0.28), lineWidth: 2)
                .frame(width: w * 2.3, height: h * 0.13).position(x: w / 2, y: h * 0.808)
            Ellipse().fill(LinearGradient(colors: [.orbit(0x16ccf1), .orbit(0x44f5ff), .orbit(0x32c3f2)],
                                           startPoint: .top, endPoint: .bottom))
                .overlay(Ellipse().stroke(Color.white.opacity(0.70), lineWidth: 5))
                .frame(width: w * 1.68, height: h * 0.165)
                .shadow(color: .cyan, radius: 9)
                .position(x: w / 2, y: h * 0.89)
        }
    }
}

struct TurningCrystal: View {
    let time: Double
    let pink: Bool
    @Binding var story: MicaReel
    @GestureState private var drag = CGFloat.zero

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let amount = story.angle(drag: drag, width: width)
            StarPrism(time: time, pink: pink, angle: amount)
                .frame(width: width, height: proxy.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 5).exclusively(before: TapGesture())
                        .updating($drag) { gesture, state, _ in
                            if case .first(let motion) = gesture { state = motion.translation.width }
                        }
                        .onEnded { gesture in
                            switch gesture {
                            case .first(let motion): story.spin(drag: motion.translation.width, width: width)
                            case .second: story.adjust(clockwise: true)
                            }
                        }
                )
                .accessibilityIdentifier("crystal")
                .accessibilityValue("\(Int(amount.rounded()) % 360)°")
                .accessibilityHint("Tap to turn one facet, drag sideways or swipe up or down.")
                .accessibilityAction { story.adjust(clockwise: true) }
                .accessibilityAdjustableAction { direction in
                    story.adjust(clockwise: direction == .increment)
                }
        }
    }
}
