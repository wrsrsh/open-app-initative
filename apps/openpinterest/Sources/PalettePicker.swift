import SwiftUI

extension PhotoPalette {
    @MainActor
    static func raster(_ image: UIImage) -> PhotoPalette? {
        guard let original = image.cgImage, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let side = 72
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = bytes.withUnsafeMutableBytes { storage -> Bool in
            let flags = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
            guard let context = CGContext(data: storage.baseAddress, width: side, height: side,
                                          bitsPerComponent: 8, bytesPerRow: side * 4,
                                          space: space, bitmapInfo: flags) else { return false }
            context.interpolationQuality = .high
            context.draw(original, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? PhotoPalette(side: side, premultipliedRGBA: bytes) : nil
    }
}

/// A drag previews a small spot continuously. Commit the color on release,
/// so a new grid of recommendations isn't sorted on every touch event.
struct PalettePicker: View {
    let desk: DiscoveryDesk
    let pin: PhotoIdea
    @Binding var selected: Int
    @Binding var custom: PhotoPalette.Swatch?
    @State private var palette: PhotoPalette?
    @State private var image: UIImage?
    @State private var failed = false
    @GestureState private var inspection: PhotoPalette.Swatch?

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image {
                    Image(uiImage: image).resizable().interpolation(.high)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .contentShape(Rectangle())
                        .accessibilityLabel("Sample the photo")
                        .accessibilityIdentifier("color-image")
                        .gesture(pick(size: geo.size))
                        .onTapGesture { point in custom = swatch(at: point, size: geo.size) }
                    presets(size: geo.size)
                        .opacity(inspection == nil ? 1 : 0.2)
                    if let probe = inspection ?? custom {
                        indicator(probe, size: geo.size)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                } else if failed {
                    ContentUnavailableView("Photo unavailable", systemImage: "photo.badge.exclamationmark")
                } else { ProgressView() }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .task(id: pin.id) {
            let loaded = await IdeaImages.image(pin, desk: desk, full: true)
            guard !Task.isCancelled else { return }
            if let loaded {
                image = loaded
                palette = PhotoPalette.raster(loaded)
            } else { failed = true }
        }
    }

    private func swatch(at point: CGPoint, size: CGSize) -> PhotoPalette.Swatch? {
        palette?.sample(at: CGPoint(x: point.x / max(1, size.width), y: point.y / max(1, size.height)))
    }

    private func pick(size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .updating($inspection) { gesture, focus, _ in
                focus = swatch(at: gesture.location, size: size)
            }
            .onEnded { gesture in
                if let spot = swatch(at: gesture.location, size: size) { custom = spot }
            }
    }

    private func presets(size: CGSize) -> some View {
        ForEach(pin.samples.indices, id: \.self) { index in
            let chosen = custom == nil && selected == index
            Button {
                custom = nil
                selected = index
            } label: {
                Circle().fill(Color(pin: pin.samples[index])).frame(width: 29, height: 29)
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .overlay {
                        if chosen { Circle().stroke(.black, lineWidth: 3).padding(-4) }
                    }
                    .shadow(color: .black.opacity(0.45), radius: 4)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Color \(index + 1)")
            .accessibilityValue(String(format: "#%06X", pin.samples[index]))
            .accessibilityIdentifier("sample-\(index)")
            .accessibilityAddTraits(chosen ? .isSelected : [])
            .position(x: size.width * CGFloat((index % 3) * 2 + 1) / 6,
                      y: size.height * CGFloat((index / 3) * 2 + 1) / 6)
        }
    }

    @ViewBuilder
    private func indicator(_ probe: PhotoPalette.Swatch, size: CGSize) -> some View {
        let point = CGPoint(x: probe.unit.x * size.width, y: probe.unit.y * size.height)
        let x = max(55, min(size.width - 55, point.x))
        let y = point.y > 82 ? point.y - 55 : point.y + 55
        Circle().fill(Color(pin: probe.rgb))
            .frame(width: 22, height: 22)
            .overlay(Circle().stroke(.white, lineWidth: 3))
            .overlay(Circle().stroke(.black, lineWidth: 1).padding(-2))
            .shadow(radius: 3).position(point)
        HStack(spacing: 5) {
            Circle().fill(Color(pin: probe.rgb)).frame(width: 23, height: 23)
                .overlay(Circle().stroke(.white.opacity(0.5)))
            Text(String(format: "#%06X", probe.rgb))
                .font(.caption.monospaced().bold()).foregroundStyle(.white)
        }
        .padding(7).background(.black.opacity(0.84), in: Capsule())
        .fixedSize().position(x: x, y: y)
    }
}
