import Foundation

/// Use the day printed on the departure board, even when the traveler is
/// viewing a report in a different time zone or the arrival is a day earlier.
struct PassportArchive: Sendable {
    let periods: [String]
    private let flights: [String: [Trip]]
    static let all = "ALL TIME"
    private static let months = ["JAN","FEB","MAR","APR","MAY","JUN","JUL","AUG","SEP","OCT","NOV","DEC"]

    init(history: [Trip]) {
        var entries: [String: [Trip]] = [:]
        var years = Set<Int>()
        var months: [Int:String] = [:]
        for t in history where !t.isFriend && t.reportedPhase != .cancelled && t.reportedPhase != .diverted {
            let parts = t.from.calendar.dateComponents([.year, .month], from: t.departure)
            guard let year = parts.year, let month = parts.month, (1...12).contains(month) else { continue }
            let label = Self.months[month - 1] + String(format: " %02d", year % 100)
            years.insert(year)
            months[year * 12 + month] = label
            for key in [Self.all, String(year), label] { entries[key, default: []].append(t) }
        }
        periods = [Self.all] + years.sorted(by: >).map(String.init) + months.keys.sorted(by: >).compactMap { months[$0] }
        flights = entries
    }

    func trips(in period: String) -> [Trip] { flights[period] ?? [] }
}

struct PassportMetrics: Sendable {
    enum Metric: String, CaseIterable, Identifiable, Sendable {
        case flights = "Flights", time = "Time", distance = "Distance"
        var id: Self { self }
    }

    struct Totals: Identifiable, Sendable {
        let id: String
        var flights = 0
        var minutes = 0
        var miles = 0

        mutating func add(_ trip: Trip) {
            flights += 1
            minutes += max(0, Int(trip.touchdown.timeIntervalSince(trip.takeoff) / 60))
            miles += trip.miles
        }

        func value(for metric: Metric) -> Int {
            switch metric {
            case .flights: flights
            case .time: minutes
            case .distance: miles
            }
        }
    }

    let trips: [Trip]
    let late, early: [Trip]
    var lateMinutes: Int { late.reduce(0) { $0 + $1.arrivalDelay } }
    var earlyMinutes: Int { early.reduce(0) { $0 - $1.arrivalDelay } }
    var unchanged: Int { trips.count - late.count - early.count }
    var international: Int { trips.filter { $0.from.country != $0.to.country }.count }

    init(trips: [Trip]) {
        self.trips = trips
        late = trips.filter { $0.arrivalDelay > 0 }.sorted { $0.arrivalDelay > $1.arrivalDelay }
        early = trips.filter { $0.arrivalDelay < 0 }.sorted { $0.arrivalDelay < $1.arrivalDelay }
    }

    /// Missing aircraft, seat or registration data never becomes a fabricated
    /// rank. Report the denominator separately so coverage stays visible.
    func ranked(_ field: FlightReportStatistics.Rank, by metric: Metric = .flights) -> [Totals] {
        var table = [String: Totals]()
        for trip in trips {
            let label = field.value(for: trip)
            guard !label.isEmpty else { continue }
            table[label, default: Totals(id: label)].add(trip)
        }
        return table.values.sorted { a, b in
            let x = a.value(for: metric), y = b.value(for: metric)
            return x == y ? a.id < b.id : x > y
        }
    }
}
