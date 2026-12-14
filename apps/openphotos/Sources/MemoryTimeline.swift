import Foundation

/// One pass through the memory. A movie uses its edited duration, a still
/// uses the chosen photo duration. Each source and destination uses 600 Hz.
struct MemoryTimeline: Sendable {
    static let scale: Int32 = 600

    enum Problem: LocalizedError {
        case empty, duration
        var errorDescription: String? {
            switch self {
            case .empty: "Add at least one photo or video."
            case .duration: "A clip has an unavailable playback duration."
            }
        }
    }

    struct Clip: Sendable, Equatable {
        let index: Int
        let start: Int64
        let length: Int64
        let stillOffset: Int64?
        var end: Int64 { start + length }
    }

    let clips: [Clip]
    let duration: Int64
    let stillTime: Int64
    var seconds: Double { Double(duration) / Double(Self.scale) }

    init(movieLengths: [Double?], photoSeconds: Double) throws {
        guard !movieLengths.isEmpty else { throw Problem.empty }
        var pieces: [Clip] = []
        var position: Int64 = 0
        var stills: Int64 = 0
        for (index, movie) in movieLengths.enumerated() {
            let duration = try Self.ticks(movie ?? photoSeconds)
            guard duration <= Int64.max - position else { throw Problem.duration }
            pieces.append(Clip(index: index, start: position, length: duration,
                               stillOffset: movie == nil ? stills : nil))
            position += duration
            if movie == nil { stills += duration }
        }
        clips = pieces
        self.duration = position
        stillTime = stills
    }

    static func ticks(_ seconds: Double) throws -> Int64 {
        let count = (seconds * Double(scale)).rounded()
        guard count.isFinite, count > 0, count < Double(Int64.max) else { throw Problem.duration }
        return Int64(count)
    }

    /// Reuse the same framing in the player, the mix picker and the exported movie.
    static func frame(_ image: CGSize, in viewport: CGSize, closeUp: Bool, card: Bool = false) -> CGRect {
        guard image.width > 0, image.height > 0, viewport.width > 0, viewport.height > 0 else { return .zero }
        let fit = min(viewport.width / image.width, viewport.height / image.height)
        let expanded = min(fit * (card ? 1.72 : 1.36), viewport.height * (card ? 0.90 : 0.84) / image.height)
        let factor = closeUp ? max(fit, expanded) : fit
        let width = image.width * factor, height = image.height * factor
        // Keep the page dots on the soft backdrop when the close-up has
        // room. Playback, fitted photos and exported movies stay centered.
        let space = max(0, viewport.height - height)
        let footer = card && closeUp ? min(space, viewport.height * 0.10) : 0
        return CGRect(x: (viewport.width - width) / 2, y: (space - footer) / 2,
                      width: width, height: height)
    }

    /// The last repetition stops at the end of the actual film.
    func repeatLengths(_ ticks: Int64) -> AnySequence<Int64> {
        guard ticks > 0 else { return AnySequence([]) }
        return AnySequence(stride(from: Int64(0), to: duration, by: Int(ticks)).lazy.map {
            min(ticks, duration - $0)
        })
    }
}
