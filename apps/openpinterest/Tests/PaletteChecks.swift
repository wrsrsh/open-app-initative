import Foundation

enum PaletteChecks {
    static func run() {
        let side = 72
        var bytes = [UInt8]()
        for y in 0..<side {
            for x in 0..<side {
                let rgb = [0xAA0404, 0x04D72C, 0x114CAA, 0x261332, 0xFBFBFB, 0xEBBB22][(y / 36) * 3 + (x / 24)]
                bytes += [UInt8(rgb >> 16), UInt8(rgb >> 8 & 255), UInt8(rgb & 255), 255]
            }
        }
        precondition(PhotoPalette(side: Int.max, premultipliedRGBA: bytes) == nil)
        precondition(PhotoPalette(side: side, premultipliedRGBA: bytes + [0]) == nil)
        let palette = PhotoPalette(side: side, premultipliedRGBA: bytes)!
        precondition(palette.sample(at: CGPoint(x: CGFloat.infinity, y: 0)) == nil)
        precondition(palette.sample(at: CGPoint(x: -1, y: -1))?.rgb == 0xAA0404)
        precondition(palette.sample(at: CGPoint(x: 3, y: 0))?.rgb == 0x114CAA)
        precondition(palette.sample(at: CGPoint(x: 0, y: 1))?.rgb == 0x261332)
        precondition(palette.sample(at: CGPoint(x: 1, y: 1))?.rgb == 0xEBBB22)
        let spots = palette.representativeSpots()
        precondition(spots.count == 6 && Set(spots.map(\.rgb)).count == 6)
        precondition(palette.representativeSpots() == spots)
        for spot in spots {
            precondition(palette.sample(at: spot.unit) == spot)
            for other in spots where other != spot {
                precondition(hypot(spot.unit.x - other.unit.x, spot.unit.y - other.unit.y) >= 0.215)
            }
        }
        bytes = [UInt8](repeating: 0, count: 9 * 9 * 4)
        precondition(PhotoPalette(side: 9, premultipliedRGBA: bytes)!.representativeSpots().isEmpty)
        bytes.replaceSubrange(0..<4, with: [120, 8, 32, 128])
        precondition(PhotoPalette(side: 9, premultipliedRGBA: bytes)!.sample(at: .zero)?.rgb == 0xEF1040)
        let plain = PhotoPalette(side: 9, premultipliedRGBA: [UInt8](repeating: 255, count: 9 * 9 * 4))!
        precondition(plain.representativeSpots().count == 1)
        precondition(plain.representativeSpots().first?.unit == CGPoint(x: 0.5, y: 0.5))

        func close(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 0.0001 }
        let sizes = [CGSize(width: 430, height: 836), CGSize(width: 320, height: 520),
                     CGSize(width: 768, height: 1024), CGSize(width: 1180, height: 750)]
        var checked = 0
        for bounds in sizes {
            for ratio: CGFloat in [1 / 7, 0.667, 0.8, 1, 1.5, 4, 60] {
                for scale: CGFloat in [-2, 1, 1.05, 1.25, 2, 3.2, 5, 7] {
                    let view = PinViewport(bounds: bounds, aspect: ratio, zoom: scale)
                    precondition((1...5).contains(view.zoom))
                    for x: CGFloat in [-2000, -217, 0, 159, 1320] {
                        for y: CGFloat in [-3787, -172, 0, 132, 2943] {
                            let pan = view.panned(CGSize(width: x, height: y))
                            let frame = pan.pictureFrame
                            if frame.width > bounds.width {
                                precondition(frame.minX <= 0.0001 && frame.maxX >= bounds.width - 0.0001)
                            } else { precondition(close(pan.offset.width, 0)) }
                            if frame.height > bounds.height {
                                precondition(frame.minY <= 0.0001 && frame.maxY >= bounds.height - 0.0001)
                            } else { precondition(close(pan.offset.height, 0)) }
                            for spot in spots {
                                let restored = pan.unit(at: pan.screen(spot.unit))
                                precondition(close(restored.x, spot.unit.x) && close(restored.y, spot.unit.y))
                                checked += 1
                            }
                            let reset = pan.zoomed(by: 0.01, around: .zero)
                            precondition(reset.zoom == 1 && reset.offset == .zero)
                        }
                    }
                }
            }
        }
        let anchor = CGPoint(x: 70, y: 640)
        let fitted = PinViewport(bounds: CGSize(width: 400, height: 800), aspect: 0.5)
        let zoomed = fitted.zoomed(by: 3, around: anchor)
        precondition(zoomed.unit(at: anchor) == fitted.unit(at: anchor))
        precondition(zoomed.zoomed(by: 1 / 3, around: anchor) == fitted)
        precondition(zoomed.zoomed(by: .nan, around: anchor) == zoomed)
        print("Verified palette extraction, transparency, distinct shades and \(checked) zoomed color locations")
    }
}
