/// All edit boundaries are seconds on the unmodified source timeline.
/// The exported duration may differ slightly because of frame quantization.
struct MovieSelection: Equatable, Sendable {
    let duration: Double
    private(set) var start: Double
    private(set) var end: Double
    var length: Double { end - start }
    var minimum: Double { min(0.1, duration / 5) }
    var isOriginal: Bool { start == 0 && end == duration }

    init(duration: Double, start: Double? = nil, end: Double? = nil) {
        self.duration = duration.isFinite ? max(0, duration) : 0
        self.start = 0
        self.end = self.duration
        guard let start, let end, start.isFinite, end.isFinite,
              start >= 0, end <= self.duration, end - start >= minimum - 0.000001,
              end > start else { return }
        self.start = start
        self.end = end
    }

    mutating func moveStart(to seconds: Double) {
        guard seconds.isFinite else { return }
        start = min(max(0, seconds), max(0, end - minimum))
    }

    mutating func moveEnd(to seconds: Double) {
        guard seconds.isFinite else { return }
        end = max(min(duration, start + minimum), min(duration, seconds))
    }

    func constrain(_ seconds: Double) -> Double {
        seconds.isFinite ? min(end, max(start, seconds)) : start
    }

    func sourcePosition(fraction: Double) -> Double {
        constrain(start + length * fraction)
    }

    func playPosition(from position: Double) -> Double {
        let clamped = constrain(position)
        return end - clamped <= min(length / 2, 0.045) ? start : clamped
    }
}
