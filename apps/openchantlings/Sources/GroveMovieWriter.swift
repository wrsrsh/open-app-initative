import AVFoundation
import CoreGraphics
import CoreVideo

struct GroveMovie: Sendable {
    let url: URL
    let duration: Double
    let size: CGSize
    let audible: Bool

    func discard() { try? FileManager.default.removeItem(at: url) }
}

enum GroveMovieWriter {
    typealias Progress = @MainActor @Sendable (String, Double) -> Void
    enum Failure: LocalizedError {
        case picture, audio, invalidMovie
        var errorDescription: String? {
            switch self {
            case .picture: "Couldn’t render this view of the clearing."
            case .audio: "Couldn’t add the voices. Try making a silent movie."
            case .invalidMovie: "The finished movie didn’t match this take. Please try again."
            }
        }
    }

    static func make(_ plan: GroveMoviePlan, progress: @escaping Progress) async throws -> GroveMovie {
        let key = "OpenChantlings-" + UUID().uuidString
        let temporary = URL.temporaryDirectory
        let stage = temporary.appendingPathComponent(key + "-stage.mp4")
        let song = temporary.appendingPathComponent(key + "-song.wav")
        let output = temporary.appendingPathComponent(key + ".mp4")
        var accepted = false
        defer {
            try? FileManager.default.removeItem(at: stage)
            try? FileManager.default.removeItem(at: song)
            if !accepted { try? FileManager.default.removeItem(at: output) }
        }
        try Task.checkCancellation()
        try await draw(plan, file: plan.withSound ? stage : output, progress: progress)
        if plan.withSound {
            try Task.checkCancellation()
            await progress("Rendering voices", 0.81)
            let data = plan.take.wave(sampleRate: GroveMoviePlan.rate)
            guard data.count == 44 + plan.sampleCount * 2 else { throw Failure.audio }
            try Task.checkCancellation()
            try data.write(to: song, options: [.atomic, .completeFileProtection])
            await progress("Adding voices", 0.89)
            try await mix(stage: stage, sound: song, at: output)
        }
        try Task.checkCancellation()
        await progress("Checking movie", 0.98)
        let movie = try await inspect(output, expected: plan)
        try Task.checkCancellation()
        accepted = true
        return movie
    }

    private static func draw(_ plan: GroveMoviePlan, file: URL, progress: Progress) async throws {
        let size = GroveMoviePlan.size
        let width = Int(size.width), height = Int(size.height)
        let writer = try AVAssetWriter(url: file, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 3_600_000,
                AVVideoMaxKeyFrameIntervalKey: GroveMoviePlan.framesPerSecond,
                AVVideoAllowFrameReorderingKey: false
            ]
        ])
        guard writer.canAdd(input) else { throw Failure.picture }
        let attributes = CVPixelBufferCreationAttributes(
            pixelFormatType: CVPixelFormatType(rawValue: kCVPixelFormatType_32BGRA),
            size: CVImageSize(width: width, height: height))
        let receiver = writer.inputPixelBufferReceiver(for: input, pixelBufferAttributes: attributes)
        try writer.start()
        defer { if writer.status == .writing { writer.cancelWriting() } }
        writer.startSession(atSourceTime: .zero)
        guard let pool = receiver.pixelBufferPool else { throw Failure.picture }
        let timescale = Int32(GroveMoviePlan.rate)
        let weight = plan.withSound ? 0.80 : 0.96
        for index in 0..<plan.frameCount {
            try Task.checkCancellation()
            if index.isMultiple(of: 6) {
                await progress("Drawing the clearing", weight * Double(index) / Double(plan.frameCount))
            }
            let frame = try picture(plan.pose(at:index), closeUp:plan.closeUp, using:pool)
            let time = CMTime(value:Int64(plan.sample(at:index)),timescale:timescale)
            try await receiver.append(frame,with:time)
        }
        writer.endSession(atSourceTime: CMTime(value:Int64(plan.sampleCount),timescale:timescale))
        receiver.finish()
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? Failure.picture }
    }

    private static func picture(_ pose: GrovePose, closeUp: Bool,
                                using pool: CVMutablePixelBuffer.Pool) throws -> CVReadOnlyPixelBuffer {
        // Draw directly into a pool buffer. There is no window capture, asset
        // readback, or in-memory array of rendered frames.
        var buffer = try pool.makeMutablePixelBuffer()
        let size = GroveMoviePlan.size
        try buffer.accessUnsafeMutableRawPlaneBytes { planes in
            let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
            guard let first = planes.first, let base = first.bytes.baseAddress,
                  let graphics = CGContext(data:base, width:Int(size.width), height:Int(size.height),
                                           bitsPerComponent:8, bytesPerRow:first.properties.bytesPerRow,
                                           space:CGColorSpaceCreateDeviceRGB(), bitmapInfo:info)
            else { throw Failure.picture }
            graphics.translateBy(x:0,y:size.height)
            graphics.scaleBy(x:1,y:-1)
            GroveRenderer.draw(pose,context:graphics,target:size,closeUp:closeUp)
        }
        return CVReadOnlyPixelBuffer(buffer)
    }

    private static func mix(stage: URL, sound: URL, at output: URL) async throws {
        let picture = AVURLAsset(url:stage)
        let wave = AVURLAsset(url:sound)
        let composition = AVMutableComposition()
        for (asset, type) in [(picture,AVMediaType.video), (wave,AVMediaType.audio)] {
            try Task.checkCancellation()
            guard let source = try await asset.loadTracks(withMediaType:type).first,
                  let track = composition.addMutableTrack(withMediaType:type,
                                                          preferredTrackID:kCMPersistentTrackID_Invalid)
            else { throw Failure.audio }
            let range = try await source.load(.timeRange)
            try track.insertTimeRange(range,of:source,at:.zero)
        }
        try Task.checkCancellation()
        guard let session = AVAssetExportSession(asset:composition,presetName:AVAssetExportPresetHighestQuality)
        else { throw Failure.audio }
        try await session.export(to:output,as:.mp4)
    }

    static func inspect(_ output: URL, expected plan: GroveMoviePlan) async throws -> GroveMovie {
        let result = AVURLAsset(url:output)
        let duration = try await result.load(.duration).seconds
        let videos = try await result.loadTracks(withMediaType:.video)
        let audios = try await result.loadTracks(withMediaType:.audio)
        guard let first = videos.first else { throw Failure.invalidMovie }
        let dimensions = try await first.load(.naturalSize)
        let videoDuration = try await first.load(.timeRange).duration.seconds
        let audioDuration = try await audios.first?.load(.timeRange).duration.seconds
        guard abs(videoDuration - duration) < 0.065,
              plan.accepts(duration:duration,size:dimensions,videoCount:videos.count,
                           audioCount:audios.count,audioDuration:audioDuration)
        else { throw Failure.invalidMovie }
        return GroveMovie(url:output,duration:duration,size:dimensions,audible:!audios.isEmpty)
    }
}
