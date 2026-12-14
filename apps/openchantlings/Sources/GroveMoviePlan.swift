import Foundation

/// Drive both media tracks from the accepted note events. At 24 fps every
/// picture starts exactly on a 48 kHz PCM sample. The last picture may be
/// shorter than a frame so an export never extends the recorded release.
struct GroveMoviePlan: Sendable {
    static let rate = 48_000
    static let framesPerSecond = 24
    static let samplesPerFrame = rate / framesPerSecond
    static let size = CGSize(width:720,height:1280)

    let take: Performance
    let reduced: Bool
    let closeUp: Bool
    let withSound: Bool
    let sampleCount: Int
    let frameCount: Int

    init?(_ take: Performance, reduced: Bool, closeUp: Bool, withSound: Bool) {
        guard take.valid else { return nil }
        self.take = take
        self.reduced = reduced
        self.closeUp = closeUp
        self.withSound = withSound
        let count = Int((take.duration * Double(Self.rate)).rounded())
        guard count > 0 else { return nil }
        sampleCount = count
        frameCount = (count + Self.samplesPerFrame - 1) / Self.samplesPerFrame
    }

    func sample(at frame: Int) -> Int {
        guard frame < frameCount else { return sampleCount }
        return max(0, frame) * Self.samplesPerFrame
    }

    func pose(at frame: Int) -> GrovePose {
        let time = Double(sample(at:frame)) / Double(Self.rate)
        let notes = take.frame(at:time)
        return GrovePose(energy:notes.gain, pitch:notes.pitch, vowel:notes.vowel,
                         beat:take.pulse(at:time), reduced:reduced, clock:time)
    }

    func accepts(duration: Double, size: CGSize, videoCount: Int, audioCount: Int,
                 audioDuration: Double?) -> Bool {
        let tolerance = 1.5 / Double(Self.framesPerSecond)
        guard duration.isFinite, duration > 0, abs(duration - take.duration) <= tolerance,
              size == Self.size, videoCount == 1, audioCount == (withSound ? 1 : 0) else { return false }
        if !withSound { return audioDuration == nil }
        guard let audioDuration, audioDuration.isFinite, audioDuration > 0 else { return false }
        return abs(audioDuration - take.duration) <= tolerance
    }
}
