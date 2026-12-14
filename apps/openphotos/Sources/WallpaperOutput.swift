import UIKit

extension Photo {
    var maySuggestWallpaper: Bool {
        visible && !isVideo && !isScreenshot && excludedFromFeatured != true && wallpaperCopy != true
    }
}

extension Library {
    var wallpaperSuggestions: [Photo] {
        visible.filter(\.maySuggestWallpaper).sorted { lhs, rhs in
            if lhs.favorite != rhs.favorite { return lhs.favorite }
            if lhs.rating != rhs.rating { return lhs.rating > rhs.rating }
            let vertical = lhs.height >= lhs.width
            if vertical != (rhs.height >= rhs.width) { return vertical }
            if lhs.captured != rhs.captured { return lhs.captured > rhs.captured }
            return lhs.id < rhs.id
        }
    }

    func canRenderWallpaper(from source: Photo) -> Bool {
        guard let current = photo(source.id) else { return false }
        return source.maySuggestWallpaper && current.maySuggestWallpaper &&
            current.file == source.file && current.edit == source.edit
    }

    /// Keep the new copy independent of its source. In particular, a wallpaper
    /// shared later should not include the original file's location or caption.
    func saveWallpaper(_ data: Data, from source: Photo) throws {
        guard canRenderWallpaper(from: source) else { throw MediaError.unavailable }
        let name = UUID().uuidString + ".jpg"
        let output = WallpaperPlacement.output
        let now = Date.now
        var copy = Photo(file: name, originalName: "Wallpaper.jpg", captured: now, added: now,
                         width: Int(output.width), height: Int(output.height))
        copy.wallpaperCopy = true
        copy.caption = "Wallpaper"
        copy.keywords = "wallpaper lock screen"
        let target = root.appendingPathComponent(name)
        do {
            try data.write(to: target, options: [.atomic, .completeFileProtection])
            guard change({ $0.photos.append(copy) }) else { throw MediaError.cannotSave }
        } catch {
            removeUnused(name)
            throw error
        }
    }
}

extension WallpaperPlacement {
    /// The clock and date are SwiftUI preview overlays only.
    func jpeg(image: UIImage, dim: Double) throws -> Data {
        let bounds = CGRect(origin: .zero, size: Self.output)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        let area = imageRect(image.size, in: Self.output)
        guard !area.isEmpty, dim.isFinite else { throw MediaError.failedToExport }
        let result = UIGraphicsImageRenderer(bounds: bounds, format: format).image { renderer in
            UIColor.black.setFill()
            renderer.fill(bounds)
            image.draw(in: area)
            if dim > 0 {
                UIColor.black.withAlphaComponent(CGFloat(min(1, dim))).setFill()
                renderer.fill(bounds)
            }
        }
        guard let bytes = result.jpegData(compressionQuality: 0.96) else { throw MediaError.failedToExport }
        return bytes
    }
}
