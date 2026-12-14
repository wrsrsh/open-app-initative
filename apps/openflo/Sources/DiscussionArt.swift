import SwiftUI

/// Illustrations for the offline sample conversations. The heading stays
/// accessible to VoiceOver and wraps as the text size changes.
struct DiscussionArt: View {
    let name: String
    let post: LocalPost

    var body: some View {
        ZStack {
            if post.archived == true {
                Color(rose: 0xe3f2f5)
            } else {
                LinearGradient(colors: [Color(rose: 0x412657), Color(rose: 0x70488a)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            GeometryReader { proxy in
                if post.archived == true {
                    fruitBowl(width: proxy.size.width, height: proxy.size.height)
                } else if post.id == "cycle" {
                    petals(width: proxy.size.width, height: proxy.size.height)
                } else {
                    JournalCover(item: JournalLesson.get(name)).overlay(.black.opacity(0.46))
                }
            }
            .accessibilityHidden(true)
            if post.archived == true {
                VStack(alignment: .leading, spacing: 14) {
                    Text("From the archive").font(.caption.weight(.semibold))
                        .padding(.horizontal, 11).padding(.vertical, 5)
                        .background(.white.opacity(0.66), in: Capsule())
                    Text(post.title).floHeading(23)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Label("Read only", systemImage: "lock.fill").font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(Color(rose: 0x30323c))
                .padding(.leading, 23).padding(.trailing, 112).padding(.vertical, 20)
            } else {
                Text(post.title).floHeading(24)
                    .foregroundStyle(.white).multilineTextAlignment(.center)
                    .padding(.horizontal, 40).padding(.vertical, 31)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(minHeight: post.archived == true ? 232 : 224)
        .clipped()
    }

    private func fruitBowl(width w: CGFloat, height h: CGFloat) -> some View {
        let unit = min(w, h)
        return ZStack {
            Circle().fill(.white.opacity(0.45)).frame(width: unit * 1.05)
                .position(x: w * 0.98, y: h * 0.15)
            Ellipse().fill(Color(rose: 0x9bbcc5).opacity(0.42))
                .frame(width: unit * 0.57, height: 17)
                .position(x: w - 42, y: h - 17)
            ForEach(0..<3, id: \.self) { index in
                let offset = [CGFloat(0.16), 0, 0.31][index]
                let y = [CGFloat(0.45), 0.30, 0.31][index]
                ZStack {
                    Circle().fill(LinearGradient(colors: [Color(rose: 0xffcc54), Color(rose: 0xed623c)],
                                                startPoint: .topLeading, endPoint: .bottomTrailing))
                    Ellipse().fill(Color(rose: 0x256e53))
                        .frame(width: unit * 0.14, height: unit * 0.06)
                        .rotationEffect(.degrees(index == 0 ? -34 : 25))
                        .offset(x: unit * 0.04, y: -unit * 0.15)
                }
                .frame(width: unit * 0.32, height: unit * 0.32)
                .position(x: w - unit * offset, y: h - unit * y)
            }
            UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: unit * 0.26,
                                  bottomTrailingRadius: unit * 0.26, topTrailingRadius: 6)
                .fill(LinearGradient(colors: [Color(rose: 0x35769b), Color(rose: 0x21385e)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(width: unit * 0.69, height: unit * 0.25)
                .position(x: w - unit * 0.16, y: h - unit * 0.2)
        }
    }

    private func petals(width w: CGFloat, height h: CGFloat) -> some View {
        ZStack {
            ForEach(0..<9, id: \.self) { index in
                Capsule()
                    .fill(Color(rose: index.isMultiple(of: 2) ? 0xc28cca : 0xfbcad5).opacity(0.33))
                    .frame(width: 45, height: 152)
                    .offset(y: -87)
                    .rotationEffect(.degrees(Double(index) * 40))
                    .position(x: w * 0.08, y: h * 1.06)
            }
            Circle().stroke(Color.white.opacity(0.19), lineWidth: 22)
                .frame(width: 174, height: 174)
                .position(x: w * 0.96, y: h * 0.014)
            Circle().fill(Color(rose: 0xff9f71)).frame(width: 14)
                .position(x: w * 0.75, y: h * 0.22)
        }
    }
}
