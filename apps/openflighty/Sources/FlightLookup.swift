import Foundation

/// A flight date represents a printed calendar day. Keep it unchanged when the
/// traveler, the departure airport and the phone are in different time zones.
enum FlightLookup {
    static func dayOfFlight(_ date: Date, at airport: Airport, on device: Calendar = .current) -> Date {
        var parts = airport.calendar.dateComponents([.year, .month, .day], from: date)
        parts.hour = 12
        return device.date(from: parts) ?? date
    }

    static func typedDate(_ input: String, from reference: Date, calendar: Calendar = .current) -> Date? {
        let term = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !term.isEmpty else { return nil }
        let start = calendar.startOfDay(for: reference)
        if term == "today" { return start }
        if term == "tomorrow" || term == "yesterday" {
            return calendar.date(byAdding: .day, value: term == "tomorrow" ? 1 : -1, to: start)
        }
        var english = Calendar(identifier: .gregorian)
        english.locale = Locale(identifier: "en_US_POSIX")
        let names = [english.weekdaySymbols, english.shortWeekdaySymbols,
                     calendar.weekdaySymbols, calendar.shortWeekdaySymbols]
        for list in names {
            if let index = list.firstIndex(where: { $0.lowercased() == term }) {
                let difference = (index + 1 - calendar.component(.weekday, from: start) + 7) % 7
                return calendar.date(byAdding: .day, value: difference == 0 ? 7 : difference, to: start)
            }
        }
        let numeric = term.split(separator: "/", omittingEmptySubsequences: false)
        if numeric.count == 3, let month = Int(numeric[0]), let day = Int(numeric[1]),
           let year = Int(numeric[2]), [2, 4].contains(numeric[2].count) {
            let full = numeric[2].count == 2 ? (year < 60 ? 2000 : 1900) + year : year
            return date(year: full, month: month, day: day, calendar: calendar)
        }
        let iso = term.split(separator: "-", omittingEmptySubsequences: false)
        if iso.count == 3, iso[0].count == 4, let year = Int(iso[0]),
           let month = Int(iso[1]), let day = Int(iso[2]) {
            return date(year: year, month: month, day: day, calendar: calendar)
        }
        let words = term.replacingOccurrences(of: ",", with: " ").split(whereSeparator: \.isWhitespace)
        guard words.count == 2 || words.count == 3, let day = Int(words[1]) else { return nil }
        let months = [english.monthSymbols, english.shortMonthSymbols,
                      calendar.monthSymbols, calendar.shortMonthSymbols]
        for list in months {
            guard let index = list.firstIndex(where: { $0.lowercased() == words[0] }) else { continue }
            if words.count == 3 {
                guard words[2].count == 4, let year = Int(words[2]) else { return nil }
                return date(year: year, month: index + 1, day: day, calendar: calendar)
            }
            let year = calendar.component(.year, from: start)
            for candidate in year...(year + 8) {
                if let next = date(year: candidate, month: index + 1, day: day, calendar: calendar), next >= start {
                    return next
                }
            }
        }
        return nil
    }

    private static func date(year: Int, month: Int, day: Int, calendar: Calendar) -> Date? {
        guard (1900...2200).contains(year), (1...12).contains(month), (1...31).contains(day) else { return nil }
        let expected = DateComponents(year: year, month: month, day: day)
        guard let date = calendar.date(from: expected),
              calendar.dateComponents([.year, .month, .day], from: date) == expected else { return nil }
        return date
    }

    static func daysToGo(_ trip: Trip, now: Date) -> Int {
        let calendar = trip.from.calendar
        let today = calendar.startOfDay(for: now)
        let departure = calendar.startOfDay(for: trip.departure)
        return calendar.dateComponents([.day], from: today, to: departure).day ?? 0
    }

    static func results(_ supplied: [Trip], route: Bool, from: Airport?, to: Airport?,
                        alternativeTo original: Trip?, airline: String = "") -> [Trip] {
        var seen = Set<String>()
        return supplied.filter { trip in
            if let original, original.flight.filter({ !$0.isWhitespace }).uppercased() == trip.flight.filter({ !$0.isWhitespace }).uppercased(),
               original.origin == trip.origin && original.destination == trip.destination &&
               original.from.calendar.isDate(original.departure, inSameDayAs: trip.departure) {
                return false
            }
            if route && ((from != nil && from?.code != trip.origin) || (to != nil && to?.code != trip.destination)) {
                return false
            }
            guard airline.isEmpty || airline == trip.airline else { return false }
            return seen.insert(trip.flightKey).inserted
        }
    }

    static func recent(_ term: String, after previous: [String]) -> [String] {
        let entered = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !entered.isEmpty else { return previous }
        func key(_ value: String) -> String { value.uppercased().filter { !$0.isWhitespace } }
        return Array(([entered] + previous.filter { key($0) != key(entered) }).prefix(8))
    }
}
