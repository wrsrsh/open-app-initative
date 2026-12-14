import Foundation

/// Resolve one update against both the end of a session and the chosen
/// sleep timer. A delayed audio callback can arrive after both boundaries.
struct PracticeStep: Equatable {
    let position: Double
    let elapsed: Double
    let timer: Double?
    let pause: Bool

    init(from start: Double, to target: Double, duration: Double, remaining: Double?) {
        let limit = max(0, duration)
        let previous = min(limit, max(0, start))
        let next = target.isFinite ? min(limit, max(previous, target)) : previous
        let available = remaining.map { max(0, $0) }
        position = available.map { min(next, previous + $0) } ?? next
        elapsed = position - previous
        if let available, previous + available <= next {
            timer = nil
            pause = position < limit
        } else {
            if let available { timer = max(0, available - elapsed) }
            else { timer = nil }
            pause = false
        }
    }
}

/// Drive the breathing flower and its spoken count from the same phase.
/// The last exhale belongs to the last breath. Count it until it ends.
struct BreathingCue: Equatable {
    let inhaling: Bool
    let remaining: Int
    let phase: Double

    init(position: Double, duration: Double, fiveBreaths: Bool, reduceMotion: Bool) {
        let duration = duration.isFinite ? min(Double(Int.max), max(0, duration)) : 0
        let now = position.isFinite ? min(duration, max(0, position)) : 0
        // End on a full breath, including the one and three minute options.
        let count = fiveBreaths ? 5.0 : max(1, (duration / 8).rounded())
        let cycles = duration > 0 ? now / duration * count : count
        let progress = cycles.truncatingRemainder(dividingBy: 1)
        inhaling = progress < 0.5 && now < duration
        remaining = now < duration ? max(1, Int(count - floor(cycles))) : 0
        phase = reduceMotion ? 0 : -cos(progress * .pi * 2)
    }

    var label: String {
        if remaining == 1 { return "Last breath" }
        if remaining == 0 { return "Complete" }
        return "\(remaining) breaths left"
    }
}
