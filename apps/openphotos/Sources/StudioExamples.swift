#if DEBUG && targetEnvironment(simulator)
import UIKit

/// An independent three-subject workshop for the batch-selection journey.
/// Repeated studies share their originals, just like Duplicate in the app.
/// The contact prints are image files produced without any interface views.
@MainActor
enum StudioExamples {
    static func make(in folder: URL, portrait: Photo) throws -> [Photo] {
        let source = try MemoryExamples.make(in: folder, portrait: portrait, samples: [])
        var results = source
        let originals = try source.map { item -> UIImage in
            let url = item.sample.flatMap { Bundle.main.photoResource($0.file) } ?? folder.appendingPathComponent(item.file)
            guard let image = UIImage(contentsOfFile: url.path) else { throw MediaError.missingResource }
            return image
        }

        func study(_ subject: Int, _ look: Look, zoom: Double = 1, x: Double = 0) {
            var item = source[subject]
            item.edit.look = look
            item.edit.zoom = zoom
            item.edit.x = x
            item.caption = "\(item.title) · \(look.rawValue)"
            results.append(item)
        }

        func printSheet(_ subjects: [Int], columns: Int, light: Bool) throws {
            let width = 1080
            let area = CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(width))
            let format = UIGraphicsImageRendererFormat()
            format.opaque = true
            format.scale = 1
            let renderer = UIGraphicsImageRenderer(bounds: area, format: format)
            let bytes = renderer.jpegData(withCompressionQuality: 0.92) { page in
                (light ? UIColor(white: 0.97, alpha: 1) : UIColor(white: 0.085, alpha: 1)).setFill()
                page.fill(area)
                let tile = area.width / CGFloat(columns)
                for index in 0..<(columns * columns) {
                    let subject = subjects[index % subjects.count]
                    let cell = CGRect(x: CGFloat(index % columns) * tile, y: CGFloat(index / columns) * tile,
                                      width: tile, height: tile)
                    originals[subject].draw(in: cell.insetBy(dx: 9, dy: 9))
                }
            }
            let number = results.count + 1
            let file = "ContactPrint\(number).jpg"
            try bytes.write(to: folder.appendingPathComponent(file), options: .atomic)
            var item = Photo(file: file, originalName: file, captured: portrait.captured, added: portrait.added,
                             width: width, height: width, zoneID: "UTC")
            item.caption = "Contact print \(number)"
            item.accessibilityText = "\(columns) by \(columns) photographic contact print"
            results.append(item)
        }

        study(0, .dramatic)
        study(2, .mono, zoom: 1.6)
        study(1, .silvertone, zoom: 1.9)
        study(0, .coolFade)
        study(0, .vividWarm, zoom: 1.12)
        try printSheet([2, 1, 2], columns: 3, light: true)
        try printSheet([1, 2], columns: 3, light: true)
        study(2, .vivid, zoom: 1.35)
        try printSheet([0, 1, 0, 2], columns: 2, light: false)
        try printSheet([0, 2, 1, 0, 0], columns: 4, light: false)
        try printSheet([0, 0, 1], columns: 3, light: false)
        try printSheet([1, 2, 0], columns: 2, light: true)
        study(0, .warmFade, zoom: 1.28, x: -0.4)
        study(1, .dramatic, zoom: 1.3)
        try printSheet([2, 0, 2, 1], columns: 4, light: true)

        for index in results.indices {
            if index >= source.count { results[index].id = String(format: "Study%02d", index + 1) }
            let date = portrait.captured.addingTimeInterval(Double(index) * 600)
            results[index].captured = date
            results[index].added = date
        }
        results[0].favorite = true
        return results
    }
}
#endif
