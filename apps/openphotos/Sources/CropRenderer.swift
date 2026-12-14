import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import Foundation

extension CropTransform {
    func crop(_ source: CIImage) -> CIImage {
        var output = source
        if flipped { output = output.oriented(.upMirrored) }
        if turns > 0 { for _ in 0..<turns { output = output.oriented(.left) } }
        if vertical != 0 || horizontal != 0 {
            let box = output.extent
            let inset = perspectiveInset(in: box.size)
            let dx = inset.width
            let dy = inset.height
            let filter = CIFilter.perspectiveTransform()
            filter.inputImage = output
            filter.topLeft = CGPoint(x: box.minX + dx, y: box.maxY - dy)
            filter.topRight = CGPoint(x: box.maxX - dx, y: box.maxY + dy)
            filter.bottomLeft = CGPoint(x: box.minX - dx, y: box.minY + dy)
            filter.bottomRight = CGPoint(x: box.maxX + dx, y: box.minY - dy)
            if let warped = filter.outputImage {
                output = warped.cropped(to: box.insetBy(dx: abs(dx), dy: abs(dy)))
            }
        }
        let box = output.extent
        if radians != 0 {
            let transform = CGAffineTransform(translationX: box.midX, y: box.midY).rotated(by: radians)
                .translatedBy(x: -box.midX, y: -box.midY)
            output = output.transformed(by: transform)
        }
        return output.cropped(to: imageRect(in: box))
    }
}
