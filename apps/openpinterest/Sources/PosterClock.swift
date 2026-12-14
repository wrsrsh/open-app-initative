import Foundation

/// One poster loop is eight measures of four beats at 120 BPM. All animation
/// and progress controls use the same clock, including a seek while paused.
struct PosterClock: Equatable, Sendable {
    static let length: TimeInterval = 16
    private var start: TimeInterval
    private var held: Double?
    var paused: Bool { held != nil }

    init(now: Date = .now) {
        start = now.timeIntervalSinceReferenceDate
    }

    func progress(at date: Date) -> Double {
        if let held { return held }
        let elapsed = date.timeIntervalSinceReferenceDate - start
        guard elapsed.isFinite else { return 0 }
        let seconds = elapsed.truncatingRemainder(dividingBy: Self.length)
        return (seconds < 0 ? seconds + Self.length : seconds) / Self.length
    }

    mutating func toggle(at date: Date = .now) {
        if let held {
            start = date.timeIntervalSinceReferenceDate - held * Self.length
            self.held = nil
        } else { held = progress(at: date) }
    }

    mutating func seek(_ value: Double, at date: Date = .now) {
        guard value.isFinite else { return }
        let fraction = min(1, max(0, value))
        if paused { held = fraction }
        else { start = date.timeIntervalSinceReferenceDate - fraction * Self.length }
    }

    /// Rhythmic accent for a lane on the twelve-column meter. The beat,
    /// offbeats and slower pulse all repeat exactly at the end of the loop.
    static func level(_ lane: Int, phase: Double) -> Double {
        let beats = phase * 32
        let x = Double(lane)
        let hit = 0.5 + 0.5 * cos(2 * Double.pi * (beats + x / 12))
        let accent = 0.5 + 0.5 * sin(2 * Double.pi * (beats / 4 - x / 7))
        return 0.13 + 0.48 * hit * hit + 0.39 * accent
    }
}
