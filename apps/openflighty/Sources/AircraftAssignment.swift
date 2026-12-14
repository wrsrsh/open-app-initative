import Foundation

/// Matches prove only that the same registration occurs in another saved
/// record. They are not a provider's inbound-flight assignment.
struct AircraftAssignment {
    let current: Trip
    let matches: [Trip]

    init(trip: Trip, library: [Trip]) {
        current = trip
        let key = Self.key(trip.tail)
        guard !key.isEmpty else { matches = []; return }
        var flights = Set<String>()
        let ordered = library.sorted {
            if $0.takeoff == $1.takeoff {
                if $0.isFriend != $1.isFriend { return !$0.isFriend }
                return $0.flight < $1.flight
            }
            return $0.takeoff > $1.takeoff
        }
        matches = ordered.filter { item in
            guard item.id != trip.id, item.reportedPhase != .cancelled,
                  Self.key(item.tail) == key else { return false }
            let identity = Self.operation(item)
            return identity != Self.operation(trip) && flights.insert(identity).inserted
        }
    }

    static func key(_ value: String) -> String {
        value.uppercased().filter { !$0.isWhitespace && $0 != "-" }
    }

    static func normalize(_ value: String) -> String {
        value.uppercased().filter { !$0.isWhitespace }
    }

    static func acceptable(_ raw: String) -> Bool {
        let tail = normalize(raw)
        if tail.isEmpty { return true }
        return !key(tail).isEmpty && tail.count <= 16 &&
            tail.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
    }

    private static func operation(_ trip: Trip) -> String {
        let number = trip.flight.uppercased().filter { !$0.isWhitespace }
        return [number, trip.origin, trip.destination, trip.from.time(trip.departure, pattern: "yyyy-MM-dd")]
            .joined(separator: "|")
    }

    /// Preserve one previous registration for the review screen. A formatting
    /// correction does not count as an aircraft change.
    static func trackingChange(_ updated: Trip, from previous: Trip) -> Trip {
        var result = updated
        result.tail = normalize(updated.tail)
        result.previousTail = previous.previousTail
        if key(updated.tail) != key(previous.tail), !key(previous.tail).isEmpty {
            result.previousTail = previous.tail
        }
        if let old = result.previousTail, key(old) == key(result.tail) { result.previousTail = nil }
        return result
    }
}
