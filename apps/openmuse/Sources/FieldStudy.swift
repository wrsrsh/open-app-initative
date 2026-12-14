import SwiftUI

/// The same print is used on the board, in the outbox, as an attachment
/// and in the example PDF. Rasterize it once at twice its source resolution.
struct FinchPlate: View {
    private static let printImage: UIImage? = {
        let sheet = FinchStudyPrint().frame(width: 920, height: 708)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 2
        return renderer.uiImage
    }()

    var body: some View {
        Group {
            if let printImage = Self.printImage {
                Image(uiImage: printImage).resizable().interpolation(.high)
            } else { FinchStudyPrint() }
        }
        .aspectRatio(920.0 / 708.0, contentMode: .fit)
        .accessibilityLabel("Four field illustrations of a strong seed bill, a rounded seed bill, a slender ground bill and a fine probing bill")
    }
}

private struct FinchStudyPrint: View {
    private static func color(_ rgb: Int) -> Color {
        Color(red: Double((rgb >> 16) & 255) / 255,
              green: Double((rgb >> 8) & 255) / 255,
              blue: Double(rgb & 255) / 255)
    }

    fileprivate static func outline(_ trace: FinchPortrait.Trace) -> Path {
        Path { path in
            for part in trace {
                switch part {
                case let .move(x, y): path.move(to: CGPoint(x: x, y: y))
                case let .line(x, y): path.addLine(to: CGPoint(x: x, y: y))
                case let .curve(a, b, c, d, x, y):
                    path.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b),
                                  control2: CGPoint(x: c, y: d))
                case .close: path.closeSubpath()
                }
            }
        }
    }

    private static func printBird(_ bird: FinchPortrait, in context: GraphicsContext) {
        let head = outline(bird.head)
        let bill = outline(bird.bill)
        for layer in bird.marks {
            var brush = context
            switch layer.mask {
            case .none: break
            case .plumage: brush.clip(to: head)
            case .beak: brush.clip(to: bill)
            }
            brush.opacity = layer.opacity
            let paint: GraphicsContext.Shading
            if layer.colors.count == 1 {
                paint = .color(color(layer.colors[0]))
            } else {
                let wash = Gradient(colors: layer.colors.map(color))
                paint = .linearGradient(wash, startPoint: layer.start, endPoint: layer.end)
            }
            let path = outline(layer.path)
            if layer.width > 0 {
                brush.stroke(path, with: paint, lineWidth: layer.width)
            } else { brush.fill(path, with: paint) }
        }
    }

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 920, y: size.height / 708)
            context.fill(Path(CGRect(x: 0, y: 0, width: 920, height: 708)), with: .color(.white))
            for (index, bird) in FinchPortrait.studies.enumerated() {
                var page = context
                page.translateBy(x: index % 2 == 0 ? 16 : 478, y: index < 2 ? 28 : 372)
                Self.printBird(bird, in: page)
                let number = Text(verbatim: String(index + 1))
                    .font(.system(size: 16, design: .serif)).italic().foregroundStyle(.black)
                page.draw(number, at: CGPoint(x: 222, y: 4))
            }
        }
    }
}

struct MeasurementPlate: View {
    private let rows = [
        ["Bill length","14.1", "10.6"],["Bill depth","10.7", "6.3"],["Bill width","9.2", "5.8"],
        ["Head length","30.4","24.1"],["Wing chord","75.0","64.0"],["Tail length","48.1","43.5"]
    ]

    var body: some View {
        GeometryReader { geo in
            let zoom = min(geo.size.width/540,geo.size.height/382)
            VStack(alignment:.leading,spacing:12) {
                Text("**Table 1**    Field study of two feeding strategies")
                    .font(.system(size:18,weight:.medium))
                Divider().overlay(Color.black)
                Grid(alignment:.leading,horizontalSpacing:36,verticalSpacing:8) {
                    GridRow {
                        Text("Trait (mm)").frame(width:166,alignment:.leading)
                        Text("Seed bill").frame(width:100,alignment:.leading)
                        Text("Fine bill").frame(width:99,alignment:.leading)
                    }.italic()
                    Divider()
                    ForEach(rows,id:\.self) { row in
                        GridRow {
                            Text(row[0])
                            Text(row[1])
                            Text(row[2])
                        }
                    }
                }
                .font(.system(size:18)).monospacedDigit()
                Divider().overlay(Color.black)
                Text("Illustrative measurements for the field notebook.")
                    .font(.system(size:15,design:.serif)).italic()
            }
            .foregroundStyle(.black)
            .padding(24)
            .frame(width:540,height:382,alignment:.topLeading)
            .scaleEffect(zoom,anchor:.topLeading)
        }.background(.white).aspectRatio(540/382,contentMode:.fit)
    }
}

/// Two original notebook pages laid out in print coordinates. The same
/// page scales into an outbox spread, a full reader and a board excerpt.
struct FieldPaper: View {
    var page = 0
    private let accent = Color(red: 0.62, green: 0.12, blue: 0.36)
    private let print = Color(red: 0.12, green: 0.11, blue: 0.10)

    var body: some View {
        GeometryReader { geo in
            let zoom = min(geo.size.width / 500, geo.size.height / 645)
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("COASTAL SURVEY").tracking(1.7)
                    Spacer()
                    Text("FIELD NOTES   /   04")
                }
                .font(.system(size: 10, weight: .bold)).foregroundStyle(page == 0 ? Color.white : print)
                .padding(.horizontal, 10).frame(height: 24)
                .background(page == 0 ? accent : Color(white: 0.94))
                if page == 0 { introduction } else { comparisons }
                Spacer(minLength: 0)
                Divider().overlay(print.opacity(0.55))
                HStack {
                    Text("Natural history notebook")
                    Spacer()
                    Text("Profile studies")
                    Text("0\(page + 1)").fontWeight(.bold).foregroundStyle(accent)
                }.font(.system(size: 9, weight: .medium))
            }
            .foregroundStyle(print)
            .padding(.horizontal, 25).padding(.vertical, 22)
            .frame(width: 500, height: 645, alignment: .topLeading)
            .background(.white)
            .environment(\.colorScheme, .light)
            .scaleEffect(zoom, anchor: .topLeading)
        }
        .aspectRatio(500.0 / 645.0, contentMode: .fit)
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Field observations on beak shape")
                .font(.system(size: 27, weight: .bold, design: .serif)).lineLimit(1).minimumScaleFactor(0.84)
            Text("Four finches at the edge of a cove")
                .font(.system(size: 16, design: .serif)).italic()
            Divider()
            Text("On the shore, a change in the food underfoot can be enough to change how a bird feeds. A profile sketch gives us a way to follow that change across several visits.")
                .font(.system(size: 13, weight: .medium, design: .serif)).lineSpacing(1.5)
            Divider()
            HStack(alignment: .top, spacing: 18) {
                column {
                    heading("A patch of dry grass")
                    Text("Early in the morning, a small flock followed the path down toward the water. Some birds stayed near the dry seed heads. One settled on a flat stone and rolled a seed between the two halves of its bill.")
                    Text("We sketched first and counted later. The first drawing caught the seed at the widest part of the bill. A moment later, the bird had turned its head and the same bill looked much narrower.")
                    heading("Choosing an angle")
                    Text("A strict side view allows a fairer comparison. Look for the near edge of the upper mandible and check that the far edge is hidden behind it. Mark the eye before drawing the curve of the brow.")
                }
                column {
                    Text("A single angle can mislead. Two more sketches help distinguish the outline of the bird from the tilt of its head.")
                    heading("Drawing in sequence")
                    Text("Follow one individual until it leaves the patch. Draw each change of posture on the same sheet and write the time beneath the last sketch.")
                    Text("The finches in the next plate are arranged by the depth of their bills. Start with the upper pair, then compare the lower pair at the tip.")
                    Divider()
                    Text("Notebook question").font(.system(size: 12, weight: .bold)).foregroundStyle(accent)
                    Text("How often does a bird change its grip before opening a seed?").italic()
                }
            }
        }
    }

    private var comparisons: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Comparing the profiles").font(.system(size: 24, weight: .bold, design: .serif))
            HStack(alignment: .top, spacing: 18) {
                column {
                    FinchPlate().frame(width: 216, height: 166)
                    Text("FIG. 1   Four profiles drawn at the same scale. Compare the position of the eye with the base of the bill.")
                        .font(.system(size: 10, design: .serif)).italic()
                    Divider()
                    heading("At the tip")
                    Text("Trace the upper edge from its base to its tip. In the last profile the curve is shallow and the two edges nearly meet. The tip reaches into narrow spaces between the stones.")
                    Text("In the first drawing, the short, deep outline is visible even when the head is turned slightly toward the viewer.")
                }
                column {
                    heading("At the base")
                    Text("Depth is easiest to compare near the face. Draw a vertical line at the point where the feathers meet the lower bill. Use a second line to mark the distance from that point to the tip.")
                    BillDiagram().frame(width: 216, height: 137)
                    Text("FIG. 2   Reference lines for depth (D) and length (L) on a seed bill.")
                        .font(.system(size: 10, design: .serif)).italic()
                    heading("Returning to the cove")
                    Text("Time how long it takes to open each seed. Record insects from the waterline in a separate row.")
                    Text("The drawings and notes are examples for a practice notebook.").italic()
                }
            }
        }
    }

    private func column<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9, content: content)
            .font(.system(size: 12.4, design: .serif)).lineSpacing(1.15)
            .frame(width: 216, alignment: .topLeading)
    }

    private func heading(_ value: String) -> some View {
        Text(value).font(.system(size: 13, weight: .bold, design: .serif))
    }
}

private struct BillDiagram: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 484, y: size.height / 306)
            context.translateBy(x: 45, y: 0)
            let bird = FinchPortrait.studies[0]
            let head = FinchStudyPrint.outline(bird.head)
            let beak = FinchStudyPrint.outline(bird.bill)
            context.fill(head, with: .color(Color(white: 0.90)))
            context.stroke(head, with: .color(.black), lineWidth: 2.5)
            context.fill(beak, with: .color(.white))
            context.stroke(beak, with: .color(.black), lineWidth: 3)
            let eye = Path(ellipseIn: CGRect(x: 205, y: 87, width: 26, height: 26))
            context.fill(eye, with: .color(.black))
            var rule = Path()
            for (a, b) in [(CGPoint(x: 5, y: 183), CGPoint(x: 5, y: 265)),
                           (CGPoint(x: 134, y: 62), CGPoint(x: 134, y: 265)),
                           (CGPoint(x: 5, y: 248), CGPoint(x: 134, y: 248)),
                           (CGPoint(x: -11, y: 77), CGPoint(x: 154, y: 77)),
                           (CGPoint(x: -11, y: 215), CGPoint(x: 154, y: 215)),
                           (CGPoint(x: -4, y: 77), CGPoint(x: -4, y: 215))] {
                rule.move(to: a)
                rule.addLine(to: b)
            }
            let color = Color(red: 0.53, green: 0.09, blue: 0.29)
            context.stroke(rule, with: .color(color), lineWidth: 2.1)
            let d = Text("D").font(.system(size: 22, design: .serif)).italic().foregroundStyle(color)
            let l = Text("L").font(.system(size: 22, design: .serif)).italic().foregroundStyle(color)
            context.draw(d, at: CGPoint(x: -21, y: 146))
            context.draw(l, at: CGPoint(x: 66, y: 267))
        }
        .accessibilityLabel("A side view of a seed bill showing its length and depth")
    }
}
