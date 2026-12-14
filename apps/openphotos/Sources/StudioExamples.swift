#if DEBUG && targetEnvironment(simulator)
import UIKit

/// An independent three-subject workshop for the batch-selection journey.
/// Repeated studies share their originals, just like Duplicate in the app.
/// The contact prints are image files produced without any interface views.
/// The separate grid profile uses tall contact prints with a synthetic
/// screenshot keyword. It never reads captures from the user's device.
@MainActor
enum StudioExamples {
    static func make(in folder: URL, portrait: Photo, screenStudies: Bool = false,
                     memorySequence: Bool = false) throws -> [Photo] {
        let source = try MemoryExamples.make(in: folder, portrait: portrait)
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
            let width = screenStudies ? 540 : 1080
            let height = screenStudies ? 1170 : width
            let area = CGRect(x: 0, y: 0, width: CGFloat(width), height: CGFloat(height))
            let format = UIGraphicsImageRendererFormat()
            format.opaque = true
            format.scale = 1
            let renderer = UIGraphicsImageRenderer(bounds: area, format: format)
            let bytes = renderer.jpegData(withCompressionQuality: 0.92) { page in
                (light ? UIColor(white: 0.97, alpha: 1) : UIColor(white: 0.085, alpha: 1)).setFill()
                page.fill(area)
                let tile = area.width / CGFloat(columns)
                let rows = Int(ceil(area.height / tile))
                let origin = (area.height - CGFloat(rows) * tile) / 2
                for index in 0..<(columns * rows) {
                    let subject = subjects[index % subjects.count]
                    let cell = CGRect(x: CGFloat(index % columns) * tile, y: origin + CGFloat(index / columns) * tile,
                                      width: tile, height: tile)
                    let gap = screenStudies ? min(9,tile * 0.016) : 9
                    originals[subject].draw(in: cell.insetBy(dx: gap, dy: gap))
                }
            }
            let number = results.count + 1
            let file = "ContactPrint\(number).jpg"
            try bytes.write(to: folder.appendingPathComponent(file), options: .atomic)
            var item = Photo(file: file, originalName: file, captured: portrait.captured, added: portrait.added,
                             width: width, height: height, zoneID: "UTC")
            item.caption = "Contact print \(number)"
            item.accessibilityText = "\(columns) by \(columns) photographic contact print"
            if screenStudies {
                item.keywords = "screenshot"
                item.caption = "Screen study \(number)"
                item.accessibilityText = "Synthetic screenshot of a photographic contact print"
            }
            results.append(item)
        }

        if screenStudies {
            let layouts: [([Int], Int, Bool)] = [
                ([0],1,false), ([2],1,false), ([1],1,false),
                ([0,0,2,0],2,false), ([0],1,false), ([2,1,2],3,true),
                ([1,2],3,true), ([2],1,false), ([0,1,0,2],2,false),
                ([0,2,1,0,0],4,false), ([0,0,1],3,false), ([1,2,0],2,true),
                ([0],1,true), ([1,2,1,1],3,false), ([2,0,2,1],4,true)
            ]
            for (subjects,columns,light) in layouts {
                try printSheet(subjects, columns: columns, light: light)
            }
        } else {
            study(0, .dramatic)
            study(2, .mono, zoom: 1.6)
            study(1, .silvertone, zoom: 1.9)
            study(0, .coolFade)
            study(0, .vividWarm, zoom: 1.12)
            try printSheet([2, 1, 2], columns: 3, light: true)
            try printSheet([1, 2], columns: 3, light: true)
            study(2, .vivid, zoom: 1.35)
            if !memorySequence {
                try printSheet([0, 1, 0, 2], columns: 2, light: false)
                try printSheet([0, 2, 1, 0, 0], columns: 4, light: false)
                try printSheet([0, 0, 1], columns: 3, light: false)
                try printSheet([1, 2, 0], columns: 2, light: true)
                study(0, .warmFade, zoom: 1.28, x: -0.4)
                study(1, .dramatic, zoom: 1.3)
                try printSheet([2, 0, 2, 1], columns: 4, light: true)
            }
        }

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
