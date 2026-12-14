import SwiftUI

/// Match each card to handmade vector art. The enclosing button supplies the
/// spoken label so VoiceOver doesn't read the decoration as a second answer.
struct VocabularyArt: View {
    private let picture: StudyPicture

    init(phraseID: Int) { picture = StudyPicture(phraseID: phraseID) }
    init(practice: ExtraMode) { picture = StudyPicture(practice: practice) }

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width / 120, size.height / 100)
            context.translateBy(x: (size.width - scale * 120) / 2, y: (size.height - scale * 100) / 2)
            context.scaleBy(x: scale, y: scale)
            for part in picture.marks {
                draw(part, in: context)
            }
        }
        .aspectRatio(1.2, contentMode: .fit)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ part: StudyPicture.Mark, in base: GraphicsContext) {
        var context = base
        context.translateBy(x: part.center.x, y: part.center.y)
        context.rotate(by: .degrees(part.degrees))
        let rect = CGRect(x: -part.size.width / 2, y: -part.size.height / 2,
                          width: part.size.width, height: part.size.height)
        let color = Color(red: Double((part.ink >> 16) & 255) / 255,
                          green: Double((part.ink >> 8) & 255) / 255,
                          blue: Double(part.ink & 255) / 255)
        let paint = GraphicsContext.Shading.color(color)
        switch part.shape {
        case .ellipse:
            context.fill(Path(ellipseIn: rect), with: paint)
        case .rect(let radius):
            context.fill(Path(roundedRect: rect, cornerRadius: radius), with: paint)
        case .polygon(let points):
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            context.fill(path, with: paint)
        case .line(let points, let width):
            var path = Path()
            path.addLines(points)
            context.stroke(path, with: paint, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
    }
}
