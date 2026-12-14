import Foundation

/// One correction is previewed on the active layer and committed as a
/// single history entry. The document keeps its original scale.
struct ToneAdjustment: Equatable {
    var hue = 0.0
    var saturation = 1.0
    var brightness = 0.0
    var blur = 0.0
    var contrast = 1.0
}

/// Selection coordinates use a top-left origin in document points. Core
/// Image reads from the lower left in pixels. Cover each intersected pixel,
/// including when a small selection is viewed at the reduced preview scale.
struct AdjustmentCrop: Equatable {
    let pixels: CGSize
    let topLeft: CGRect
    var bottomLeft: CGRect {
        CGRect(x: topLeft.minX, y: pixels.height - topLeft.maxY, width: topLeft.width, height: topLeft.height)
    }
    var fullLayer: Bool { topLeft == CGRect(origin: .zero, size: pixels) }

    init?(_ selection: CGRect?, canvas: CGSize, pixels: CGSize) {
        let dimensions = [canvas.width, canvas.height, pixels.width, pixels.height]
        guard dimensions.allSatisfy({ $0.isFinite && $0 > 0 }),
              pixels.width.rounded() == pixels.width, pixels.height.rounded() == pixels.height else { return nil }
        let bounds = CGRect(origin: .zero, size: canvas)
        self.pixels = pixels
        guard let selection else {
            topLeft = CGRect(origin: .zero, size: pixels)
            return
        }
        let coords = [selection.origin.x, selection.origin.y, selection.width, selection.height]
        guard coords.allSatisfy(\.isFinite) else { return nil }
        let clipped = selection.standardized.intersection(bounds)
        guard !clipped.isNull, !clipped.isEmpty else { return nil }
        let left = max(0, floor(clipped.minX * pixels.width / canvas.width))
        let top = max(0, floor(clipped.minY * pixels.height / canvas.height))
        let right = min(pixels.width, ceil(clipped.maxX * pixels.width / canvas.width))
        let bottom = min(pixels.height, ceil(clipped.maxY * pixels.height / canvas.height))
        guard left < right && top < bottom else { return nil }
        topLeft = CGRect(x: left, y: top, width: right - left, height: bottom - top)
    }

    func target(scale: CGFloat) -> CGRect {
        guard scale.isFinite, scale > 0 else { return .zero }
        return CGRect(x: topLeft.minX / scale, y: topLeft.minY / scale,
                      width: topLeft.width / scale, height: topLeft.height / scale)
    }
}
