import Foundation

enum ReportIssue: LocalizedError, Equatable {
    case route, invalid, expired, offline

    var errorDescription: String? {
        switch self {
        case .route: "Another flight or route was returned. Your saved trip is unchanged."
        case .invalid: "The response was incomplete. Your saved trip is unchanged."
        case .expired: "The update was too old. Kept the last valid report."
        case .offline: "Offline. Your saved itinerary is available. Retry when connected."
        }
    }
}

extension Trip {
    // Local freshness policy for positions. A newly received schedule does
    // not make an older aircraft observation current.
    static let reportLifetime: TimeInterval = 20 * 60

    func hasPosition(at now: Date) -> Bool {
        guard let lat = latitude, let lon = longitude, let positionDate,
              (-90...90).contains(lat), (-180...180).contains(lon) else { return false }
        return (-60...Self.reportLifetime).contains(now.timeIntervalSince(positionDate))
    }

    func matchingFlight(_ candidate: Trip) -> Bool {
        origin == candidate.origin && destination == candidate.destination &&
        flight.filter { !$0.isWhitespace }.uppercased() == candidate.flight.filter { !$0.isWhitespace }.uppercased() &&
        from.calendar.isDate(departure, inSameDayAs: candidate.departure)
    }

    func refreshing(with candidate: Trip, now: Date) throws -> Trip {
        guard matchingFlight(candidate) else { throw ReportIssue.route }
        guard candidate.isValid, candidate.source == source, let received = candidate.refreshed else {
            throw ReportIssue.invalid
        }
        guard (-60...Self.reportLifetime).contains(now.timeIntervalSince(received)),
              received >= (refreshed ?? .distantPast) else { throw ReportIssue.expired }
        var result = candidate
        result.id = id
        result.friend = friend
        result.booking = booking
        result.note = note
        result.seat = seat
        result.cabin = cabin
        result.alertLevel = alertLevel
        if !result.hasPosition(at: now) {
            result.positionDate = nil
            result.latitude = nil
            result.longitude = nil
            result.altitude = nil
            result.speed = nil
        }
        return result
    }
}

enum SampleReport: String, Identifiable, CaseIterable {
    case current, wrong, missing, expired, offline, retry
    var id: String { rawValue }
    var label: String {
        switch self {
        case .current: "Current report"
        case .wrong: "Same number, another route"
        case .missing: "No position"
        case .expired: "Expired report"
        case .offline: "Connection lost"
        case .retry: "Retry with a fresh report"
        }
    }

    func apply(to trip: Trip, now: Date) throws -> Trip {
        guard trip.source == .example else { throw ReportIssue.invalid }
        if self == .offline { throw ReportIssue.offline }
        let destination = self == .wrong ? (trip.destination == "LHR" ? "JFK" : "LHR") : trip.destination
        var candidate = Trip(flight: trip.flight, airline: trip.airline, origin: trip.origin, destination: destination,
                             departure: trip.departure, arrival: trip.arrival, source: .example)
        candidate.delay = trip.delay
        candidate.arrivalDelay = trip.arrivalDelay
        candidate.terminal = trip.terminal
        candidate.arrivalTerminal = trip.arrivalTerminal
        candidate.aircraft = trip.aircraft
        candidate.tail = trip.tail
        candidate.exitGate = trip.exitGate
        candidate.baggage = trip.baggage
        candidate.gate = self == .retry ? "115" : "114"
        candidate.refreshed = self == .expired ? now.addingTimeInterval(-7200) : now
        if self != .missing {
            candidate.latitude = 47.1
            candidate.longitude = self == .retry ? 171.7 : 170.9
            candidate.positionDate = candidate.refreshed
            candidate.altitude = 10820
            candidate.speed = 889
        }
        return try trip.refreshing(with: candidate, now: now)
    }
}
