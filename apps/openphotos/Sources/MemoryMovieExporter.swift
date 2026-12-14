import AVFoundation
import CoreGraphics

struct MemoryFilm: Sendable {
    let url: URL
    let duration: Double
    let hasAudio: Bool
    let dimensions: CGSize

    func cleanUp() { try? FileManager.default.removeItem(at: url) }
}

/// A job owns its composition and all of its source assets until export
/// finishes. The app never has to decode a movie into individual stills.
actor MemoryMovieExporter {
    typealias Status = @MainActor @Sendable (_ title: String, _ fraction: Double?) -> Void

    private struct Source {
        let video: AVAssetTrack
        let audio: AVAssetTrack?
        let range: CMTimeRange
        let transform: CGAffineTransform
    }

    private let composition = AVMutableComposition()
    private var assets: [AVURLAsset] = []
    private var layers: [AVVideoCompositionInstruction] = []
    private var volume: [AVAudioMixInputParameters] = []

    func export(_ media: [MemoryFilmItem], settings: MemorySettings, song: URL?,
                status: @escaping Status) async throws -> MemoryFilm {
        let id = UUID().uuidString
        let temporary = URL.temporaryDirectory.appendingPathComponent("OpenPhotos-Stills-\(id).mov")
        let file = URL.temporaryDirectory.appendingPathComponent("OpenPhotos-Memory-\(id).mp4")
        var complete = false
        defer {
            try? FileManager.default.removeItem(at: temporary)
            if !complete { try? FileManager.default.removeItem(at: file) }
        }

        await status("Reading Clips", nil)
        var films: [Int: Source] = [:]
        var lengths = [Double?](repeating: nil, count: media.count)
        for (index, input) in media.enumerated() where input.item.isVideo {
            try Task.checkCancellation()
            let footage = try await inspect(input.file, sound: !settings.muted)
            let scale = Double(MemoryTimeline.scale)
            // Do not round the source end upwards past the final sample.
            let actual = (footage.range.duration.seconds * scale).rounded(.down) / scale
            lengths[index] = min(input.item.displayDuration, actual)
            films[index] = footage
        }

        let timeline = try MemoryTimeline(movieLengths: lengths, photoSeconds: settings.duration)
        var stills: Source?
        if timeline.stillTime > 0 {
            try await MemoryStills.write(media, timeline: timeline, closeUp: settings.closeUp, at: temporary) {
                index, total in status("Preparing Photo \(index) of \(total)", nil)
            }
            stills = try await inspect(temporary, sound: false)
        }
        await status("Arranging Slides", nil)
        for clip in timeline.clips {
            try Task.checkCancellation()
            guard let source = clip.stillOffset == nil ? films[clip.index] : stills else {
                throw MediaError.unreadable
            }
            try await add(clip, using: source)
        }
        if !settings.muted, let song { try await addMusic(song, to: timeline) }
        try Task.checkCancellation()
        try await write(file, status: status)
        try Task.checkCancellation()

        // Validate the finished file, rather than inferring success from the
        // export session. An invalid movie is never offered for sharing.
        let result = AVURLAsset(url: file)
        let duration = try await result.load(.duration).seconds
        guard duration.isFinite, abs(duration - timeline.seconds) < 0.25,
              let video = try await result.loadTracks(withMediaType: .video).first else {
            throw MediaError.failedToExport
        }
        let dimensions = try await video.load(.naturalSize)
        let hasAudio = !(try await result.loadTracks(withMediaType: .audio)).isEmpty
        guard dimensions == MemoryStills.canvas, hasAudio == !volume.isEmpty else {
            throw MediaError.failedToExport
        }
        try Task.checkCancellation()
        complete = true
        return MemoryFilm(url: file, duration: duration, hasAudio: hasAudio, dimensions: dimensions)
    }

    private func time(_ ticks: Int64) -> CMTime {
        CMTime(value: ticks, timescale: MemoryTimeline.scale)
    }

    private func inspect(_ url: URL, sound: Bool) async throws -> Source {
        let asset = AVURLAsset(url: url)
        assets.append(asset)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw MediaError.unreadable
        }
        let size = try await track.load(.naturalSize)
        let original = try await track.load(.preferredTransform)
        let oriented = CGRect(origin: .zero, size: size).applying(original).standardized
        guard oriented.width > 0 && oriented.height > 0 else { throw MediaError.unreadable }
        let rect = MemoryTimeline.frame(oriented.size, in: MemoryStills.canvas, closeUp: false)
        let scale = rect.width / oriented.width
        // Flatten the track's rotation and translation, including portrait
        // recordings whose encoded bitmap has a landscape orientation.
        let transform = CGAffineTransform(
            a: original.a * scale, b: original.b * scale,
            c: original.c * scale, d: original.d * scale,
            tx: (original.tx - oriented.minX) * scale + rect.minX,
            ty: (original.ty - oriented.minY) * scale + rect.minY
        )
        let range = try await track.load(.timeRange)
        var audio: AVAssetTrack?
        if sound { audio = try await asset.loadTracks(withMediaType: .audio).first }
        return Source(video: track, audio: audio, range: range, transform: transform)
    }

    private func newTrack(_ type: AVMediaType) throws -> AVMutableCompositionTrack {
        guard let track = composition.addMutableTrack(withMediaType: type,
                                                      preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw MediaError.failedToExport
        }
        return track
    }

    private func add(_ clip: MemoryTimeline.Clip, using source: Source) async throws {
        let start = time(clip.start)
        let input = CMTimeRange(start: source.range.start + time(clip.stillOffset ?? 0), duration: time(clip.length))
        let output = CMTimeRange(start: start, duration: input.duration)
        let video = try composition.mutableTrack(compatibleWith: source.video) ?? newTrack(.video)
        try video.insertTimeRange(input, of: source.video, at: start)
        var configuration = AVVideoCompositionLayerInstruction.Configuration(assetTrack: video)
        configuration.setTransform(source.transform, at: start)
        let layer = AVVideoCompositionLayerInstruction(configuration: configuration)
        let instruction = AVVideoCompositionInstruction.Configuration(
            backgroundColor: CGColor(gray: 0, alpha: 1), layerInstructions: [layer], timeRange: output
        )
        layers.append(AVVideoCompositionInstruction(configuration: instruction))

        if let voice = source.audio {
            let available = try await voice.load(.timeRange)
            let range = CMTimeRangeGetIntersection(input, otherRange: available)
            guard range.duration.isNumeric, range.duration > .zero else { return }
            let channel = try newTrack(.audio)
            try channel.insertTimeRange(range, of: voice, at: start + (range.start - input.start))
            let levels = AVMutableAudioMixInputParameters(track: channel)
            levels.setVolume(1, at: .zero)
            volume.append(levels)
        }
    }

    private func addMusic(_ url: URL, to timeline: MemoryTimeline) async throws {
        let asset = AVURLAsset(url: url)
        assets.append(asset)
        guard let source = try await asset.loadTracks(withMediaType: .audio).first else {
            throw MemoryTrack.Invalid.format
        }
        let range = try await source.load(.timeRange)
        let seconds = range.duration.seconds
        let scale = Double(MemoryTimeline.scale)
        let ticks = try MemoryTimeline.ticks((seconds * scale).rounded(.down) / scale)
        let music = try newTrack(.audio)
        var offset: Int64 = 0
        for length in timeline.repeatLengths(ticks) {
            try Task.checkCancellation()
            let part = CMTimeRange(start: range.start, duration: time(length))
            try music.insertTimeRange(part, of: source, at: time(offset))
            offset += length
        }
        let levels = AVMutableAudioMixInputParameters(track: music)
        levels.setVolume(0.5, at: .zero)
        volume.append(levels)
    }

    private func write(_ file: URL, status: @escaping Status) async throws {
        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality)
        else { throw MediaError.failedToExport }
        var configuration = try await AVVideoComposition.Configuration(for: composition)
        configuration.renderSize = MemoryStills.canvas
        configuration.frameDuration = CMTime(value: 1, timescale: 30)
        configuration.sourceTrackIDForFrameTiming = kCMPersistentTrackID_Invalid
        configuration.instructions = layers
        session.videoComposition = AVVideoComposition(configuration: configuration)
        if !volume.isEmpty {
            let mix = AVMutableAudioMix()
            mix.inputParameters = volume
            session.audioMix = mix
        }
        await status("Creating Video", 0)
        let states = session.states(updateInterval: 0.2)
        let observer = Task {
            for await state in states {
                if Task.isCancelled { return }
                if case .exporting(let progress) = state {
                    await status("Creating Video", progress.fractionCompleted)
                }
            }
        }
        defer { observer.cancel() }
        try await session.export(to: file, as: .mp4)
    }
}
