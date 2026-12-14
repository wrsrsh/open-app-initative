import SwiftUI

struct AustenJacket: View {
    let width: CGFloat
    let audio: Bool
    var classics = false
    static let portrait:UIImage? = {
        let url=Bundle.main.url(forResource:"AustenPortrait",withExtension:"jpg")
            ?? Bundle.main.url(forResource:"AustenPortrait",withExtension:"jpg",subdirectory:"Resources")
        return url.flatMap { UIImage(contentsOfFile:$0.path) }
    }()

    var body: some View {
        let height = width * (audio ? 1 : 1.48)
        ZStack(alignment: .topLeading) {
            if audio || classics {
                Color(rgb: 0x8CD6BA)
                AustenSprigs(audio: audio)
                if let portrait = Self.portrait {
                    let printWidth = width * (audio ? 0.97 : 1.15)
                    Image(uiImage: portrait).resizable()
                        .saturation(0.12)
                        .contrast(1.18)
                        .brightness(-0.038)
                        .overlay {
                            PortraitStencil(dress: true)
                                .fill(Color(rgb: 0x39715E))
                                .blendMode(.multiply)
                        }
                        .compositingGroup()
                        .clipShape(PortraitStencil())
                        .overlay {
                            PortraitStencil()
                                .stroke(Color(rgb: 0x183D30).opacity(0.66), lineWidth: width * 0.0045)
                        }
                        .frame(width: printWidth, height: printWidth * 850 / 800)
                        .scaleEffect(x: -1, y: 1)
                        .offset(x: width * (audio ? 0.325 : 0.054), y: width * (audio ? 0.113 : 0.318))
                }
            } else {
                Color(rgb: 0xEFA68D)
                if let portrait = Self.portrait {
                    Image(uiImage: portrait).resizable().scaledToFill()
                        .frame(width: width * 1.05, height: width * 1.09)
                        .clipShape(PortraitWindow())
                        .saturation(0.08).contrast(1.27)
                        .offset(x: -width * 0.005, y: width * 0.538)
                }
                Circle().stroke(Color.white.opacity(0.95), lineWidth: width * 0.025)
                    .frame(width: width * 0.87, height: width * 0.87)
                    .offset(x: -width * 0.13, y: width * 1.116)
            }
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
    func path(in rect: CGRect) -> Path {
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

// Coordinates refer to the bundled public-domain 800 × 850 portrait.
// A fitted silhouette lets the sprigs show through around the shoulders.
private struct PortraitStencil: Shape {
    var dress = false

    private static let outline: [(CGFloat, CGFloat)] = [
        (172,850), (156,800), (141,716), (139,655), (149,598), (156,574),
        (177,551), (199,531), (237,513), (270,492), (305,471), (327,442),
        (345,435), (355,442), (366,394), (353,382), (340,357), (325,328),
        (316,289), (317,249), (321,226), (305,232), (295,225), (294,215),
        (300,204), (312,194), (304,177), (309,165), (322,156), (329,129),
        (335,108), (354,90), (385,76), (413,65), (462,60), (509,69),
        (547,82), (582,111), (605,147), (619,191), (620,228), (614,249),
        (605,261), (615,288), (609,319), (586,340), (559,349), (546,360),
        (532,351), (523,406), (520,440), (536,447), (549,474), (576,504),
        (615,535), (652,563), (682,585), (701,612), (721,678), (742,744),
        (774,811), (784,850)
    ]

    private static let bodice: [(CGFloat, CGFloat)] = [
        (0,850), (0,443), (292,464), (303,499), (321,532), (351,560),
        (388,577), (438,584), (477,579), (519,565), (550,543), (572,518),
        (584,488), (800,470), (800,850)
    ]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for (index, point) in (dress ? Self.bodice : Self.outline).enumerated() {
            let p = CGPoint(x: rect.minX + point.0 * rect.width / 800,
                            y: rect.minY + point.1 * rect.height / 850)
            if index == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }
}

private struct AustenSprigs: View {
    let audio: Bool

    var body: some View {
        Canvas { context, size in
            let scale = size.width / 1000
            context.scaleBy(x: scale, y: scale)
            let ink = Color(rgb: 0x255C49)
            let length: CGFloat = audio ? 1000 : 1480

            func pressedLeaf(_ a: CGPoint, _ b: CGPoint, _ side: CGFloat) -> Path {
                let midX = (a.x + b.x) / 2
                let midY = (a.y + b.y) / 2
                let dx = (b.y - a.y) * side
                let dy = (a.x - b.x) * side
                var blade = Path()
                blade.move(to: a)
                blade.addQuadCurve(to: b, control: CGPoint(x: midX + dx, y: midY + dy))
                blade.addQuadCurve(to: a, control: CGPoint(x: midX - dx, y: midY - dy))
                return blade
            }

            let stems: [(x: CGFloat, lean: CGFloat, height: CGFloat)] = audio
              ? [(85, 205, 296), (232, -170, 333), (295, 101, 438),
                 (511, -254, 292), (986, -22, 703), (788, 206, 498)]
              : [(-12, 162, 874), (157, -148, 554), (205, 181, 714),
                 (400, -229, 941), (797, 135, 1172), (725, 289, 804), (1012, -201, 1017)]
            for stem in stems {
                let sign: CGFloat = stem.lean > 0 ? 1 : -1
                let steps = Int(stem.height / 52)
                var branch = Path()
                branch.move(to: CGPoint(x: stem.x, y: length))
                for i in 1...steps {
                    let t = CGFloat(i) / CGFloat(steps)
                    let x = stem.x + stem.lean * t + 26 * sin(t * .pi * 2) * sign
                    let y = length - stem.height * t
                    let root = CGPoint(x: x, y: y)
                    branch.addLine(to: root)
                    let side: CGFloat = i.isMultiple(of: 2) ? 1 : -1
                    let reach: CGFloat = 102 - 45 * t
                    let tip = CGPoint(x: x + reach * side + 9 * sign, y: y - (i % 3 == 1 ? 72 : 28))
                    let blade = pressedLeaf(root, tip, 0.34)
                    context.fill(blade, with: .color(ink.opacity(i.isMultiple(of: 3) ? 0.19 : 0.11)))
                    context.stroke(blade, with: .color(ink.opacity(0.41)), lineWidth: 2.3)
                    var vein = Path()
                    vein.move(to: root)
                    vein.addLine(to: tip)
                    context.stroke(vein, with: .color(ink.opacity(0.28)), lineWidth: 2.5)
                }
                context.stroke(branch, with: .color(ink.opacity(0.55)), lineWidth: 3.5)
            }
        }
    }
}

extension Color {
    init(rgb: UInt32) {
        self.init(red: Double((rgb >> 16) & 255) / 255,
                  green: Double((rgb >> 8) & 255) / 255,
                  blue: Double(rgb & 255) / 255)
    }
}
