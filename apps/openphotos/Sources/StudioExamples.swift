#if DEBUG && targetEnvironment(simulator)
import UIKit
import ImageIO

/// Three workshop originals remain the targets of the memory and deletion
/// journeys. The surrounding subjects are stills from the standard demo set.
/// Only local, generated contact prints carry the synthetic screenshot tag.
@MainActor
enum StudioExamples {
    static func make(in folder: URL, portrait: Photo, catalog: [Photo],
                     screenStudies: Bool = false, memorySequence: Bool = false) throws -> [Photo] {
        let originals = try MemoryExamples.make(in: folder, portrait: portrait)
        var results = originals
        let preferred = [6356, 6362, 6383, 6354, 6378, 6368, 6364, 6353, 6374, 6360,
                         6350, 6367, 6370, 6365, 6385, 6381, 6351, 6373, 6359, 6384]
        let subjects = preferred.compactMap { number in
            catalog.first { $0.id == "IMG_\(number)" && !$0.isVideo && $0.sample != nil }
        }
        guard subjects.count == preferred.count else { throw MediaError.missingResource }

        if screenStudies {
            let images = try subjects.map { try thumbnail($0) }
            let columns = [1, 1, 1, 2, 1, 3, 3, 1, 2, 4, 3, 2, 1, 3, 4]
            for (offset, count) in columns.enumerated() {
                let number = results.count + 1
                let file = "ContactPrint\(number).jpg"
                let bytes = printSheet(images, first: offset, columns: count, light: offset % 3 == 2)
                try bytes.write(to: folder.appendingPathComponent(file), options: .atomic)
                var item = Photo(file: file, originalName: file, captured: portrait.captured,
                                 added: portrait.added, width: 540, height: 1170, zoneID: "UTC")
                item.keywords = "screenshot"
                item.caption = "Screen study \(number)"
                item.accessibilityText = "Synthetic screenshot of a \(count)-column photo contact print"
                results.append(item)
            }
        } else if memorySequence {
            results += subjects.prefix(8)
        } else {
            results += subjects.prefix(15)
            // Two edits deliberately share files with the deleted originals.
            // This exercises duplicate ownership and persistence after removal.
            results[4] = originals[2]
            results[4].edit.look = .mono
            results[4].edit.zoom = 1.6
            results[5] = originals[1]
            results[5].edit.look = .silvertone
            results[5].edit.zoom = 1.9
        }

        for index in results.indices {
            if index >= originals.count { results[index].id = String(format: "Study%02d", index + 1) }
            let date = portrait.captured.addingTimeInterval(Double(index) * 600)
            results[index].captured = date
            results[index].added = date
        }
        results[0].favorite = true
        return results
    }

    private static func thumbnail(_ photo: Photo) throws -> UIImage {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                       kCGImageSourceCreateThumbnailWithTransform: true,
                       kCGImageSourceThumbnailMaxPixelSize: 720] as CFDictionary
        guard let file = photo.sample?.file, let url = Bundle.main.photoResource(file),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
        else { throw MediaError.missingResource }
        return UIImage(cgImage: thumb)
    }

    private static func printSheet(_ subjects: [UIImage], first: Int, columns: Int, light: Bool) -> Data {
        let area = CGRect(x: 0, y: 0, width: 540, height: 1170)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(bounds: area, format: format)
        return renderer.jpegData(withCompressionQuality: 0.92) { page in
            UIColor(white: light ? 0.97 : 0.085, alpha: 1).setFill()
            page.fill(area)
            let tile = area.width / CGFloat(columns)
            let rows = Int(ceil(area.height / tile))
            let origin = (area.height - CGFloat(rows) * tile) / 2
            for index in 0..<(columns * rows) {
                let subject = subjects[(first + index * 7) % subjects.count]
                let cell = CGRect(x: CGFloat(index % columns) * tile, y: origin + CGFloat(index / columns) * tile,
                                  width: tile, height: tile).insetBy(dx: tile * 0.016, dy: tile * 0.016)
                let scale = max(cell.width / subject.size.width, cell.height / subject.size.height)
                let width = subject.size.width * scale
                let height = subject.size.height * scale
                page.cgContext.saveGState()
                page.cgContext.clip(to: cell)
                subject.draw(in: CGRect(x: cell.midX - width / 2, y: cell.midY - height / 2,
                                        width: width, height: height))
                page.cgContext.restoreGState()
            }
        }
    }
}
#endif
