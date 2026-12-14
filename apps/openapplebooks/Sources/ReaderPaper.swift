import SwiftUI

struct SampleJacket: View {
    let book: Book
    let paper: Color
    let open: () -> Void
    let close: () -> Void

    var body: some View {
        GeometryReader { frame in
            let size = min(frame.size.width * 0.8, frame.size.height * 0.46)
            ZStack(alignment: .topLeading) {
                paper.ignoresSafeArea()
                Button(action: open) {
                    VStack(spacing: 21) {
                        Cover(book: book, width: size)
                        Rectangle().fill(.secondary.opacity(0.28)).frame(width: size, height: 1)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityLabel("Open sample of \(book.title)")
                .accessibilityHint("Read the first chapter").accessibilityIdentifier("sample.jacket")
                Button(action: close) {
                    Image(systemName: "chevron.left").font(.headline).frame(width: 42, height: 42).glassEffect()
                }.accessibilityLabel("Close Sample").accessibilityIdentifier("sample.back")
                    .padding(.leading, 16).padding(.top, 4)
            }
        }
    }
}

struct ReaderThemeHint: View {
    let hide: () -> Void
    var body: some View {
        HStack(spacing: 11) {
            Text("Aa").font(.title3.weight(.medium)).accessibilityHidden(true)
            Text("Choose a theme, page turn animation and more to make each book perfect for you.")
                .font(.subheadline.weight(.medium)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(action: hide) {
                Image(systemName: "xmark").font(.subheadline.bold())
                    .frame(width: 43, height: 43).contentShape(Circle())
            }.accessibilityLabel("Dismiss reading tip").accessibilityIdentifier("reader.dismissTip")
                .frame(maxHeight: .infinity, alignment: .top)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.leading, 16).padding(.vertical, 14)
        .glassEffect(in: .rect(cornerRadius: 24))
        .shadow(color: .black.opacity(0.09), radius: 20)
        .frame(maxWidth: 390).padding(.leading, 31).padding(.trailing, 15)
        .padding(.bottom, 58).frame(maxHeight: .infinity, alignment: .bottom)
    }
}

/// A reader can hold a place at the corner, compare the next page and turn or stay.
/// The regular horizontal gesture remains under the native page view controller.
struct ReadingFold<Leaf: View>: View {
    let paper: Color
    let dark: Bool
    let current: Int
    let render: (Int) -> Leaf
    let settle: (Bool) -> Void
    @State private var translation = CGFloat.zero

    var body: some View {
        GeometryReader { bounds in
            let width = max(1, bounds.size.width)
            let progress = min(0.96, max(0.03, 0.52 - translation / width))
            let top = 1 - progress - 0.16
            let bottom = 1 - progress + 0.23
            let flap = FoldShape(top: top, bottom: bottom, reverse: true)
            let shade = dark ? Color.white : Color.black
            let toward = UnitPoint(x: (top + bottom) * 0.5 + 0.12, y: 0.47)
            let from = UnitPoint(x: (top + bottom) * 0.5 - 0.12, y: 0.53)
            ZStack {
                render(current + 1)
                render(current)
                    .mask(FoldShape(top: top, bottom: bottom, reverse: false))
                    .shadow(color: shade.opacity(dark ? 0.1 : 0.23), radius: 15, x: 9)
                ZStack {
                    paper
                    render(current).scaleEffect(x: -1, y: 1)
                        .rotationEffect(.degrees(-21)).opacity(dark ? 0.16 : 0.10)
                    LinearGradient(colors: [shade.opacity(0.10), .clear, shade.opacity(0.035), shade.opacity(0.18)],
                                   startPoint: from, endPoint: toward)
                }
                .mask(flap)
                .shadow(color: shade.opacity(dark ? 0.07 : 0.20), radius: 7, x: -4, y: 1)
            }
            .allowsHitTesting(false)
            .overlay {
                Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { translation = $0.translation.width }
                        .onEnded { value in
                            let delta = value.translation.width
                            let turn = abs(delta) < 9 ? value.location.x > width * 0.55 : delta < -width * 0.14
                            settle(turn)
                        })
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Previewing page \(current + 2)")
        .accessibilityHint("Tap the right side to turn, or the left side to stay here.")
        .accessibilityIdentifier("reader.fold")
        .accessibilityAction { settle(true) }
        .accessibilityAction(.escape) { settle(false) }
    }
}

private struct FoldShape: Shape {
    let top: CGFloat
    let bottom: CGFloat
    let reverse: Bool

    func path(in rect: CGRect) -> Path {
        let width = rect.width, height = rect.height
        var outline = Path()
        outline.move(to: CGPoint(x: width * top, y: 0))
        outline.addQuadCurve(to: CGPoint(x: width * bottom, y: height),
                              control: CGPoint(x: width * ((top + bottom) * 0.5 + 0.012), y: height * 0.5))
        if reverse {
            outline.addQuadCurve(to: CGPoint(x: width * (top - 0.22), y: height * 0.035),
                                  control: CGPoint(x: width * ((top + bottom) * 0.5 - 0.11), y: height * 0.55))
        } else {
            outline.addLine(to: CGPoint(x: 0, y: height))
            outline.addLine(to: .zero)
        }
        outline.closeSubpath()
        return outline
    }
}
