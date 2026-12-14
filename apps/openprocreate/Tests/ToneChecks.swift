import Foundation

enum ToneChecks {
    static func run() {
        let large = CGSize(width: 4096, height: 3152)
        let small = CGSize(width: 1536, height: 1182)
        precondition(AdjustmentCrop(nil, canvas: large, pixels: small)?.fullLayer == true)
        precondition(AdjustmentCrop(.zero, canvas: large, pixels: small) == nil)
        precondition(AdjustmentCrop(.null, canvas: large, pixels: small) == nil)
        precondition(AdjustmentCrop(CGRect(x: 4097, y: 7, width: 3, height: 1), canvas: large, pixels: small) == nil)
        precondition(AdjustmentCrop(nil, canvas: .zero, pixels: small) == nil)
        let clipping = AdjustmentCrop(CGRect(x: -18, y: -8, width: 180, height: 200), canvas: large, pixels: large)!
        precondition(clipping.topLeft == CGRect(x: 0, y: 0, width: 162, height: 192))
        precondition(clipping.bottomLeft == CGRect(x: 0, y: 2960, width: 162, height: 192))
        let first = AdjustmentCrop(CGRect(x: 2, y: 1, width: 0.01, height: 0.01), canvas: large, pixels: small)!
        precondition(first.topLeft.width == 1 && first.topLeft.height == 1)
        var checked = 0
        for page in [large, CGSize(width: 1152, height: 1440), CGSize(width: 2048, height: 2048)] {
            for scale: CGFloat in [1, 0.75, 0.5, 0.375, 0.1875] {
                let pixels = CGSize(width: (page.width * scale).rounded(), height: (page.height * scale).rounded())
                for x in 0...21 {
                    for y in 0...19 {
                        let selection = CGRect(x: CGFloat(x) * page.width / 22,
                                               y: CGFloat(y) * page.height / 20,
                                               width: 125.15, height: 213.41)
                        let area = AdjustmentCrop(selection, canvas: page, pixels: pixels)!
                        let target = area.target(scale: scale)
                        let extent = CGRect(origin: .zero, size: pixels)
                        precondition(extent.contains(area.topLeft))
                        precondition(extent.contains(area.bottomLeft))
                        precondition(area.topLeft.maxY + area.bottomLeft.minY == pixels.height)
                        precondition(area.topLeft.minY + area.bottomLeft.maxY == pixels.height)
                        precondition(area.topLeft.minX == area.bottomLeft.minX)
                        precondition(area.topLeft.size == area.bottomLeft.size)
                        let selected = selection.intersection(CGRect(origin: .zero, size: page))
                        let tolerance = 1.001 / scale
                        precondition(abs(target.minX - selected.minX) <= tolerance)
                        precondition(abs(target.minY - selected.minY) <= tolerance)
                        precondition(abs(target.maxX - selected.maxX) <= tolerance)
                        precondition(abs(target.maxY - selected.maxY) <= tolerance)
                        checked += 1
                    }
                }
            }
        }
        print("Verified \(checked) selection masks at five preview scales")
    }
}
