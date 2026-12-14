#if DEBUG && targetEnvironment(simulator)
import UIKit

/// Generated once when the isolated memory UI profile creates its catalog.
/// Image files use the same storage and rendering path as local imports.
@MainActor
enum MemoryExamples {
    static func make(in folder: URL, portrait: Photo, samples: [Photo]) throws -> [Photo] {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let area = CGRect(x: 0, y: 0, width: 1200, height: 1200)
        let renderer = UIGraphicsImageRenderer(bounds: area, format: format)
        var collection = [portrait]
        for name in ["Ribbon", "Noon"] {
            let image = renderer.pngData { canvas in
                UIColor.black.setFill()
                canvas.fill(area)
                if name == "Noon" { drawNoon() }
                else { drawRibbon() }
            }
            let file = "Memory\(name).png"
            try image.write(to: folder.appendingPathComponent(file), options: .atomic)
            var item = Photo(id: name, file: file, originalName: file, captured: portrait.captured,
                             added: portrait.captured, width: 1200, height: 1200, zoneID: "UTC")
            item.caption = name
            item.accessibilityText = name == "Noon" ? "White lettering over a black field" : "A folded white ribbon"
            collection.append(item)
        }
        collection += samples.filter { !$0.isVideo && $0.id != portrait.id }.suffix(8)
        for index in collection.indices {
            let date = portrait.captured.addingTimeInterval(Double(index) * 3600)
            collection[index].captured = date
            collection[index].added = date
        }
        return collection
    }

    private static func drawNoon() {
        let word = "NOON" as NSString
        let font = UIFont.systemFont(ofSize: 294, weight: .light)
        let letters: [NSAttributedString.Key: Any] = [
            .font: font, .kern: -22, .foregroundColor: UIColor.white
        ]
        let size = word.size(withAttributes: letters)
        word.draw(at: CGPoint(x: 590 - size.width / 2, y: 595 - size.height / 2), withAttributes: letters)
        let line = "S O L A R    S T U D I E S" as NSString
        let small: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 20, weight: .semibold), .foregroundColor: UIColor.white
        ]
        line.draw(at: CGPoint(x: 600 - line.size(withAttributes: small).width / 2, y: 731), withAttributes: small)
    }

    private static func drawRibbon() {
        func polygon(_ points: [CGPoint], shade: CGFloat) {
            let shape = UIBezierPath()
            shape.move(to: points[0])
            for point in points.dropFirst() { shape.addLine(to: point) }
            shape.close()
            UIColor(white: shade, alpha: 1).setFill()
            shape.fill()
        }
        polygon([CGPoint(x: 384, y: 445), CGPoint(x: 553, y: 445), CGPoint(x: 755, y: 755),
                 CGPoint(x: 588, y: 755)], shade: 0.67)
        polygon([CGPoint(x: 193, y: 755), CGPoint(x: 384, y: 445), CGPoint(x: 553, y: 445),
                 CGPoint(x: 362, y: 755)], shade: 1)
        polygon([CGPoint(x: 588, y: 755), CGPoint(x: 779, y: 445), CGPoint(x: 948, y: 445),
                 CGPoint(x: 757, y: 755)], shade: 1)
    }
}
#endif
