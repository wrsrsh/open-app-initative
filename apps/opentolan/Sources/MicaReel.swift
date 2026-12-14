import Foundation

// A paused story stays on its exact frame while a user is reading, including
// when the app is sent to the background and brought back to the foreground.
struct MicaReel {
    private var started: TimeInterval?
    private var played: TimeInterval = 0
    private(set) var paused = false
    private(set) var inactive = false
    private(set) var turns = 0.0

    func elapsed(at now: TimeInterval) -> TimeInterval {
        guard let started else { return played }
        return played + max(0, now - started)
    }

    mutating func resume(at now: TimeInterval) {
        if !paused, !inactive, started == nil { started = now }
    }

    mutating func hold(_ hold: Bool, at now: TimeInterval) {
        freeze(at: now)
        paused = hold
        resume(at: now)
    }

    mutating func setInactive(_ newState: Bool, at now: TimeInterval) {
        freeze(at: now)
        inactive = newState
        resume(at: now)
    }

    mutating func rewind(at now: TimeInterval) {
        turns = 0
        played = 0
        started = nil
        resume(at: now)
    }

    private mutating func freeze(at now: TimeInterval) {
        played = elapsed(at: now)
        started = nil
    }

    // One full-width sweep is one turn. Preserve fractional turns for the
    // next drag but leave the value bounded for long sessions.
    func angle(drag: Double = 0, width: Double = 1) -> Double {
        let progress = turns + (width > 0 && width.isFinite && drag.isFinite ? drag / width : 0)
        let value = progress.truncatingRemainder(dividingBy: 1)
        return value.isFinite ? (value < 0 ? value + 1 : value) * 360 : turns * 360
    }

    mutating func spin(drag: Double, width: Double) {
        turns = angle(drag: drag, width: width) / 360
    }

    mutating func adjust(clockwise: Bool) {
        spin(drag: clockwise ? 1 : -1, width: 8)
    }
}
