import Foundation

/// A filter is optional. A traveler named “All” still has a separate identity.
struct FlightRoster {
    let own: [Trip]
    let history: [Trip]
    let upcoming: [Trip]
    let friends: [Trip]
    let names: [String]

    init(ordered: [Trip], now: Date) {
        let personal = ordered.filter { !$0.isFriend }
        own = personal
        history = personal.filter { $0.phase(at: now) == .landed }.reversed()
        upcoming = personal.filter {
            $0.phase(at: now) != .landed && $0.touchdown > now.addingTimeInterval(-3600)
        }
        friends = ordered.filter { $0.isFriend && $0.phase(at: now) != .landed }
        var seen = Set<String>()
        names = friends.compactMap { trip in
            let name = Self.canonical(trip.friend)
            return seen.insert(name.lowercased()).inserted ? name : nil
        }.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    func active(_ filter: String?) -> [Trip] {
        guard let filter, names.contains(where: { Self.same($0, filter) }) else { return friends }
        return friends.filter { Self.same($0.friend, filter) }
    }

    func selected(_ filter: String?) -> String? {
        guard let filter else { return nil }
        return names.first { Self.same($0, filter) }
    }

    static func canonical(_ name: String) -> String {
        name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func same(_ first: String, _ second: String) -> Bool {
        canonical(first).caseInsensitiveCompare(canonical(second)) == .orderedSame
    }
}

extension Trip {
    var travelerLabel: String { isFriend ? friend : "My Flights" }

    func reassigned(to person: String, defaultReminders: String) -> Trip {
        var result = self
        result.friend = FlightRoster.canonical(person)
        if isFriend != result.isFriend {
            result.alertLevel = result.isFriend ? defaultReminders : "Basics"
        }
        return result
    }
}
