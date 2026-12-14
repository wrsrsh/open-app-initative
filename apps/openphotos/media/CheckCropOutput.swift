import Foundation
#if canImport(CoreImage)
import CoreImage
#endif

/// Hand-counted source pixel IDs on a twelve-by-eight sheet. ID zero is at
/// the top left. IDs increase left to right, then down. No expected rectangle
/// or pixel is calculated by the production crop code.
@main struct CheckCropOutput {
    struct Sample {
        let name: String
        let operation: CropTransform
        let rectangle: CGRect       // top-left coordinates on the upright sheet
        let expected: [[Int]]
    }

    static let size = CGSize(width: 12, height: 8)

    static func main() {
        let samples = [
            Sample(name: "trim", operation: CropTransform(
                trim: CropBox(x: 1.0/6, y: 0.25, width: 0.5, height: 0.375)),
                rectangle: CGRect(x: 2, y: 2, width: 6, height: 3),
                expected: [[26,27,28,29,30,31], [38,39,40,41,42,43], [50,51,52,53,54,55]]),
            Sample(name: "zoom and pan", operation: CropTransform(zoom: 2, x: 1, y: -0.5),
                rectangle: CGRect(x: 6, y: 1, width: 6, height: 4),
                expected: [[18,19,20,21,22,23], [30,31,32,33,34,35],
                           [42,43,44,45,46,47], [54,55,56,57,58,59]]),
            Sample(name: "quarter turn and trim", operation: CropTransform(turns: 1,
                trim: CropBox(x: 0.125, y: 0.25, width: 0.5, height: 1.0/3)),
                rectangle: CGRect(x: 1, y: 3, width: 4, height: 4),
                expected: [[20,32,44,56], [19,31,43,55], [18,30,42,54], [17,29,41,53]]),
            Sample(name: "mirror, turn and zoom", operation: CropTransform(turns: 1, flipped: true, zoom: 2, y: 1),
                rectangle: CGRect(x: 2, y: 6, width: 4, height: 6),
                expected: [[30,42,54,66], [31,43,55,67], [32,44,56,68],
                           [33,45,57,69], [34,46,58,70], [35,47,59,71]]),
            Sample(name: "half turn and square zoom", operation: CropTransform(turns: 2, ratio: 1, zoom: 2),
                rectangle: CGRect(x: 4, y: 2, width: 4, height: 4),
                expected: [[67,66,65,64], [55,54,53,52], [43,42,41,40], [31,30,29,28]]),
            Sample(name: "three turns and square zoom", operation: CropTransform(turns: 3, ratio: 1, zoom: 2),
                rectangle: CGRect(x: 2, y: 4, width: 4, height: 4),
                expected: [[64,52,40,28], [65,53,41,29], [66,54,42,30], [67,55,43,31]]),
            Sample(name: "trim after zoom", operation: CropTransform(zoom: 2,
                trim: CropBox(x: 1.0/6, y: 0.25, width: 0.5, height: 0.5)),
                rectangle: CGRect(x: 4, y: 3, width: 3, height: 2),
                expected: [[40,41,42], [52,53,54]])
        ]

        for sample in samples {
            let recipe = sample.operation
            let image = recipe.canvas(for: size).offsetBy(dx: 103, dy: -41)
            let rect = recipe.imageRect(in: image)
            let upright = CGRect(x: rect.minX - image.minX, y: image.maxY - rect.maxY,
                                 width: rect.width, height: rect.height)
            check(upright, equals: sample.rectangle, sample.name)
            // Independent raster oracle for platforms without Core Image.
            var rows = (0..<8).map { row in (0..<12).map { row*12 + $0 } }
            if recipe.flipped { rows = rows.map { Array($0.reversed()) } }
            for _ in 0..<recipe.turns {
                rows = rows[0].indices.reversed().map { x in rows.map { $0[x] } }
            }
            let x = Int(upright.minX.rounded()), y = Int(upright.minY.rounded())
            let w = Int(upright.width.rounded()), h = Int(upright.height.rounded())
            let result = rows[y..<(y+h)].map { Array($0[x..<(x+w)]) }
            precondition(result == sample.expected, "\(sample.name) produced \(result)")
        }
        let pixels = samples.reduce(0) { $0 + $1.expected.flatMap { $0 }.count }
        print("Checked \(samples.count) explicit crop rectangles and \(pixels) source pixels on an indexed raster")
        #if canImport(CoreImage)
        checkCoreImage(samples)
        print("Core Image matched the full \(pixels)-pixel oracle")
        #endif
    }

    static func check(_ result: CGRect, equals expected: CGRect, _ name: String) {
        precondition(abs(result.minX - expected.minX) < 1e-7 && abs(result.minY - expected.minY) < 1e-7 &&
                     abs(result.width - expected.width) < 1e-7 && abs(result.height - expected.height) < 1e-7,
                     "\(name) got \(result), expected \(expected)")
    }

    #if canImport(CoreImage)
    static func checkCoreImage(_ samples: [Sample]) {
        let context = CIContext(options: [.workingColorSpace: NSNull(), .useSoftwareRenderer: true])
        var bytes = [UInt8]()
        for id in 0..<96 {
            bytes.append(UInt8(id * 2))
            bytes.append(UInt8(255 - id))
            bytes.append(UInt8(id + 24))
            bytes.append(255)
        }
        let input = CIImage(bitmapData: Data(bytes), bytesPerRow: 48, size: size, format: .RGBA8, colorSpace: nil)
        // Sample each pixel at the corresponding point in Core Image's
        // bottom-up coordinate space, independent of bitmap row order.
        func pixel(_ image: CIImage, x: Int, y: Int) -> [UInt8] {
            let location = CGRect(x: image.extent.minX + CGFloat(x), y: image.extent.maxY - 1 - CGFloat(y),
                                  width: 1, height: 1)
            var color = [UInt8](repeating: 0, count: 4)
            color.withUnsafeMutableBytes { buffer in
                context.render(image, toBitmap: buffer.baseAddress!, rowBytes: 4, bounds: location,
                               format: .RGBA8, colorSpace: nil)
            }
            return color
        }
        var palette = [[UInt8]]()
        for id in 0..<96 {
            palette.append(pixel(input, x: id % 12, y: id / 12))
        }
        precondition(Set(palette).count == 96, "Fixture pixels must be distinct")
        for sample in samples {
            let output = sample.operation.crop(input)
            let orientation = CropTransform(turns: sample.operation.turns, flipped: sample.operation.flipped)
            let sheet = orientation.crop(input).extent
            let rect = CGRect(x: output.extent.minX - sheet.minX, y: sheet.maxY - output.extent.maxY,
                              width: output.extent.width, height: output.extent.height)
            check(rect, equals: sample.rectangle, sample.name)
            for (y, row) in sample.expected.enumerated() {
                for (x, id) in row.enumerated() {
                    let actual = pixel(output, x: x, y: y)
                    precondition(actual == palette[id],
                                 "\(sample.name) pixel (\(x), \(y)) is \(actual), expected \(palette[id]) from ID \(id)")
                }
            }
        }
    }
    #endif
}
