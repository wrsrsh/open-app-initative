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
                    // The ribbon folds back above the title, leaving room for long translations.
                    let height = proxy.size.height
                    Path { p in
                        p.move(to: CGPoint(x: width * 0.53, y: height + 4))
                        p.addCurve(to: CGPoint(x: width * 0.76, y: height * 0.47),
                                   control1: CGPoint(x: width * 0.43, y: height * 0.46),
                                   control2: CGPoint(x: width * 0.70, y: height * 0.27))
                        p.addCurve(to: CGPoint(x: width * 0.57, y: -6),
                                   control1: CGPoint(x: width * 0.83, y: height * 0.82),
                                   control2: CGPoint(x: width * 0.35, y: height * 0.36))
                        p.addCurve(to: CGPoint(x: width * 0.86, y: height + 5),
                                   control1: CGPoint(x: width * 0.97, y: -28),
                                   control2: CGPoint(x: width * 0.78, y: height * 0.67))
                    }
                    .stroke(Color(rose: 0xd74470), style: .init(lineWidth: 4, lineCap: .round))
                    Circle().fill(Color(rose: 0xe54c79)).frame(width: 9)
                        .position(x: width * 0.775, y: height * 0.21)
                }
            }.clipped()
        }
    }
}
