import SwiftUI

/// A still-life illustration assembled in points, from a fresh fictional
/// studio workspace. It never reads the selected workspace or its memos.
struct WelcomeStudio: View {
    private let space = Workspace.studio

    var body: some View {
        ZStack {
            stem
            leaf
            stone
            plinth
            phone
        }
        .frame(width: 350, height: 380)
        .dynamicTypeSize(.medium)
        .environment(\.colorScheme, .light)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private var stem: some View {
        Capsule().fill(.linearGradient(colors: [
            Color(red: 0.38, green: 0.22, blue: 0.18),
            Color(red: 0.54, green: 0.27, blue: 0.16),
            Color(red: 0.18, green: 0.12, blue: 0.14)
        ], startPoint: .leading, endPoint: .trailing))
        .frame(width: 8, height: 345).rotationEffect(.degrees(-1.3))
        .offset(x: 127, y: -78)
    }

    private var leaf: some View {
        let outline = Path { path in
            path.move(to: CGPoint(x: 98, y: -12))
            path.addCurve(to: CGPoint(x: 8, y: 74),
                          control1: CGPoint(x: 46, y: -5), control2: CGPoint(x: 10, y: 32))
            path.addCurve(to: CGPoint(x: 88, y: 132),
                          control1: CGPoint(x: 4, y: 120), control2: CGPoint(x: 38, y: 138))
            path.addCurve(to: CGPoint(x: 98, y: -12),
                          control1: CGPoint(x: 140, y: 127), control2: CGPoint(x: 154, y: 23))
            path.closeSubpath()
        }
        let red = Color(red: 0.66, green: 0.27, blue: 0.23)
        let wine = Color(red: 0.33, green: 0.10, blue: 0.15)
        return ZStack {
            outline.fill(.linearGradient(colors: [red, wine, red.opacity(0.96), wine],
                                         startPoint: .topTrailing, endPoint: .bottomLeading))
            ForEach(0..<29, id: \.self) { index in
                let t = CGFloat(index) / 28
                Path { path in
                    path.move(to: CGPoint(x: 75 * t + 21, y: -8))
                    path.addCurve(to: CGPoint(x: 60 + t * 88, y: 136),
                                  control1: CGPoint(x: t * 62 - 12, y: 51),
                                  control2: CGPoint(x: 27 + 44 * t, y: 99))
                }
                .stroke(index.isMultiple(of: 3) ? Color.white.opacity(0.08) : wine.opacity(0.19),
                        lineWidth: index.isMultiple(of: 3) ? 1.2 : 3.5)
            }
        }
        .frame(width: 144, height: 140).clipShape(outline)
        .rotationEffect(.degrees(-8)).offset(x: 163, y: -143)
        .shadow(color: wine.opacity(0.2), radius: 4, x: 3, y: 5)
    }

    private var stone: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26)
                .fill(.linearGradient(colors: [Color(red: 0.71, green: 0.61, blue: 0.5),
                                               Color(red: 1, green: 0.94, blue: 0.85),
                                               Color(red: 0.79, green: 0.73, blue: 0.66)],
                                      startPoint: .leading, endPoint: .trailing))
                .overlay(RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(0.36), lineWidth: 2))
                .frame(width: 179, height: 200).rotationEffect(.degrees(-3))
            RoundedRectangle(cornerRadius: 7)
                .fill(.linearGradient(colors: [Color(white: 0.34), Color(white: 0.11)],
                                      startPoint: .topLeading, endPoint: .bottom))
                .frame(width: 59, height: 91).offset(x: 49, y: 40)
        }
        .offset(x: 122, y: 157)
    }

    private var plinth: some View {
        let steel = Color(red: 0.55, green: 0.53, blue: 0.62)
        return ZStack {
            Rectangle()
                .fill(.linearGradient(colors: [steel, .white, steel.opacity(0.8), steel, .white, .black, steel],
                                      startPoint: .leading, endPoint: .trailing))
                .frame(width: 253, height: 56)
            Ellipse().fill(.linearGradient(colors: [steel, .white.opacity(0.9), steel],
                                          startPoint: .leading, endPoint: .trailing))
                .frame(width: 253, height: 19).offset(y: -28)
            Ellipse().fill(.black.opacity(0.39)).frame(width: 150, height: 9)
                .blur(radius: 4).offset(x: 7, y: -27)
        }.offset(x: -23, y: 196)
    }

    private var phone: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(.linearGradient(colors: [Color(white: 0.21), .white, Color(white: 0.11), Color(white: 0.62)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 151, height: 301)
                .shadow(color: Color.black.opacity(0.19), radius: 7, x: 5, y: 4)
            RoundedRectangle(cornerRadius: 19).fill(Color(red: 0.17, green: 0.14, blue: 0.16))
                .frame(width: 148, height: 299)
            screen
                .frame(width: 139, height: 290)
                .background(.linearGradient(colors: [Color(white: 0.89), Color(white: 0.81), Color(white: 0.93)],
                                            startPoint: .topLeading, endPoint: .bottomTrailing))
                .clipShape(.rect(cornerRadius: 16))
        }.rotationEffect(.degrees(-1)).offset(x: -23, y: 19)
    }

    private var screen: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("9:41").fontWeight(.semibold)
                Spacer()
                Capsule().frame(width: 45, height: 8)
                Spacer()
                Image(systemName: "battery.100")
            }.font(.system(size: 6)).padding(.horizontal, 12).padding(.vertical, 5)
            HStack {
                Text(space.title)
                Image(systemName: "chevron.down").font(.system(size: 4))
                Spacer()
                BrandMark().frame(width: 13)
            }.padding(.horizontal, 9).padding(.top, 9)
            VStack(alignment: .leading, spacing: 4) {
                Text("Mercury balance")
                Text(Cash.string(space.total)).font(.system(size: 12, weight: .medium)).monospacedDigit()
                let totals = space.summary(since: -59)
                Text("60D    ↗  " + Cash.string(totals.credit) + "    ↘  " + Cash.string(totals.debit))
                    .font(.system(size: 5.7))
            }
            .padding(.horizontal, 9).padding(.top, 20)
            BalanceGraph(values: BalanceTimeline(space: space, days: 60).amounts, selected: .constant(nil))
                .frame(height: 48).padding(.top, 6)
            Divider()
            Text("Needs review  ·  " + String(space.waiting)).fontWeight(.medium)
                .padding(.horizontal, 9).padding(.vertical, 11)
            ForEach(space.requests) { request in
                HStack(spacing: 6) {
                    Image(systemName: "doc.text").foregroundStyle(Color.iris)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(request.name)
                        Text(Cash.string(request.cents)).fontWeight(.medium).monospacedDigit()
                    }
                }.padding(.horizontal, 9).padding(.bottom, 11)
            }
            Spacer(minLength: 4)
            Divider()
            HStack {
                ForEach(["house.fill", "list.bullet", "arrow.left.arrow.right", "building.columns", "creditcard"], id: \.self) { symbol in
                    Image(systemName: symbol).foregroundStyle(symbol == "house.fill" ? Color.iris : Color.primary)
                        .frame(maxWidth: .infinity)
                }
            }.font(.system(size: 7)).padding(.horizontal, 5).padding(.vertical, 8)
            Capsule().frame(width: 46, height: 2).frame(maxWidth: .infinity).padding(.bottom, 3)
        }
        .font(.system(size: 6.5)).foregroundStyle(Color(white: 0.18))
        .lineLimit(1).minimumScaleFactor(0.8)
    }
}
