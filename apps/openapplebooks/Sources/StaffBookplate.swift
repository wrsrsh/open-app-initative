import SwiftUI

/// A pen-and-ink bookplate for Staff Picks, drawn in a 360 × 240 design space.
struct StaffBookplate: View {
    let paper: Color

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width * 0.61 / 360, size.height * 0.72 / 240)
            context.translateBy(x: size.width / 2 - scale * 180, y: size.height * 0.61 - scale * 120)
            context.scaleBy(x: scale, y: scale)
            let ink = Color(rgb: 0x170E12)
            let wash = Color(rgb: 0x853832)
            typealias Point = (CGFloat, CGFloat)

            func stroke(_ marks: [Point], color: Color, width: CGFloat, filled: Bool = false) {
                var trace = Path()
                for (index, p) in marks.enumerated() {
                    let point = CGPoint(x: p.0, y: p.1)
                    if index == 0 { trace.move(to: point) } else { trace.addLine(to: point) }
                }
                if filled {
                    trace.closeSubpath()
                    context.fill(trace, with: .color(color))
                }
                if width > 0 { context.stroke(trace, with: .color(color), lineWidth: width) }
            }

            func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color) {
                let shape = Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h))
                context.fill(shape, with: .color(color))
            }

            // Canted covers with hand-ruled page edges and a ribbon bookmark.
            stroke([(59,194),(255,190),(270,220),(65,229),(57,215),(56,203)], color: ink, width: 3, filled: true)
            stroke([(68,199),(255,195),(264,215),(73,224),(69,215)], color: paper, width: 0, filled: true)
            for y: CGFloat in [204,211,218] {
                stroke([(88,y),(224,y-6)], color: ink, width: 1.4)
            }
            stroke([(190,206),(209,205),(219,239),(207,233),(200,239)], color: ink, width: 1, filled: true)
            stroke([(90,152),(290,162),(288,198),(87,191),(84,169)], color: ink, width: 2, filled: true)
            stroke([(94,158),(277,166),(279,190),(94,186)], color: paper, width: 0, filled: true)
            for y: CGFloat in [165,172,179] {
                stroke([(106,y),(263,y+5)], color: ink, width: 1.5)
            }
            stroke([(242,158),(253,159),(251,191),(241,191)], color: ink, width: 1, filled: true)

            // A small blackbird balancing on the top cover.
            stroke([(121,121),(133,147),(125,153),(143,151)], color: ink, width: 4)
            stroke([(172,118),(182,151),(194,157),(175,155)], color: ink, width: 4)
            stroke([(122,86),(7,119),(51,125),(35,143),(145,103)], color: ink, width: 2, filled: true)
            stroke([(35,119),(108,97)], color: paper, width: 2)
            stroke([(94,101),(127,72),(162,36),(187,44),(197,85),(187,111),(166,132),(142,139),(117,135)],
                   color: ink, width: 0, filled: true)
            oval(91,65,101,72,ink)
            oval(144,30,61,62,ink)
            stroke([(193,47),(231,65),(194,69)], color: ink, width: 1, filled: true)
            oval(174,42,15,15,paper)
            oval(180,45,8,9,ink)
            stroke([(193,59),(222,64)], color: paper, width: 1.6)
            var wing = Path()
            wing.move(to: CGPoint(x: 71, y: 113))
            wing.addQuadCurve(to: CGPoint(x: 158, y: 78), control: CGPoint(x: 119, y: 39))
            wing.addQuadCurve(to: CGPoint(x: 71, y: 113), control: CGPoint(x: 175, y: 127))
            context.fill(wing, with: .color(paper))
            context.stroke(wing, with: .color(ink), lineWidth: 3)
            for i in 0..<5 {
                let x = CGFloat(i) * 11
                stroke([(82+x,109),(119+x*0.7,75+x*0.23)], color: ink, width: 2.4)
            }
            for i in 0..<4 {
                let y = CGFloat(i) * 7
                stroke([(175,81+y),(182-y*0.26,84+y)], color: paper, width: 2)
            }
            // The beak holds an olive stem with alternating pointed leaves.
            var stem = Path()
            stem.move(to: CGPoint(x: 207, y: 62))
            stem.addQuadCurve(to: CGPoint(x: 345, y: 150), control: CGPoint(x: 309, y: 52))
            context.stroke(stem, with: .color(ink), lineWidth: 3.5)
            let sprigs: [(Point, Point)] = [
                ((237,62),(251,8)), ((243,62),(226,124)),
                ((271,67),(311,20)), ((282,74),(271,131)),
                ((303,86),(353,62)), ((320,103),(308,163)), ((331,122),(358,127))
            ]
            for (index, leaf) in sprigs.enumerated() {
                let a = CGPoint(x: leaf.0.0, y: leaf.0.1)
                let b = CGPoint(x: leaf.1.0, y: leaf.1.1)
                let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                let dx = (a.y - b.y) * 0.38
                let dy = (b.x - a.x) * 0.38
                var blade = Path()
                blade.move(to: a)
                blade.addQuadCurve(to: b, control: CGPoint(x: mid.x + dx, y: mid.y + dy))
                blade.addQuadCurve(to: a, control: CGPoint(x: mid.x - dx, y: mid.y - dy))
                context.fill(blade, with: .color(index % 3 == 1 ? wash : ink))
                context.stroke(blade, with: .color(ink), lineWidth: 1.5)
                stroke([leaf.0,leaf.1],color: paper,width: 1.3)
            }
            let stars: [Point] = [(67,53),(104,28),(322,184),(39,171)]
            for (x,y) in stars {
                stroke([(x,y-13),(x+4,y-4),(x+13,y),(x+4,y+4),
                        (x,y+13),(x-4,y+4),(x-13,y),(x-4,y-4)], color: ink, width: 0, filled: true)
            }
        }
    }
}
