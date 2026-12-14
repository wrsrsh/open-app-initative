import Foundation

@main
struct CheckWallpaperPlacement {
    static func near(_ a: CGFloat, _ b: CGFloat, tolerance: CGFloat = 0.000_01) {
        precondition(a.isFinite && b.isFinite && abs(a - b) < tolerance, "\(a) differs from \(b)")
    }

    static func main() {
        let original = WallpaperPlacement()
        let output = WallpaperPlacement.output
        near(output.width / output.height, 9 / 19.5)
        precondition(original.sourceCrop(in: .zero) == .zero)
        precondition(original.imageRect(output, in: .zero) == .zero)
        precondition(original.dragged(CGSize(width: CGFloat.nan, height: 12), in: output, source: output) == original)
        precondition(original.resized(to: .infinity, source: output) == original)
        var cases = 0
        for source in [CGSize(width: 5, height: 1), CGSize(width: 1, height: 9),
                       CGSize(width: 4032, height: 3024), CGSize(width: 3024, height: 4032),
                       CGSize(width: 962, height: 962), CGSize(width: 1080, height: 2338), output] {
            for step in -5...25 {
                let framing = original.resized(to: CGFloat(step) / 5, source: source)
                precondition(WallpaperPlacement.zoomRange.contains(framing.zoom))
                for previewWidth: CGFloat in [102, 221.5, 390, 575] {
                    let size = CGSize(width: previewWidth, height: previewWidth / WallpaperPlacement.aspect)
                    for dx in -5...5 {
                        for dy in -5...5 {
                            let drag = CGSize(width: CGFloat(dx) * size.width * 0.41,
                                              height: CGFloat(dy) * size.height * 0.42)
                            let moved = framing.dragged(drag, in: size, source: source)
                            let crop = moved.sourceCrop(in: source)
                            near(crop.width / crop.height, WallpaperPlacement.aspect)
                            precondition(crop.minX > -0.000_01 && crop.maxX < source.width + 0.000_01)
                            precondition(crop.minY > -0.000_01 && crop.maxY < source.height + 0.000_01)
                            let preview = moved.imageRect(source, in: size)
                            let rendered = moved.imageRect(source, in: output)
                            near(preview.minX / size.width, rendered.minX / output.width)
                            near(preview.minY / size.height, rendered.minY / output.height)
                            near(preview.maxX / size.width, rendered.maxX / output.width)
                            near(preview.maxY / size.height, rendered.maxY / output.height)
                            precondition(preview.minX < 0.000_01 && preview.minY < 0.000_01)
                            precondition(preview.maxX > size.width - 0.000_01 && preview.maxY > size.height - 0.000_01)
                            near(crop.midX, moved.focus.x * source.width)
                            near(crop.midY, moved.focus.y * source.height)
                            cases += 1
                        }
                    }
                }
            }
        }
        let edge = original.resized(to: 2, source: output).dragged(CGSize(width: 10_000, height: 10_000),
                                                                    in: output, source: output)
        let nudge = edge.dragged(CGSize(width: -2, height: -2), in: output, source: output)
        near(nudge.sourceCrop(in: output).minX, 1)
        near(nudge.sourceCrop(in: output).minY, 1)
        print("Verified \(cases) wallpaper crops, preview/export agreement and edge recovery")
    }
}
