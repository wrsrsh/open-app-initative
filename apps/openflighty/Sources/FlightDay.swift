import Foundation

/// A station event uses that airport's clock. Never convert both ends of a
/// trip with the device's time zone, even when the traveler is in the air.
struct FlightDay: Sendable {
    struct Stop: Sendable {
        let airport: Airport
        let scheduled, current: Date
        let terminal, gate: String
        var change: Int { Int(current.timeIntervalSince(scheduled) / 60) }
        var changeText: String {
            if change == 0 { return "On time" }
            return duration(abs(change)) + (change > 0 ? " late" : " early")
        }
        var place: String {
            [terminal.isEmpty ? nil : "Terminal " + terminal,
             gate.isEmpty ? nil : "Gate " + gate].compactMap { $0 }.joined(separator: " · ")
        }

        func clock(hour24: Bool, original: Bool = false) -> String {
            airport.time(original ? scheduled : current, pattern: hour24 ? "HH:mm" : "h:mm a")
        }

        /// Countdown intervals use absolute instants at both stops. Avoid a
        /// zero-minute label while there are still seconds left to travel.
        func countdown(at now: Date) -> String? {
            let interval = current.timeIntervalSince(now)
            guard interval >= 0, interval < 86_400 else { return nil }
            if interval == 0 { return "Now" }
            let minutes = Int(ceil(interval / 60))
            return "in " + duration(minutes)
        }

        var dateAndZone: String { airport.time(current, pattern: "EEE d MMM · z") }
        var scheduledDateAndZone: String { airport.time(scheduled, pattern: "EEE d MMM · z") }

        /// Abbreviate the generic suffix only if the full name does not fit.
        /// Accessibility still reads the full name.
        var shortName: String {
            let name = airport.name
            for (suffix, abbreviation) in [(" International Airport", " Intl"), (" Airport", "")] {
                if name.hasSuffix(suffix) {
                    return String(name.dropLast(suffix.count)) + abbreviation
                }
            }
            return name
        }

        func originalSpoken(hour24: Bool) -> String {
            ["Original time", airport.city, airport.code, clock(hour24: hour24, original: true),
             scheduledDateAndZone].joined(separator: ", ")
        }

        func spoken(hour24: Bool) -> String {
            var words = [airport.city, airport.code]
            if !terminal.isEmpty { words.append("Terminal " + terminal) }
            if !gate.isEmpty { words.append("Gate " + gate) }
            words.append(clock(hour24: hour24))
            if change != 0 {
                words.append(changeText)
                words.append("Scheduled " + clock(hour24: hour24, original: true))
            }
            return words.joined(separator: ", ")
        }
    }

    enum Event: String, Identifiable, CaseIterable, Sendable {
        case departure = "Departure", arrival = "Arrival"
        var id: Self { self }
    }

    struct Reading: Identifiable, Equatable, Sendable {
        let id, location, clock, date, offset: String
        let dayDifference: Int
        var relativeDay: String {
            switch dayDifference {
            case 0: "Same day"
            case -1: "Previous day"
            case 1: "Next day"
            default: "\(abs(dayDifference)) days " + (dayDifference > 0 ? "later" : "earlier")
            }
        }
    }

    let departure, arrival: Stop
    let originalOnly: Bool
    func stop(for event: Event) -> Stop { event == .departure ? departure : arrival }

    /// Convert a single gate event into each local wall clock. Compare local
    /// dates, not elapsed hours. A DST transition can make a day 23 or 25 hours.
    func readings(for event: Event, hour24: Bool, original: Bool = false,
                  deviceZone: TimeZone = .current) -> [Reading] {
        let stop = stop(for: event)
        let instant = (original || originalOnly) ? stop.scheduled : stop.current
        func dayNumber(in zone: TimeZone) -> Int {
            let wallSeconds = instant.timeIntervalSince1970 + Double(zone.secondsFromGMT(for: instant))
            return Int(floor(wallSeconds / 86_400))
        }
        let dateAtGate = dayNumber(in: stop.airport.timeZone)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        func reading(_ id: String, _ location: String, _ zone: TimeZone) -> Reading {
            formatter.timeZone = zone
            formatter.dateFormat = hour24 ? "HH:mm" : "h:mm a"
            let clock = formatter.string(from: instant)
            formatter.dateFormat = "EEE, MMM d, yyyy"
            let delta = zone.secondsFromGMT(for: instant) / 60
            let sign = delta < 0 ? "−" : "+"
            let offset = delta == 0 ? "UTC" : String(format: "UTC%@%02d:%02d", sign, abs(delta) / 60, abs(delta) % 60)
            return Reading(id: id, location: location, clock: clock, date: formatter.string(from: instant),
                           offset: offset, dayDifference: dayNumber(in: zone) - dateAtGate)
        }
        let from = departure.airport, to = arrival.airport
        return [
            reading("departure", from.city + " · " + from.code, from.timeZone),
            reading("arrival", to.city + " · " + to.code, to.timeZone),
            reading("device", "Device time", deviceZone),
            reading("utc", "UTC", .gmt)
        ]
    }

    let total, elapsed, remaining: Int

    init(_ t: Trip, at date: Date) {
        originalOnly = t.reportedPhase == .cancelled || t.reportedPhase == .diverted
        departure = Stop(airport: t.from, scheduled: t.departure, current: t.takeoff,
                         terminal: t.terminal, gate: t.gate)
        arrival = Stop(airport: t.to, scheduled: t.arrival, current: t.touchdown,
                       terminal: t.arrivalTerminal, gate: t.exitGate)
        total = max(0, Int(t.touchdown.timeIntervalSince(t.takeoff) / 60))
        elapsed = t.phase(at: date) == .landed ? total : max(0, min(total, Int(date.timeIntervalSince(t.takeoff) / 60)))
        remaining = total - elapsed
    }

    /// Only count down within a day of departure. Round a partial minute up,
    /// exactly as the airport clock does in the flight detail.
    struct Countdown: Equatable, Sendable {
        let amount: String
        let caption: String
        let interval: String

        init?(until departure: Date, from now: Date) {
            let seconds = departure.timeIntervalSince(now)
            guard seconds > 0 && seconds < 86_400 else { return nil }
            let minutes = Int(ceil(seconds / 60))
            amount = minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h"
            let remainder = minutes % 60
            if minutes < 60 || remainder == 0 { caption = "TO DEPART" }
            else if remainder == 1 { caption = "1 MINUTE" }
            else { caption = "\(remainder) MINUTES" }
            interval = duration(minutes)
        }
    }

    static func boardLabel(for trip: Trip, at date: Date, hour24: Bool) -> String {
        let schedule = FlightDay(trip, at: date)
        var parts = [trip.flight, trip.route]
        if trip.source == .example { parts.append("Sample itinerary") }
        if trip.isFriend { parts.append(trip.friend) }
        switch trip.phase(at: date) {
        case .cancelled, .diverted:
            parts.append(trip.description(at: date))
            parts.append("Original schedule")
            parts.append(trip.origin + " " + schedule.departure.clock(hour24: hour24, original: true))
            parts.append(trip.destination + " " + schedule.arrival.clock(hour24: hour24, original: true))
            return parts.joined(separator: ", ")
        case .aloft:
            parts.append("In flight")
            parts.append("Estimated arrival " + (schedule.arrival.countdown(at: date) ?? schedule.arrival.dateAndZone))
        case .scheduled, .late, .boarding:
            if trip.phase(at: date) == .boarding { parts.append("Boarding") }
            if let countdown = Countdown(until: trip.takeoff, from: date) {
                parts.append("Departs in " + countdown.interval)
            } else { parts.append(schedule.departure.dateAndZone) }
            if schedule.departure.change == 0 { parts.append(schedule.departure.changeText) }
        case .landed: parts.append("Arrived " + schedule.arrival.changeText.lowercased())
        }
        parts.append("Departure, " + schedule.departure.spoken(hour24: hour24))
        parts.append("Arrival, " + schedule.arrival.spoken(hour24: hour24))
        return parts.joined(separator: ", ")
    }

    /// Present the nearest future event first and retain previous activity
    /// in reverse order. Arrivals must sort by arrival even after a delay.
    static func board(for airport: Airport, arrivals: Bool, trips: [Trip], at now: Date) -> [Trip] {
        func event(_ t: Trip) -> Date { arrivals ? t.touchdown : t.takeoff }
        return trips.filter { (arrivals ? $0.destination : $0.origin) == airport.code }.sorted { a, b in
            let x = event(a), y = event(b)
            if x == y { return a.flight < b.flight }
            if (x < now) != (y < now) { return x >= now }
            return x < now ? x > y : x < y
        }
    }
}

/// A gate editor carries only changes until Save. Unknowns are presentation
/// placeholders, never invented gate assignments or persisted dashes.
struct FlightGateDraft: Sendable {
    enum Field: String, CaseIterable, Sendable {
        case terminal, gate, arrivalTerminal, exitGate, baggage

        var title: String {
            switch self {
            case .terminal, .arrivalTerminal: "Terminal"
            case .gate, .exitGate: "Gate"
            case .baggage: "Baggage belt"
            }
        }

        fileprivate var path: WritableKeyPath<Trip, String> {
            switch self {
            case .terminal: \.terminal
            case .gate: \.gate
            case .arrivalTerminal: \.arrivalTerminal
            case .exitGate: \.exitGate
            case .baggage: \.baggage
            }
        }
    }

    enum Issue: LocalizedError {
        case unavailable, stale, readOnly, invalid
        var errorDescription: String? {
            switch self {
            case .unavailable: "Gate details are unavailable for this flight."
            case .stale: "The flight or its gate assignments changed. Reopen the details to check the latest values."
            case .readOnly: "Provider reports are read-only here."
            case .invalid: "Use one line and up to 24 characters per field."
            }
        }
    }

    private let original: Trip
    private var edits: [Field: String] = [:]

    init(_ trip: Trip) { original = trip }
    var id: UUID { original.id }
    var available: Bool { original.reportedPhase != .cancelled && original.reportedPhase != .diverted }
    var editable: Bool { available && original.source != .provider }

    static func fields(_ event: FlightDay.Event) -> [Field] {
        event == .departure ? [.terminal, .gate] : [.arrivalTerminal, .exitGate, .baggage]
    }

    private func clean(_ raw: String) -> String {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return ["-", "--", "—"].contains(value) ? "" : value
    }

    subscript(_ field: Field) -> String {
        get { edits[field] ?? clean(original[keyPath: field.path]) }
        set { edits[field] = newValue }
    }

    func value(_ field: Field) -> String {
        available ? clean(self[field]) : ""
    }

    func label(_ field: Field, spoken: Bool = false) -> String {
        let text = value(field)
        let fallback = spoken ? "not recorded" : "—"
        return field.title + " " + (text.isEmpty ? fallback : text)
    }

    func description(_ event: FlightDay.Event) -> String {
        guard available else { return "Gate details unavailable" }
        return Self.fields(event).map { label($0, spoken: true) }.joined(separator: ", ")
    }

    var changed: [Field] {
        Field.allCases.filter { clean(self[$0]) != clean(original[keyPath: $0.path]) }
    }

    var invalidField: Field? {
        changed.first { field in
            let text = clean(self[field])
            return text.count > 24 || text.rangeOfCharacter(from: .controlCharacters) != nil
        }
    }

    /// An edit to another field (for example the seat) may land while the
    /// sheet is open. Keep it, but never silently overwrite a newer gate.
    func applying(to latest: Trip) throws -> Trip {
        guard available, latest.reportedPhase != .cancelled, latest.reportedPhase != .diverted else {
            throw Issue.unavailable
        }
        guard editable && latest.source != .provider else { throw Issue.readOnly }
        guard latest.id == id, latest.source == original.source, latest.origin == original.origin,
              latest.destination == original.destination, latest.flight == original.flight,
              latest.departure == original.departure, latest.arrival == original.arrival,
              latest.friend == original.friend else { throw Issue.stale }
        guard invalidField == nil else { throw Issue.invalid }
        var result = latest
        for field in changed {
            let stored = clean(latest[keyPath: field.path])
            guard stored == clean(original[keyPath: field.path]) || stored == value(field) else { throw Issue.stale }
            result[keyPath: field.path] = value(field)
        }
        return result
    }
}

/// Five independent controls above the departure clock. Give the two menus
/// full hit targets and reserve space for the longest action before sharing
/// the rest between the shorter labels. Compact pills can fall back to icons.
struct FlightActionLayout {
    static let gap: CGFloat = 4
    static let target: CGFloat = 44
    let width, share, traveler, alternatives: CGFloat

    init(available: CGFloat) {
        let gapSpace = 4 * Self.gap
        let target = Self.target
        width = max(5 * target + gapSpace, available)
        let labels = width - 2 * target - gapSpace
        share = labels >= 222 ? min(90, floor(labels * 0.29)) : target
        let remainder = labels - share
        traveler = max(target, min(floor(remainder * 0.47), remainder - 96))
        alternatives = remainder - traveler
    }
}
