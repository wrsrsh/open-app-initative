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
        guard let cluster = ReflectionMask.locate(width: patch.width, height: patch.height, near: local,
                                                  tolerance: reach * 0.6, maxDiameter: reach * 1.16,
                                                  excess: patch.excess) else { return nil }
        return EyeCorrection(x: (patch.rect.minX + cluster.center.x) / w,
                             y: (patch.rect.minY + cluster.center.y) / h,
                             radius: (cluster.diameter * 0.75 + 1) / min(w, h))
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
                guard let mask = ReflectionMask.locate(width: patch.width, height: patch.height, near: local,
                                                       tolerance: max(2, reach * 0.65), maxDiameter: reach * 1.6,
                                                       excess: patch.excess) else { continue }
                for index in patch.indices {
                    let i = 4 * index
                    guard mask.pixels.contains(index) else {
                        // Keep overlapping prior repairs when drawing this patch.
                        for channel in i..<(i + 4) { patch.rgba[channel] = 0 }
                        continue
                    }
                    let feather = min(1, max(0, (reach - patch.distance(index, local)) / max(1, reach * 0.26)))
                    let amount = patch.excess(index) * feather
                    patch.rgba[i] = ReflectionMask.corrected(red: patch.rgba[i], green: patch.rgba[i + 1],
                                                             blue: patch.rgba[i + 2], amount: amount)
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
            return ReflectionMask.excess(red: rgba[i], green: rgba[i + 1], blue: rgba[i + 2], alpha: rgba[i + 3])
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
                    .accessibilityValue("\(spots.count) repairs")
                    .accessibilityIdentifier("eye.photo")
                Text(note).font(.callout.weight(.medium)).multilineTextAlignment(.center)
                    .padding(.top, 28)
                    .accessibilityIdentifier("eye.note")
                Button("Undo Last Correction", systemImage: "arrow.uturn.backward") {
                    _ = spots.popLast()
                    note = "Tap each red-eye"
                }.disabled(spots.isEmpty).buttonStyle(.glass)
                    .accessibilityIdentifier("eye.undo")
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
