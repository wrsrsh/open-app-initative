import SwiftUI

/// A journal pencil or ribbon runs behind the topic heading.
struct TopicIllustration: View {
    let planning: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack {
                if planning {
                    HStack(spacing: 0) {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Gradient(colors: [Color(rose: 0xf5a88b), Color(rose: 0xeb7457)]))
                            .frame(width: 59).padding(.trailing, -14)
                        Rectangle().fill(Gradient(colors: [.white, Color(rose: 0xb7d3dd)]))
                            .frame(width: 25)
                            .overlay(HStack(spacing: 3) {
                                ForEach(0..<3, id: \.self) { _ in
                                    Rectangle().fill(Color(rose: 0x7494a0)).frame(width: 1)
                                }
                            })
                        Rectangle().fill(Gradient(colors: [Color.white, Color(rose: 0xb8dce5)]))
                            .overlay(alignment: .leading) {
                                HStack(spacing: 6) {
                                    ForEach(0..<3, id: \.self) { _ in
                                        Circle().fill(Color(rose: 0x427387)).frame(width: 4)
                                    }
                                }.padding(.leading, 11)
                            }
                    }
                    .frame(width: width * 0.84, height: 33)
                    .rotationEffect(.degrees(13))
                    .shadow(color: .black.opacity(0.16), radius: 5, x: 2, y: 5)
                    .position(x: width * 0.66, y: 39)
                } else {
                    Path { p in
                        p.move(to: CGPoint(x: -10, y: 44))
                        p.addCurve(to: CGPoint(x: width * 0.72, y: 54),
                                   control1: CGPoint(x: width * 0.64, y: 95),
                                   control2: CGPoint(x: width * 0.45, y: -25))
                        p.addCurve(to: CGPoint(x: width + 16, y: 17),
                                   control1: CGPoint(x: width * 0.90, y: 95),
                                   control2: CGPoint(x: width * 0.82, y: 26))
                    }.stroke(Color(rose: 0xfdb8bd), lineWidth: 16)
                    Circle().fill(Color(rose: 0xffdf93)).frame(width: 23)
                        .position(x: width * 0.24, y: 18)
                }
            }.clipped()
        }
    }
}
