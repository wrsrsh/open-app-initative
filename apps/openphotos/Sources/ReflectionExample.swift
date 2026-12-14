#if DEBUG && targetEnvironment(simulator)
import UIKit

/// Original vector subject with isolated flash reflections and a bright scarf.
/// It lives in the UI test library and never changes a user's photographs.
@MainActor
enum ReflectionExample {
    static func make(in folder: URL) throws -> Photo {
        let side = 1200
        let bounds = CGRect(x: 0, y: 0, width: CGFloat(side), height: CGFloat(side))
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(bounds: bounds, format: format)
        let file = "OwlAtDusk.png"
        let image = renderer.pngData { context in
            drawScene(context.cgContext, area: bounds)
        }
        try image.write(to: folder.appendingPathComponent(file), options: .atomic)
        let date = Date(timeIntervalSince1970: 1_791_033_300)
        var photo = Photo(id: "Owl", file: file, originalName: file, captured: date, added: date,
                          width: side, height: side, zoneID: "UTC")
        photo.caption = "Owl at dusk"
        photo.accessibilityText = "An illustrated owl with round eyes and a red scarf"
        return photo
    }

    private static func drawScene(_ context: CGContext, area: CGRect) {
        func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> UIColor {
            UIColor(red: red / 255, green: green / 255, blue: blue / 255, alpha: 1)
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat, _ color: UIColor) {
            color.setFill()
            context.fillEllipse(in: CGRect(x: x - a, y: y - b, width: a * 2, height: b * 2))
        }
        func polygon(_ points: [(CGFloat, CGFloat)], _ color: UIColor) {
            let shape = UIBezierPath()
            shape.move(to: CGPoint(x: points[0].0, y: points[0].1))
            for point in points.dropFirst() { shape.addLine(to: CGPoint(x: point.0, y: point.1)) }
            shape.close()
            color.setFill()
            shape.fill()
        }
        let navy = rgb(15, 36, 51)
        let teal = rgb(41, 80, 90)
        let grey = rgb(94, 127, 130)
        let warm = rgb(232, 220, 186)
        let ink = rgb(28, 33, 41)
        let red = rgb(220, 42, 49)
        navy.setFill()
        context.fill(area)
        oval(122, 160, 165, 165, rgb(109, 141, 136))
        for index in 0..<50 {
            let x = CGFloat((index * 751 + 523) % 1200)
            let y = CGFloat((index * 229 + 86) % 1200)
            let r = CGFloat(index % 4 + 1)
            oval(x, y, r, r, warm)
        }
        oval(600, 1220, 572, 617, teal)
        oval(600, 1220, 392, 552, warm)
        for row in 0..<4 {
            for col in 0..<5 {
                let x = CGFloat(360 + 120 * col) + CGFloat(row % 2) * 40
                let y = CGFloat(1005 + 64 * row)
                polygon([(x - 29, y), (x, y + 13), (x + 29, y), (x, y + 35)], grey)
            }
        }
        polygon([(198, 421), (138, 82), (505, 310)], teal)
        polygon([(1002, 421), (1062, 82), (695, 310)], teal)
        oval(600, 532, 486, 384, teal)
        for x: CGFloat in [420, 780] {
            oval(x, 498, 231, 236, grey)
            oval(x, 498, 198, 198, warm)
            oval(x, 498, 126, 126, ink)
            oval(x, 498, 99, 99, rgb(227, 171, 78))
            oval(x, 498, 59, 59, ink)
            oval(x, 498, 23, 23, red)
            oval(x - 7, 489, 5, 5, .white)
            oval(x + 22, 469, 12, 12, .white)
        }
        polygon([(526, 650), (600, 598), (674, 650), (600, 767)], rgb(239, 186, 87))
        polygon([(600, 598), (674, 650), (600, 767)], rgb(186, 125, 54))
        let scarf = UIBezierPath(roundedRect: CGRect(x: 136, y: 806, width: 928, height: 160), cornerRadius: 78)
        red.setFill()
        scarf.fill()
        for x in [248, 279, 911, 942] {
            warm.setFill()
            context.fill(CGRect(x: x, y: 806, width: 12, height: 160))
        }
    }
}
#endif
