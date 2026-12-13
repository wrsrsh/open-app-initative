import Foundation

/// Pure clock arithmetic. No sample identifiers, times or source devices leave this calculation.
enum SleepWindow {
    /// Return a local clock suggestion for review. Treat each noon-to-noon period as one night.
    /// Combine overlapping sources, tolerate brief interruptions, and ignore short naps.
    static func reminderMinute(_ intervals: [DateInterval], calendar: Calendar = .current) -> Int? {
        var episodes: [(begin: Date, end: Date, asleep: TimeInterval)] = []
        for interval in intervals.sorted(by: { $0.start < $1.start }) where interval.duration > 0 {
            if var previous = episodes.last, interval.start.timeIntervalSince(previous.end) <= 45 * 60 {
                previous.asleep += max(0, interval.end.timeIntervalSince(max(previous.end, interval.start)))
                previous.end = max(previous.end, interval.end)
                episodes[episodes.count - 1] = previous
            } else {
                episodes.append((interval.start, interval.end, interval.duration))
            }
        }
        var nights: [Date: (date: Date, duration: TimeInterval)] = [:]
        for episode in episodes where episode.asleep >= 90 * 60 {
            let day = calendar.startOfDay(for: episode.begin)
            let beforeNoon = calendar.component(.hour, from: episode.begin) < 12
            let key = beforeNoon ? calendar.date(byAdding: .day, value: -1, to: day) ?? day : day
            if episode.asleep > (nights[key]?.duration ?? 0) {
                nights[key] = (episode.begin, episode.asleep)
            }
        }
        let starts = nights.values.map { entry in
            let hour = calendar.component(.hour, from: entry.date)
            let minute = calendar.component(.minute, from: entry.date)
            return (hour < 12 ? hour + 24 : hour) * 60 + minute
        }.sorted()
        guard !starts.isEmpty else { return nil }
        let median = (starts[(starts.count - 1) / 2] + starts[starts.count / 2]) / 2
        return ((median - 30 + 2) / 5 * 5) % 1440
    }
}
