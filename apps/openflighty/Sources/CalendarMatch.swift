import Foundation

/// A candidate is made from a title and two dates. Descriptions, locations,
/// invitees and event identifiers are never copied into the archive.
struct FlightEvent: Codable, Equatable, Sendable {
    let title: String
    let start: Date
    let end: Date
    let allDay: Bool

    init(_ title: String, start: Date, end: Date, allDay: Bool = false) {
        self.title = title
        self.start = start
        self.end = end
        self.allDay = allDay
    }

    init(_ trip: Trip) {
        self.init(trip.flight + " " + trip.compact, start: trip.departure, end: trip.arrival)
    }

    static func examples(at now: Date) -> [Self] {
        let start = now.addingTimeInterval(9900)
        let end = start.addingTimeInterval(7 * 3600)
        return [
            Self("BA178 JFK → LHR", start: start, end: end),
            Self("Flight BA 178 JFK-LHR", start: start, end: end),
            Self("DL450 LAX → JFK", start: start, end: end, allDay: true),
            Self("Call about JFK and LHR next week", start: start, end: end)
        ]
    }

    func candidate(sample: Bool) -> Trip? {
        guard !allDay, end > start else { return nil }
        let value = title.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let pattern = #"^(?:FLIGHT\s+)?([A-Z0-9]{2})\s?([0-9]{1,4}[A-Z]?)\s+([A-Z]{3})(?:\s*(?:→|->|[-–—])\s*|\s+(?:TO\s+)?)([A-Z]{3})$"#
        guard let expression = try? NSRegularExpression(pattern: pattern),
              let match = expression.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)) else { return nil }
        let groups = (1...4).compactMap { match.range(at: $0) }.compactMap { Range($0, in: value) }.map { String(value[$0]) }
        guard groups.count == 4, groups[0].contains(where: \.isLetter) else { return nil }
        let trip = Trip(flight: groups[0] + " " + groups[1], airline: "Calendar", origin: groups[2],
                        destination: groups[3], departure: start, arrival: end, source: sample ? .example : .calendar)
        return trip.isValid ? trip : nil
    }
}

struct CalendarMatch: Sendable {
    let events: Int
    private(set) var allDay = 0
    private(set) var ambiguous = 0
    private(set) var duplicate = 0
    private(set) var saved = 0
    private(set) var proposals: [Trip] = []

    init(_ records: [FlightEvent], library: [Trip], sample: Bool) {
        events = records.count
        let known = Set(library.map(\.flightKey))
        var seen = Set<String>()
        for record in records {
            if record.allDay { allDay += 1; continue }
            guard let item = record.candidate(sample: sample) else { ambiguous += 1; continue }
            guard seen.insert(item.flightKey).inserted else { duplicate += 1; continue }
            guard !known.contains(item.flightKey) else { saved += 1; continue }
            proposals.append(item)
        }
        proposals.sort { $0.departure < $1.departure }
    }

    var summary: String {
        "\(events) events · \(proposals.count) new · \(saved) already saved\n\(allDay) all-day · \(ambiguous) unrecognized · \(duplicate) duplicate"
    }
}
