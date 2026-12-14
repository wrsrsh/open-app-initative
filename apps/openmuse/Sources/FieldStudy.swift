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

struct FieldPaper: View {
    private let paragraphs = [
        "A short, deep beak and a narrow one can look equally effective in a sketch. The contrast becomes apparent when each bird begins to feed. On the edge of the path the larger finches rested briefly on stones before collecting and opening seeds.",
        "We drew each profile in the order it appeared. A field sketch records the apparent angle of the mandible, the position of the eye and the slope of the forehead. Repeated observations are essential because perspective alone can change the apparent outline.",
        "For the next visit, mark the dominant plants in each feeding patch. Record the sizes of the available seeds and the time spent opening each one. Keep a separate count for insects taken near the water.",
        "This notebook is an invitation to observe. The sample measurements illustrate a method of comparison and do not describe a surveyed population."
    ]
    var body: some View {
        GeometryReader { geo in
            let zoom = min(geo.size.width/500,geo.size.height/645)
            VStack(alignment:.leading,spacing:15) {
                Text("FIELD NOTES      /      NATURAL HISTORY").font(.system(size:9,weight:.semibold)).tracking(2)
                Divider()
                Text("Foraging along the shore").font(.system(size:28,weight:.bold,design:.serif))
                Text("Observations on the shape and use of a finch’s bill")
                    .font(.system(size:15,design:.serif)).italic()
                Divider()
                HStack(alignment:.top,spacing:18) {
                    ForEach(0..<2,id:\.self) { column in
                        VStack(alignment:.leading,spacing:12) {
                            Text(column == 0 ? "1    Habitat" : "2    Next steps").bold()
                            Text(paragraphs[column*2])
                            if column == 1 { FinchPlate().frame(height:119) }
                            Text(paragraphs[column*2+1])
                        }.frame(width:208,alignment:.leading)
                    }
                }
                .font(.system(size:12,design:.serif)).lineSpacing(2)
                Spacer()
                Divider()
                Text("Coastal survey        •        Notebook 01").font(.system(size:10))
            }
            .padding(30).foregroundStyle(.black)
            .frame(width:500,height:645,alignment:.topLeading)
            .scaleEffect(zoom,anchor:.topLeading)
        }.background(.white).aspectRatio(500/645,contentMode:.fit)
    }
}
