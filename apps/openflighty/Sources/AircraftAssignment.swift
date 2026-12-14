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

/// Choose an illustrated silhouette from the recorded model name. This is
/// artwork, not an equipment lookup. Never infer a model from a registration.
enum AirframeProfile: String, CaseIterable, Sendable {
    case a220 = "A220", a320 = "A320", a321 = "A321", a350 = "A350", a380 = "A380"
    case b737 = "737", b747 = "747", b757 = "757", b767 = "767", b777 = "777", b787 = "787"

    init?(model: String) {
        var name = model.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        for prefix in ["AIRBUS ", "BOEING "] where name.hasPrefix(prefix) {
            name = String(name.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
            break
        }
        if name.hasPrefix("B7") { name.removeFirst() }
        let token = String(name.prefix { !$0.isWhitespace && $0 != "-" })
        if token == "A320NEO" || token == "A321NEO" {
            self.init(rawValue: String(token.prefix(4)))
        } else {
            self.init(rawValue: token)
        }
    }

    enum Deck: Sendable { case single, upperNose, double }
    var deck: Deck {
        switch self {
        case .a380: .double
        case .b747: .upperNose
        default: .single
        }
    }

    /// Proportions are artboard units for a 350 × 92 pt side view. These
    /// values are not physical dimensions and are never displayed as specs.
    var crown: CGFloat {
        switch self {
        case .a380: 24
        case .b747: 34
        case .a350, .b777: 33
        case .b767, .b787: 34
        case .a220, .a320, .b737: 36
        case .a321, .b757: 39
        }
    }
    var engineRadius: CGFloat {
        switch self {
        case .a380, .b747: 9.5
        case .a350, .b777, .b787: 12.5
        case .b767, .b757: 10
        case .a321, .a320, .a220, .b737: 9
        }
    }
    var sweptWing: Bool { self == .b787 || self == .a350 || self == .b777 }
}
