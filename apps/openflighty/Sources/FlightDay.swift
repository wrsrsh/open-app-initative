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

    let departure, arrival: Stop
    let total, elapsed, remaining: Int

    init(_ t: Trip, at date: Date) {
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
            parts.append(schedule.departure.changeText)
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
