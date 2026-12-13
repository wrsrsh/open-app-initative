import Foundation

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

    enum Boundary: String, Identifiable {
        case start = "Start"
        case end = "End"
        var id: String { rawValue }
    }

    /// Accept seconds, m:ss and h:mm:ss. Invalid input must leave the old range intact.
    func time(_ text: String, for boundary: Boundary) -> Double? {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        let fields = value.split(separator: ":", omittingEmptySubsequences: false)
        guard (1...3).contains(fields.count), value.utf8.count <= 24 else { return nil }
        var seconds = 0.0
        for (index, field) in fields.enumerated() {
            let last = index == fields.count - 1
            guard field.utf8.allSatisfy({ (48...57).contains($0) || (last && $0 == 46) }),
                  let n = Double(field), n.isFinite, n >= 0, index == 0 || n < 60 else { return nil }
            seconds = seconds * 60 + n
        }
        guard seconds <= duration, duration > 0 else { return nil }
        switch boundary {
        case .start: return end - seconds >= minimum - 0.000001 ? seconds : nil
        case .end: return seconds - start >= minimum - 0.000001 ? seconds : nil
        }
    }

    func acceptsExport(duration actual: Double, frameDuration: Double?) -> Bool {
        guard actual.isFinite, actual > 0, length > 0 else { return false }
        // Account for a frame at each edge and one AAC packet at low sample rates.
        let frame = frameDuration.flatMap { $0.isFinite && $0 > 0 ? min(0.5, $0) : nil } ?? 1.0 / 24
        return abs(length - actual) <= 2 * frame + 0.065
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
