import SwiftUI

/// The last page only completes the fictional profile. No appointment is created.
struct CareWelcome: View {
    let proceed: () -> Void
    @Environment(\.dynamicTypeSize) private var textSize
    @ScaledMetric(relativeTo: .body) private var labelSize = 16.0

    var body: some View {
        GeometryReader { area in
            ScrollView {
                VStack(spacing: 0) {
                    Text("Thanks, Alex")
                        .font(.title2.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, area.size.height > 600 ? 78 : 32)
                    Text("One more step. Choose a visit and review the intake for your sample profile.")
                        .font(.system(size: labelSize))
                        .lineSpacing(4)
                        .padding(.top, 12)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 22)
                    CareGarden()
                        .frame(width: min(area.size.width * 0.78, 300),
                               height: textSize.isAccessibilitySize ? 160 : min(area.size.height * 0.4, 296))
                    Spacer(minLength: 25)
                    Button(action: proceed) {
                        Text("I’m ready")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.ink)
                            .padding(.horizontal, 15)
                            .padding(.vertical, 14)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(.white, in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("registration-done")
                    .padding(.bottom, 24)
                }
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(.horizontal, 30)
                .frame(width: area.size.width)
                .frame(minHeight: area.size.height)
            }.scrollBounceBehavior(.basedOnSize)
        }
        .background(Color(hex: 0x0961de).ignoresSafeArea(edges: .bottom))
    }
}

private struct CareGarden: View {
    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let scale = side / 300
            context.translateBy(x: (size.width - side) / 2, y: (size.height - side) / 2)
            context.scaleBy(x: scale, y: scale)
            func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
            }

            // A broken arch leaves room for the flower in the lower left.
            oval(47, 60, 214, 214, Color(hex: 0x4389ef))
            let bands: [UInt32] = [0xff6514, 0xffc419, 0xffead0, 0x93d8ca]
            for (i, value) in bands.enumerated() {
                var path = Path()
                let inset = CGFloat(i) * 18
                path.move(to: CGPoint(x: 38, y: 85 + inset))
                path.addCurve(to: CGPoint(x: 230 - inset, y: 246),
                              control1: CGPoint(x: 123, y: 72 + inset),
                              control2: CGPoint(x: 208 - inset, y: 156))
                context.stroke(path, with: .color(Color(hex: value)),
                               style: StrokeStyle(lineWidth: 19, lineCap: .round))
            }
            oval(192, 88, 66, 59, .white)
            oval(221, 105, 62, 42, .white)
            oval(165, 113, 55, 34, .white)
            context.fill(Path(roundedRect: CGRect(x: 167, y: 126, width: 115, height: 21),
                              cornerRadius: 10), with: .color(.white))

            let leaf = Color(hex: 0x165844)
            var stem = Path()
            stem.move(to: CGPoint(x: 76, y: 221))
            stem.addQuadCurve(to: CGPoint(x: 99, y: 271), control: CGPoint(x: 98, y: 237))
            context.stroke(stem, with: .color(leaf), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            oval(50, 251, 51, 17, leaf)
            oval(94, 237, 26, 20, Color(hex: 0x65c47c))
            for i in 0..<6 {
                let theta = Double(i) * .pi / 3
                oval(60 + CGFloat(cos(theta)) * 16, 191 + CGFloat(sin(theta)) * 16, 29, 29, .white)
            }
            oval(64, 195, 21, 21, Color(hex: 0xffaa00))
            for (x, y, span) in [(143.0, 30.0, 17.0), (253, 201, 11), (36, 47, 8)] {
                let color = Color(hex: 0xffd6ed)
                oval(x - span, y - span * 0.2, span * 2, span * 0.4, color)
                oval(x - span * 0.2, y - span, span * 0.4, span * 2, color)
            }
        }
        .accessibilityHidden(true)
    }
}
