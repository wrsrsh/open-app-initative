import Foundation

/// Aggregates shared by the passport image, text export and report cards.
struct TripSummary: Sendable {
    let trips: [Trip]
    var miles: Int { trips.reduce(0) { $0 + $1.miles } }
    var minutes: Int { FlightReportStatistics(trips: trips).totalMinutes }
    var airports: [Airport] {
        Set(trips.flatMap { [$0.from, $0.to] }).sorted { $0.code < $1.code }
    }
    var countries: [Airport] {
        var seen = Set<String>()
        return airports.filter { seen.insert($0.country).inserted }
    }
    var carriers: Int {
        let names = trips.map(FlightReportStatistics.Rank.airline.value(for:))
        return Set(names.filter { !$0.isEmpty }).count
    }
    var lateMinutes: Int { FlightReportStatistics(trips: trips).late }
    var compactDuration: String {
        minutes < 1440 ? duration(minutes) : "\(minutes / 1440)d \((minutes % 1440) / 60)h"
    }
    /// The cover and the reports toolbar export the same period. The
    /// overview contains aggregate figures only, even in a one-flight month.
    func passportSummary(period: String, distance: (Int) -> String) -> String {
        let count = trips.count
        let places = airports.count
        let regions = countries.count
        let flights = count == 1 ? "1 flight" : "\(count) flights"
        let stations = places == 1 ? "1 airport" : "\(places) airports"
        let nations = regions == 1 ? "1 country or territory" : "\(regions) countries and territories"
        var lines = [
            "My Flighty Passport · " + period,
            flights + " · " + distance(miles) + " · " + duration(minutes),
            stations + " in " + nations
        ]
        if trips.contains(where: { $0.source == .example }) { lines.append("Includes example flights.") }
        return lines.joined(separator: "\n")
    }

    func ranked(by key: (Trip) -> String) -> [(String, Int)] {
        Dictionary(grouping: trips, by: key)
            .compactMap { $0.key.isEmpty ? nil : ($0.key, $0.value.count) }
            .sorted { a, b in a.1 == b.1 ? a.0 < b.0 : a.1 > b.1 }
    }
}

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

    /// Preserve minute precision even for a total that crosses an hour.
    var arrivalLoss: (amount: String, description: String) {
        let minutes = lateMinutes
        if minutes < 60 {
            return (String(minutes), minutes == 1 ? "minute lost to delays" : "minutes lost to delays")
        }
        if minutes.isMultiple(of: 60) {
            let hours = minutes / 60
            return (String(hours), hours == 1 ? "hour lost to delays" : "hours lost to delays")
        }
        return (duration(minutes), "lost to late arrivals")
    }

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

extension PassportMetrics {
    struct Breakdown: Identifiable, Sendable {
        let field: FlightReportStatistics.Rank
        let totals: Totals
        let flights: [Trip]
        var id: String { field.rawValue + "|" + totals.id }
    }

    /// Use exactly the same key and period as the visible rank. A matching
    /// registration in another month or in a friend's library must not be
    /// pulled in by looking at the unfiltered archive again.
    func breakdown(_ field: FlightReportStatistics.Rank, named name: String) -> Breakdown? {
        let key = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return nil }
        let entries = trips.filter { field.value(for: $0) == key }.sorted {
            if $0.departure != $1.departure { return $0.departure > $1.departure }
            if $0.flight != $1.flight { return $0.flight < $1.flight }
            return $0.id.uuidString < $1.id.uuidString
        }
        guard !entries.isEmpty else { return nil }
        var total = Totals(id: key)
        for flight in entries { total.add(flight) }
        return Breakdown(field: field, totals: total, flights: entries)
    }

    struct AircraftTime: Equatable, Sendable {
        let model: String
        let minutes: Int
    }

    /// These durations describe the traveler's flights. No aircraft
    /// manufacture dates or ages are inferred from the registration.
    var aircraftTimes: [AircraftTime] {
        trips.compactMap { trip -> AircraftTime? in
            let model = FlightReportStatistics.Rank.aircraft.value(for: trip)
            let minutes = Int(trip.touchdown.timeIntervalSince(trip.takeoff) / 60)
            guard !model.isEmpty, minutes > 0 else { return nil }
            return AircraftTime(model: model, minutes: minutes)
        }
        .sorted { lhs, rhs in
            lhs.minutes == rhs.minutes ? lhs.model < rhs.model : lhs.minutes < rhs.minutes
        }
    }

    struct Registration: Identifiable, Equatable, Sendable {
        let id: String
        let flights: Int
        let models: [String]
        let airlines: [String]

        var caption: String { (airlines + models).joined(separator: " · ") }
    }

    var registrations: [Registration] {
        let grouped = Dictionary(grouping: trips) { FlightReportStatistics.Rank.registration.value(for: $0) }
        return grouped.compactMap { number, flights -> Registration? in
            guard !number.isEmpty else { return nil }
            func labels(_ rank: FlightReportStatistics.Rank) -> [String] {
                Set(flights.map { rank.value(for: $0) }.filter { !$0.isEmpty }).sorted()
            }
            return Registration(id: number, flights: flights.count, models: labels(.aircraft), airlines: labels(.airline))
        }
        .sorted { lhs, rhs in
            lhs.flights == rhs.flights ? lhs.id < rhs.id : lhs.flights > rhs.flights
        }
    }

    /// Keep the public report limited to the selected aggregate ranking.
    /// Registration, seat, itinerary and booking data stay in the local view.
    func aircraftSummary(period: String, by metric: Metric, distance: (Int) -> String) -> String {
        let rows = ranked(.aircraft, by: metric)
        let flights = rows.reduce(0) { $0 + $1.flights }
        var lines = ["Aircraft Stats · " + period,
                     "\(rows.count) aircraft types on \(flights) of \(trips.count) flights"]
        for row in rows {
            let value = switch metric {
            case .flights: row.flights == 1 ? "1 flight" : "\(row.flights) flights"
            case .distance: distance(row.miles)
            case .time: duration(row.minutes)
            }
            lines.append(row.id + " · " + value)
        }
        if trips.contains(where: { $0.source == .example }) { lines.append("Includes example flights.") }
        return lines.joined(separator: "\n")
    }
}
