import Foundation

/// A small top-to-bottom sRGB raster. Search presets use averages from the
/// catalog, but the inspection tool and the dots in the viewer use this photo.
struct PhotoPalette: Sendable {
    struct Swatch: Identifiable, Equatable, Sendable {
        let id: Int
        let unit: CGPoint
        let rgb: Int
    }

    let side: Int
    private let colors: [Int?]

    init?(side: Int, premultipliedRGBA bytes: [UInt8]) {
        guard (9...256).contains(side), bytes.count == side * side * 4 else { return nil }
        self.side = side
        colors = stride(from: 0, to: bytes.count, by: 4).map { i -> Int? in
            let alpha = Int(bytes[i + 3])
            guard alpha > 0 else { return nil }
            func channel(_ n: Int) -> Int { min(255, (Int(bytes[i + n]) * 255 + alpha / 2) / alpha) }
            return (channel(0) << 16) | (channel(1) << 8) | channel(2)
        }
    }

    private func swatch(x: Int, y: Int) -> Swatch? {
        let index = y * side + x
        guard let rgb = colors[index] else { return nil }
        let unit = CGPoint(x: (CGFloat(x) + 0.5) / CGFloat(side), y: (CGFloat(y) + 0.5) / CGFloat(side))
        return Swatch(id: index, unit: unit, rgb: rgb)
    }

    /// Keep tracking at the nearest pixel while the finger crosses the edge.
    func sample(at unit: CGPoint) -> Swatch? {
        guard unit.x.isFinite, unit.y.isFinite else { return nil }
        func pixel(_ value: CGFloat) -> Int {
            min(side - 1, Int(max(0, min(1, value)) * CGFloat(side)))
        }
        return swatch(x: pixel(unit.x), y: pixel(unit.y))
    }

    /// Start with a visually distinctive pigment, then add contrasting colors
    /// from different regions. Leave uniform areas clear of duplicate buttons.
    func representativeSpots() -> [Swatch] {
        let margin = max(1, side / 10)
        let step = max(1, side / 32)
        let positions = stride(from: margin, to: side - margin, by: step)
        var candidates = [Swatch]()
        var red = 0, green = 0, blue = 0
        for y in positions {
            for x in positions {
                guard let candidate = swatch(x: x, y: y) else { continue }
                let rgb = candidate.rgb
                red += (rgb >> 16) & 255
                green += (rgb >> 8) & 255
                blue += rgb & 255
                candidates.append(candidate)
            }
        }
        let count = candidates.count
        guard count > 0 else { return [] }
        let average = ((red / count) << 16) | ((green / count) << 8) | (blue / count)
        var chosen = [Swatch]()
        while chosen.count < 6 {
            var best: Swatch?
            var bestScore = -Double.infinity
            for item in candidates {
                let point = item.unit
                let center = hypot(point.x - 0.5, point.y - 0.5)
                let rgb = item.rgb
                let r = (rgb >> 16) & 255, g = (rgb >> 8) & 255, b = rgb & 255
                let saturation = Double(max(r, g, b) - min(r, g, b))
                var difference = Double.infinity
                var spacing = CGFloat.infinity
                for existing in chosen {
                    spacing = min(spacing, hypot(existing.unit.x - point.x, existing.unit.y - point.y))
                    difference = min(difference, PhotoIdea.distance(existing.rgb, rgb))
                }
                guard spacing >= 0.215, difference >= 57 else { continue }
                let weight: Double
                if chosen.isEmpty {
                    weight = PhotoIdea.distance(average, rgb) + saturation * 0.8 - Double(center) * 110
                } else {
                    weight = difference + Double(spacing) * 145 + saturation * 0.22
                }
                if weight > bestScore { bestScore = weight; best = item }
            }
            guard let best else { break }
            chosen.append(best)
        }
        return chosen
    }
}

/// The fitted photograph and all swatches share the same coordinate transform.
struct PinViewport: Equatable, Sendable {
    let bounds: CGSize
    let aspect: CGFloat
    let zoom: CGFloat
    let offset: CGSize
    let pictureFrame: CGRect

    init(bounds: CGSize, aspect: CGFloat, zoom: CGFloat = 1, offset: CGSize = .zero) {
        let width = bounds.width.isFinite ? max(1, bounds.width) : 1
        let height = bounds.height.isFinite ? max(1, bounds.height) : 1
        self.bounds = CGSize(width: width, height: height)
        self.aspect = aspect.isFinite ? min(60, max(1 / 60, aspect)) : 1
        self.zoom = zoom.isFinite ? min(5, max(1, zoom)) : 1
        let w = min(width, height * self.aspect) * self.zoom
        let h = min(height, width / self.aspect) * self.zoom
        func limit(_ value: CGFloat, overflow: CGFloat) -> CGFloat {
            let extent = max(0, overflow / 2)
            return value.isFinite ? min(extent, max(-extent, value)) : 0
        }
        self.offset = CGSize(width: limit(offset.width, overflow: w - width),
                             height: limit(offset.height, overflow: h - height))
        pictureFrame = CGRect(x: (width - w) / 2 + self.offset.width,
                              y: (height - h) / 2 + self.offset.height, width: w, height: h)
    }

    func screen(_ unit: CGPoint) -> CGPoint {
        CGPoint(x: pictureFrame.minX + unit.x * pictureFrame.width,
                y: pictureFrame.minY + unit.y * pictureFrame.height)
    }

    func unit(at point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - pictureFrame.minX) / pictureFrame.width,
                y: (point.y - pictureFrame.minY) / pictureFrame.height)
    }

    func panned(_ delta: CGSize) -> Self {
        Self(bounds: bounds, aspect: aspect, zoom: zoom,
             offset: CGSize(width: offset.width + delta.width, height: offset.height + delta.height))
    }

    func zoomed(by factor: CGFloat, around point: CGPoint) -> Self {
        guard factor.isFinite, point.x.isFinite, point.y.isFinite else { return self }
        let next = min(5, max(1, zoom * factor))
        let relative = next / zoom
        let x = point.x - bounds.width / 2
        let y = point.y - bounds.height / 2
        let nextOffset = CGSize(width: x + (offset.width - x) * relative,
                                height: y + (offset.height - y) * relative)
        return Self(bounds: bounds, aspect: aspect, zoom: next, offset: nextOffset)
    }
}
