import SwiftUI

/// The player and mixer show the same rendered version of a still. The
/// background and foreground share one decoded image, including any edits.
struct MemoryStill: View {
    @Environment(Library.self) private var library
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: Photo
    let closeUp: Bool
    var card = false
    var didRender: ((Bool) -> Void)?
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        GeometryReader { geometry in
            let viewport = geometry.size
            ZStack {
                Color.black
                if let image {
                    let frame = MemoryTimeline.frame(image.size, in: viewport, closeUp: closeUp, card: card)
                    Image(uiImage: image).resizable().scaledToFill()
                        .frame(width: viewport.width, height: viewport.height)
                        .scaleEffect(1.25).saturation(MemoryGrade.backdropSaturation)
                        .blur(radius: 40, opaque: true)
                        .overlay(Color.black.opacity(MemoryGrade.backdropShade))
                        .accessibilityHidden(true)
                    Image(uiImage: image).resizable()
                        .frame(width: frame.width, height: frame.height)
                        .offset(y: frame.midY - viewport.height / 2)
                        .accessibilityLabel(item.accessibilityText.isEmpty ? item.title : item.accessibilityText)
                } else if failed {
                    Label("Unable to load photo", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.white)
                }
            }
            .frame(width: viewport.width, height: viewport.height)
            .clipped()
        }
        .task(id: "\(item.id)-\(item.edit.hashValue)") {
            failed = false
            let loaded = await PhotoRenderer.load(library.mediaURL(item), movie: item.isVideo, edit: item.edit,
                                                  size: card ? 1200 : 1800)
            guard !Task.isCancelled else { return }
            if let didRender { didRender(lightControls(for: loaded)) }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                image = loaded
                failed = loaded == nil
            }
        }
    }

    private func lightControls(for image: UIImage?) -> Bool {
        guard let bitmap = image?.cgImage else { return false }
        var gray: UInt8 = 0
        return withUnsafeMutableBytes(of: &gray) { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                                          bytesPerRow: 1, space: CGColorSpaceCreateDeviceGray(),
                                          bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(bitmap, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return buffer[0] > 150
        }
    }
}
