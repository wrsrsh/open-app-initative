import Foundation

/// All grouping keys come from the departure airport's wall calendar.
struct FlightReportStatistics: Sendable {
    let trips: [Trip]
    enum Group: String, CaseIterable, Identifiable {
        case month = "Month", weekday = "Weekday", year = "Year"
        var id: String { rawValue }
    }
    enum Rank: String, CaseIterable, Identifiable {
        case airline = "Airline", route = "Route", aircraft = "Aircraft"
        case cabin = "Cabin", seat = "Seat", registration = "Registration"
        var id: String { rawValue }
        func value(for item: Trip) -> String {
            let value = switch self {
            case .airline: item.airline
            case .route: item.compact
            case .aircraft: item.aircraft
            case .cabin: item.cabin
            case .seat: item.seat
            case .registration: item.tail
            }
            return value.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
    var totalMinutes: Int {
        trips.reduce(0) { $0 + Int($1.touchdown.timeIntervalSince($1.takeoff) / 60) }
    }
    var early: Int { trips.reduce(0) { $0 + max(0, -$1.arrivalDelay) } }
    var late: Int { trips.reduce(0) { $0 + max(0, $1.arrivalDelay) } }

    func ranked(_ field: Rank) -> [(String, Int)] {
        let keys = trips.map(field.value(for:)).filter { !$0.isEmpty }
        return Dictionary(grouping: keys, by: { $0 }).map { ($0.key, $0.value.count) }
            .sorted { a, b in a.1 == b.1 ? a.0 < b.0 : a.1 > b.1 }
    }

    private func key(_ item: Trip, in group: Group) -> String {
        let components = item.from.calendar.dateComponents([.year, .month, .weekday], from: item.departure)
        switch group {
        case .month: return String(format: "%04d-%02d", components.year ?? 0, components.month ?? 0)
        case .year: return String(components.year ?? 0)
        case .weekday: return Self.weekdays[((components.weekday ?? 1) + 5) % 7]
        }
    }

    func buckets(_ group: Group) -> [(String, Int)] {
        var counts = [String: Int]()
        for item in trips { counts[key(item, in: group), default: 0] += 1 }
        let keys = group == .weekday ? Self.weekdays : counts.keys.sorted()
        return keys.map { ($0, counts[$0] ?? 0) }
    }

    func members(_ group: Group, named label: String) -> [Trip] {
        trips.filter { key($0, in: group) == label }.sorted {
            $0.departure == $1.departure ? $0.flight < $1.flight : $0.departure > $1.departure
        }
    }

    /// Public trend summaries expose aggregate counts only.
    func trendSummary(_ group: Group, selected: String? = nil) -> String {
        let rows = buckets(group).filter { selected == nil || $0.0 == selected }
        let count = rows.reduce(0) { $0 + $1.1 }
        var lines = ["Flights by " + group.rawValue.lowercased(),
                     String(count) + (count == 1 ? " flight" : " flights")]
        lines += rows.map { $0.0 + " · " + String($0.1) }
        if trips.contains(where: { $0.source == .example }) { lines.append("Includes example flights.") }
        return lines.joined(separator: "\n")
    }

    private static let weekdays = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
}

enum FlightStop: String, Sendable {
    case connection = "Connection"
    case layover = "Layover"
    case roundTrip = "Roundtrip"

    static func interval(_ first: Trip, _ second: Trip) -> TimeInterval? {
        guard first.id != second.id, first.friend == second.friend, first.destination == second.origin,
              first.reportedPhase != .cancelled && first.reportedPhase != .diverted,
              second.reportedPhase != .cancelled && second.reportedPhase != .diverted else { return nil }
        let seconds = second.departure.timeIntervalSince(first.arrival)
        guard (0...86400).contains(seconds) else { return nil }
        return seconds
    }

    static func kind(_ first: Trip, _ second: Trip) -> Self? {
        guard let time = interval(first, second) else { return nil }
        if first.origin == second.destination && second.arrival.timeIntervalSince(first.departure) <= 86400 {
            return .roundTrip
        }
        return time < 28800 ? .connection : .layover
    }
}

struct FlightDensity: Sendable {
    enum Weight: Int, CaseIterable, Sendable {
        case once = 1, repeated = 2, frequent = 10
        init(_ count: Int) { self = count >= 10 ? .frequent : count >= 2 ? .repeated : .once }
        var dot: Double { self == .once ? 7 : self == .repeated ? 10 : 13 }
        var line: Double { self == .once ? 1.5 : self == .repeated ? 2.8 : 4.3 }
        var label: String { self == .once ? "1" : self == .repeated ? "2–9" : "10+" }
    }

    private(set) var visits = [String:Int]()
    private(set) var frequencies = [String:Int]()
    let routes: [Trip]
    var omitted: Int { max(0, frequencies.count - routes.count) }

    static func key(_ item: Trip) -> String {
        min(item.origin, item.destination) + "-" + max(item.origin, item.destination)
    }

    /// Count an airport once for a short connection, twice for a layover
    /// or a roundtrip. A return can span several back-to-back legs.
    init(_ history: [Trip], routeLimit: Int = 250) {
        let sequence = history.filter { !$0.isFriend && $0.reportedPhase != .cancelled && $0.reportedPhase != .diverted }
            .sorted { $0.departure < $1.departure }
        var recent = [String:Trip]()
        var starts = [String:Int]()
        var roundtrips = Array(repeating: 0, count: sequence.count)
        for (index, item) in sequence.enumerated() {
            let key = Self.key(item)
            frequencies[key, default: 0] += 1
            recent[key] = item
            visits[item.origin, default: 0] += 1
            visits[item.destination, default: 0] += 1
            if index > 0 && FlightStop.interval(sequence[index - 1], item) == nil { starts.removeAll() }
            starts[item.origin] = index
            if let outbound = starts[item.destination],
               item.arrival.timeIntervalSince(sequence[outbound].departure) <= 86400 {
                roundtrips[outbound] += 1
                roundtrips[index] -= 1
            }
        }
        var returning = 0
        for i in sequence.indices.dropLast() {
            returning += roundtrips[i]
            if returning == 0 && FlightStop.kind(sequence[i], sequence[i + 1]) == .connection {
                visits[sequence[i].destination, default: 0] -= 1
            }
        }
        let counts = frequencies
        let sorted = recent.values.sorted {
            let a = counts[Self.key($0), default: 0], b = counts[Self.key($1), default: 0]
            if a == b && $0.departure == $1.departure { return Self.key($0) < Self.key($1) }
            return a == b ? $0.departure > $1.departure : a > b
        }
        routes = Array(sorted.prefix(max(0, routeLimit)))
    }
}
