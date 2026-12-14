import SwiftUI

// Spots refer to the orientation-normalized source. A later crop or rotation
// moves the repaired pixels along with the rest of the original picture.
struct EyeCorrection: Hashable, Codable, Sendable {
    let x: Double
    let y: Double
    let radius: Double

    static func detect(_ touch: CGPoint, canvas: CGSize, image: UIImage) -> EyeCorrection? {
        guard let bitmap = image.cgImage, canvas.width > 0, canvas.height > 0 else { return nil }
        let w = Double(bitmap.width), h = Double(bitmap.height)
        let tap = CGPoint(x: touch.x / canvas.width * w, y: touch.y / canvas.height * h)
        let reach = max(5, min(w, h) * 0.055)
        guard let patch = Pixels(bitmap, center: tap, reach: reach) else { return nil }
        let local = CGPoint(x: tap.x - patch.rect.minX, y: tap.y - patch.rect.minY)
        let red = patch.indices.map { patch.excess($0) > 0.32 }
        let candidates = patch.indices.filter { red[$0] }
        guard let seed = candidates.min(by: { patch.distance($0, local) < patch.distance($1, local) }),
              patch.distance(seed, local) <= reach * 0.6 else { return nil }

        // Only accept a small compact cluster. Broad areas of red, such as
        // a scarf or a vivid sky, must leave the image and undo stack intact.
        var queue = [seed], seen = Set([seed])
        var left = patch.width, top = patch.height, right = -1, bottom = -1
        while let index = queue.popLast() {
            let col = index % patch.width, row = index / patch.width
            if col == 0 || row == 0 || col + 1 == patch.width || row + 1 == patch.height { return nil }
            left = min(left, col); top = min(top, row); right = max(right, col); bottom = max(bottom, row)
            for dy in -1...1 {
                for dx in -1...1 {
                    let neighbor = index + dy * patch.width + dx
                    if red[neighbor] && seen.insert(neighbor).inserted { queue.append(neighbor) }
                }
            }
        }
        let dx = Double(right - left + 1), dy = Double(bottom - top + 1)
        let diameter = max(dx, dy)
        guard seen.count >= 4, diameter <= reach * 1.16,
              diameter <= 2.4 * min(dx, dy), Double(seen.count) >= 0.28 * dx * dy else { return nil }
        return EyeCorrection(x: (patch.rect.minX + Double(left + right + 1) * 0.5) / w,
                             y: (patch.rect.minY + Double(top + bottom + 1) * 0.5) / h,
                             radius: (diameter * 0.75 + 1) / min(w, h))
    }

    static func render(_ spots: [Self], on image: UIImage) -> UIImage {
        guard !spots.isEmpty, let bitmap = image.cgImage else { return image }
        let size = CGSize(width: bitmap.width, height: bitmap.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
            for spot in spots {
                let center = CGPoint(x: spot.x * size.width, y: spot.y * size.height)
                let reach = spot.radius * min(size.width, size.height)
                guard let patch = Pixels(bitmap, center: center, reach: reach) else { continue }
                let local = CGPoint(x: center.x - patch.rect.minX, y: center.y - patch.rect.minY)
                for index in patch.indices {
                    let excess = patch.excess(index)
                    guard excess > 0 else { continue }
                    let feather = min(1, max(0, (reach - patch.distance(index, local)) / max(1, reach * 0.26)))
                    let amount = excess * feather
                    let i = 4 * index
                    let red = Double(patch.rgba[i])
                    let target = (Double(patch.rgba[i + 1]) + Double(patch.rgba[i + 2])) / 2
                    patch.rgba[i] = UInt8(clamping: Int((red + (target - red) * amount).rounded()))
                }
                if let repaired = patch.context.makeImage() { UIImage(cgImage: repaired).draw(in: patch.rect) }
            }
        }
    }

    private struct Pixels {
        let width: Int
        let height: Int
        let context: CGContext
        let rect: CGRect
        let rgba: UnsafeMutablePointer<UInt8>
        var indices: Range<Int> { 0..<(width * height) }

        init?(_ source: CGImage, center: CGPoint, reach: Double) {
            let box = CGRect(x: center.x - reach, y: center.y - reach, width: reach * 2, height: reach * 2)
                .integral.intersection(CGRect(x: 0, y: 0, width: source.width, height: source.height))
            guard box.width > 1, box.height > 1, let patch = source.cropping(to: box) else { return nil }
            width = patch.width
            height = patch.height
            rect = box
            let config = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
            guard let surface = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: config), let ptr = surface.data else { return nil }
            context = surface
            rgba = ptr.assumingMemoryBound(to: UInt8.self)
            surface.draw(patch, in: CGRect(origin: .zero, size: rect.size))
        }

        func distance(_ index: Int, _ point: CGPoint) -> Double {
            hypot(Double(index % width) + 0.5 - point.x, Double(index / width) + 0.5 - point.y)
        }
        func excess(_ index: Int) -> Double {
            let i = index * 4
            let r = Double(rgba[i])
            let rest = Double(max(rgba[i + 1], rgba[i + 2]))
            guard r > 74, rgba[i + 3] > 200 else { return 0 }
            return min(1, max(0, (r - rest * 1.35 - 16) / 52))
        }
    }
}

struct EyeEditor: View {
    @Environment(\.dismiss) private var dismiss
    let source: UIImage
    let original: [EyeCorrection]
    let save: ([EyeCorrection]) -> Void
    @State private var spots: [EyeCorrection] = []
    @State private var preview: UIImage?
    @State private var note = "Tap each red-eye"

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()
                Image(uiImage: preview ?? source).resizable().scaledToFit()
                    .overlay {
                        GeometryReader { geo in
                            Color.clear.contentShape(Rectangle()).onTapGesture { point in
                                correct(point, canvas: geo.size)
                            }
                        }
                    }
                    .accessibilityLabel("Photo for Red-Eye Correction")
                    .accessibilityIdentifier("eye.photo")
                Text(note).font(.callout.weight(.medium)).multilineTextAlignment(.center)
                    .padding(.top, 28)
                    .accessibilityIdentifier("eye.note")
                Button("Undo Last Correction", systemImage: "arrow.uturn.backward") {
                    _ = spots.popLast()
                    note = "Tap each red-eye"
                }.disabled(spots.isEmpty).buttonStyle(.glass)
                Text("Check the original photo before filters and cropping. Corrections stay with the photo when you change the crop.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 30)
                    .padding(.bottom, 9)
            }
            .navigationTitle("Red-Eye").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }.accessibilityIdentifier("eye.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { save(spots); dismiss() }.disabled(spots == original)
                        .accessibilityIdentifier("eye.save")
                }
            }
            .onAppear { spots = original }
            .task(id: spots) {
                let current = spots
                let image = await Task.detached { EyeCorrection.render(current, on: source) }.value
                if !Task.isCancelled { preview = image }
            }
        }
    }

    private func correct(_ point: CGPoint, canvas: CGSize) {
        guard let repair = EyeCorrection.detect(point, canvas: canvas, image: preview ?? source) else {
            note = "Did not find a red-eye to correct"
            return
        }
        spots.append(repair)
        note = "Red-eye corrected"
    }
}
