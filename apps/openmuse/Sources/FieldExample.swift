import Foundation

/// A sound-design example for a field notebook. The three calls are synthesized
/// here so previewing, annotating and saving a memo require no microphone input.
enum FieldExample {
    static let title = "Dawn calls"
    static let annotation = "Three calls, with a pause between them."
    private static let rate = 16_000
    private static let duration = 6
    private static let noteLength = 0.28

    static func wave() -> Data {
        let samples = rate * duration
        var result = Data(capacity: 44 + samples * 2)
        func put16(_ value: Int) {
            result.append(UInt8(truncatingIfNeeded: value))
            result.append(UInt8(truncatingIfNeeded: value >> 8))
        }
        func put32(_ value: Int) {
            put16(value)
            put16(value >> 16)
        }
        result.append(contentsOf: "RIFF".utf8)
        put32(36 + samples * 2)
        result.append(contentsOf: "WAVEfmt ".utf8)
        put32(16)
        put16(1) // PCM
        put16(1) // mono
        put32(rate)
        put32(rate * 2)
        put16(2)
        put16(16)
        result.append(contentsOf: "data".utf8)
        put32(samples * 2)

        let pitch = [1_180.0, 1_560.0, 1_360.0]
        let transposition = [1.0, 1.13, 0.91]
        for index in 0..<samples {
            let phrase = index / (rate * 2)
            let time = Double(index % (rate * 2)) / Double(rate) - 0.28
            let note = Int(floor(time / 0.37))
            let t = time - 0.37 * Double(note)
            guard pitch.indices.contains(note), t < noteLength else {
                put16(0)
                continue
            }
            // Each phrase has its own pitch, a rising chirp and a quiet
            // overtone. Taper both ends of each note to avoid clicks.
            let u = t / noteLength
            let start = pitch[note] * transposition[phrase]
            let cycles = start * t * (1 + 0.12 * u)
            let phase = 2 * Double.pi * cycles + 0.8 * sin(47 * t)
            let envelope = sin(Double.pi * u) * sin(Double.pi * u)
            let voice = sin(phase) + 0.18 * sin(2 * phase)
            put16(Int((10_000 * voice * envelope).rounded()))
        }
        return result
    }
}
