import Foundation

/// A portrait 9:19.5 wallpaper. Coordinates of the subject are fractions of
/// the corrected source. A single crop drives both the preview and the JPEG.
struct WallpaperPlacement: Equatable, Sendable {
    static let output = CGSize(width: 1170, height: 2535)
    static let aspect = output.width / output.height
    static let zoomRange: ClosedRange<CGFloat> = 1...4
    private(set) var focus = CGPoint(x: 0.5, y: 0.5)
    private(set) var zoom: CGFloat = 1

    private func valid(_ size: CGSize) -> Bool {
        size.width.isFinite && size.height.isFinite && size.width > 0 && size.height > 0
    }

    func sourceCrop(in source: CGSize) -> CGRect {
        guard valid(source) else { return .zero }
        let w = min(source.width, source.height * Self.aspect) / zoom
        let h = w / Self.aspect
        return CGRect(x: min(max(source.width * focus.x - w / 2, 0), source.width - w),
                      y: min(max(source.height * focus.y - h / 2, 0), source.height - h),
                      width: w, height: h)
    }

    func imageRect(_ source: CGSize, in viewport: CGSize) -> CGRect {
        let crop = sourceCrop(in: source)
        guard valid(crop.size), valid(viewport) else { return .zero }
        let scale = max(viewport.width / crop.width, viewport.height / crop.height)
        return CGRect(x: viewport.width / 2 - crop.midX * scale,
                      y: viewport.height / 2 - crop.midY * scale,
                      width: source.width * scale, height: source.height * scale)
    }

    /// A drag moves the picture underneath the frame, without accumulating
    /// hidden overscroll at the edges. The next small gesture works immediately.
    func dragged(_ delta: CGSize, in viewport: CGSize, source: CGSize) -> Self {
        let image = imageRect(source, in: viewport)
        guard valid(image.size), delta.width.isFinite, delta.height.isFinite else { return self }
        var result = self
        result.focus.x -= delta.width / image.width
        result.focus.y -= delta.height / image.height
        return result.clamped(to: source)
    }

    func resized(to newZoom: CGFloat, source: CGSize) -> Self {
        guard newZoom.isFinite, valid(source) else { return self }
        var result = self
        result.zoom = min(max(newZoom, Self.zoomRange.lowerBound), Self.zoomRange.upperBound)
        return result.clamped(to: source)
    }

    private func clamped(to source: CGSize) -> Self {
        let visible = sourceCrop(in: source)
        var result = self
        result.focus = CGPoint(x: visible.midX / source.width, y: visible.midY / source.height)
        return result
    }
}
