import Foundation

struct GateTimeInput {
    let trip: Trip
    var departure: String
    var arrival: String

    init(_ trip: Trip) {
        self.trip = trip
        departure = trip.from.time(trip.departure, pattern: "yyyy-MM-dd HH:mm")
        arrival = trip.to.time(trip.arrival, pattern: "yyyy-MM-dd HH:mm")
    }

    /// A short clock time keeps the day on the matching ticket line. Reject
    /// nonexistent local times at a daylight-saving transition.
    static func read(_ input: String, at airport: Airport, on original: Date) -> Date? {
        var stamp = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if stamp.count == 5 {
            stamp = airport.time(original, pattern: "yyyy-MM-dd") + " " + stamp
        }
        guard stamp.count == 16 else { return nil }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = airport.calendar
        format.timeZone = airport.timeZone
        format.dateFormat = "yyyy-MM-dd HH:mm"
        format.isLenient = false
        guard let date = format.date(from: stamp), format.string(from: date) == stamp else { return nil }
        // Prefer the original instant for an unchanged repeated fall-back hour.
        if format.string(from: original) == stamp { return original }
        return date
    }

    var assessment: Result<Trip, Issue> {
        guard let start = Self.read(departure, at: trip.from, on: trip.departure) else {
            return .failure(.departure(trip.origin))
        }
        guard let end = Self.read(arrival, at: trip.to, on: trip.arrival) else {
            return .failure(.arrival(trip.destination))
        }
        var edited = trip
        edited.departure = start
        edited.arrival = end
        if let issue = Self.issue(edited) { return .failure(issue) }
        return .success(edited)
    }

    static func issue(_ trip: Trip) -> Issue? {
        guard !trip.isValid else { return nil }
        guard Airport.byCode[trip.origin] != nil && Airport.byCode[trip.destination] != nil else {
            return .unknownAirport
        }
        if trip.origin == trip.destination { return .sameAirport }
        if trip.arrival <= trip.departure { return .reversed }
        if trip.arrival.timeIntervalSince(trip.departure) > 36 * 3600 { return .tooLong }
        return .estimates
    }

    enum Issue: Error, Equatable {
        case unknownAirport, sameAirport, departure(String), arrival(String), reversed, tooLong, estimates
        var message: String {
            switch self {
            case .unknownAirport: "Choose both airports from the airport list."
            case .sameAirport: "Departure and arrival must be different airports."
            case .departure(let airport): "Enter a valid local departure date and time for " + airport + "."
            case .arrival(let airport): "Enter a valid local arrival date and time for " + airport + "."
            case .reversed: "Arrival must follow departure. Check the local dates for overnight flights."
            case .tooLong: "The flight must take 36 hours or less."
            case .estimates: "The updated arrival must follow the updated departure. Check both delays."
            }
        }
    }
}
