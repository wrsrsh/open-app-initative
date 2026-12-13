import SwiftUI

struct AustenJacket: View {
    let width: CGFloat
    let audio: Bool
    private static let portrait:UIImage? = {
        let url=Bundle.main.url(forResource:"AustenPortrait",withExtension:"jpg")
            ?? Bundle.main.url(forResource:"AustenPortrait",withExtension:"jpg",subdirectory:"Resources")
        return url.flatMap { UIImage(contentsOfFile:$0.path) }
    }()

    var body: some View {
        let height = width * (audio ? 1 : 1.48)
        ZStack(alignment: .topLeading) {
            let color = Color(rgb: audio ? 0x89D6B9 : 0xEFA68D)
            color
            if let portrait=Self.portrait {
            Image(uiImage:portrait)
                .resizable().scaledToFill()
                .frame(width: width * (audio ? 0.78 : 1.05), height: width * (audio ? 0.91 : 1.09))
                .clipShape(PortraitWindow(round: audio))
                .saturation(0.08)
                .contrast(1.27)
                .offset(x: width * (audio ? 0.31 : -0.005), y: width * (audio ? 0.127 : 0.538))
            }
            Circle().stroke(Color.white.opacity(audio ? 0.45 : 0.95), lineWidth: width * 0.025)
                .frame(width: width * 0.87, height: width * 0.87)
                .offset(x: width * (audio ? 0.38 : -0.13), y: width * (audio ? 0.63 : 1.116))
            VStack(alignment: .leading, spacing: 0) {
                Text("Pride and\nPrejudice").foregroundStyle(.white)
                Text(audio ? "Jane\nAusten" : "Jane Austen").foregroundStyle(.black)
                if audio {
                    Text("Narrated by").font(.system(size: width * 0.052)).padding(.top, width * 0.026)
                    Text("Elizabeth Klett").font(.system(size: width * 0.051, weight: .bold))
                }
            }
            .font(.system(size: width * (audio ? 0.092 : 0.103), weight: .black))
            .tracking(-width * 0.002)
            .foregroundStyle(.black)
            .fixedSize(horizontal: true, vertical: true)
            .padding(.top, width * 0.05)
            .padding(.leading, width * (audio ? 0.064 : 0.087))
        }
        .frame(width: width, height: height, alignment: .topLeading).clipped()
    }
}

private struct PortraitWindow: Shape {
    let round: Bool
    func path(in rect: CGRect) -> Path {
        if round { return Path(ellipseIn: rect) }
        var outline = Path()
        let coordinates = [(0.23, 0.16), (0.42, 0.025), (0.85, 0.12), (0.89, 0.32), (0.54, 0.59), (0.35, 0.49)]
        for (index, p) in coordinates.enumerated() {
            let point = CGPoint(x: rect.width * p.0, y: rect.height * p.1)
            if index == 0 { outline.move(to: point) } else { outline.addLine(to: point) }
        }
        outline.closeSubpath()
        return outline
    }
}

struct MiniPlayerAccessory: ViewModifier {
    let book: Book?
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: book != nil) {
                if let book { MiniPlayer(book: book) }
            }
        } else if let book {
            content.tabViewBottomAccessory { MiniPlayer(book: book) }
        } else { content }
    }
}
