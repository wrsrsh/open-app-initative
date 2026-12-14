import AVFoundation
import CoreImage
import UIKit

/// A snapshot always points at the chosen version of a video (including a
/// committed trim). The still image edit travels with the item.
struct MemoryFilmItem: Sendable {
    let item: Photo
    let file: URL
}

enum MemoryStills {
    static let canvas = CGSize(width: 720, height: 1280)

    /// Make one temporary video for all stills. Reuse each immutable frame
    /// for the duration of its slide, without retaining a whole album in RAM.
    static func write(_ media: [MemoryFilmItem], timeline: MemoryTimeline, closeUp: Bool, at url: URL,
                      progress: @MainActor @Sendable (Int, Int) -> Void) async throws {
        let pictures = timeline.clips.filter { $0.stillOffset != nil }
        guard !pictures.isEmpty else { return }
        let width = Int(canvas.width), height = Int(canvas.height)
        let writer = try AVAssetWriter(url: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 3_000_000,
                AVVideoMaxKeyFrameIntervalKey: 2,
                AVVideoAllowFrameReorderingKey: false
            ]
        ])
        guard writer.canAdd(input) else { throw MediaError.failedToExport }
        let attributes = CVPixelBufferCreationAttributes(
            pixelFormatType: CVPixelFormatType(rawValue: kCVPixelFormatType_32BGRA),
            size: CVImageSize(width: width, height: height)
        )
        // Attaching the receiver adds its input to the writer.
        let receiver = writer.inputPixelBufferReceiver(for: input, pixelBufferAttributes: attributes)
        try writer.start()
        defer { if writer.status == .writing { writer.cancelWriting() } }
        writer.startSession(atSourceTime: .zero)
        guard let pool = receiver.pixelBufferPool else { throw MediaError.failedToExport }
        let context = CIContext(options: [.cacheIntermediates: false])
        let scale = MemoryTimeline.scale
        for (index, clip) in pictures.enumerated() {
            try Task.checkCancellation()
            await progress(index + 1, pictures.count)
            let source = media[clip.index]
            guard let start = clip.stillOffset,
                  let image = await PhotoRenderer.load(source.file, movie: false, edit: source.item.edit,
                                                       size: 2160)?.cgImage else { throw MediaError.unreadable }
            let frame = try render(image, closeUp: closeUp, pool: pool, context: context)
            var offset: Int64 = 0
            while offset < clip.length {
                try Task.checkCancellation()
                let time = CMTime(value: start + offset, timescale: scale)
                try await receiver.append(frame, with: time)
                offset += Int64(scale) / 2
            }
        }
        writer.endSession(atSourceTime: CMTime(value: timeline.stillTime, timescale: scale))
        receiver.finish()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? MediaError.failedToExport }
    }

    private static func render(_ bitmap: CGImage, closeUp: Bool, pool: CVMutablePixelBuffer.Pool,
                               context: CIContext) throws -> CVReadOnlyPixelBuffer {
        let source = CIImage(cgImage: bitmap)
        let size = source.extent.size
        let bounds = CGRect(origin: .zero, size: canvas)
        let fit = MemoryTimeline.frame(size, in: canvas, closeUp: closeUp)
        let zoom = max(canvas.width / size.width, canvas.height / size.height) * 1.25
        let backing = source.transformed(by: CGAffineTransform(a: zoom, b: 0, c: 0, d: zoom,
            tx: (canvas.width - zoom * size.width) / 2, ty: (canvas.height - zoom * size.height) / 2))
            .clampedToExtent()
            .applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: MemoryGrade.backdropSaturation])
            .applyingFilter("CIGaussianBlur", parameters: [kCIInputRadiusKey: 58.0])
            .cropped(to: bounds)
        let shadow = CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: MemoryGrade.backdropShade)).cropped(to: bounds)
        let foreground = source.transformed(by: CGAffineTransform(a: fit.width / size.width, b: 0,
            c: 0, d: fit.height / size.height, tx: fit.minX, ty: fit.minY))
        let result = foreground.composited(over: shadow.composited(over: backing)).cropped(to: bounds)
        let buffer = try pool.makeMutablePixelBuffer()
        buffer.withUnsafeBuffer { pixelBuffer in
            context.render(result, to: pixelBuffer, bounds: bounds, colorSpace: CGColorSpaceCreateDeviceRGB())
        }
        return CVReadOnlyPixelBuffer(buffer)
    }
}
