import Foundation

@main enum PassportMetricsChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1_797_159_600)
        let examples = RouteExample.samples(now)
        let history = examples.filter { $0.phase(at: now) == .landed }
        let archive = PassportArchive(history: history + examples.filter(\.isFriend))
        precondition(archive.periods == ["ALL TIME", "2026", "DEC 26", "NOV 26", "OCT 26", "SEP 26", "AUG 26", "JUL 26"])
        precondition(archive.trips(in: "DEC 26").count == 2 && archive.trips(in: "JUL 26").count == 2)
        precondition(archive.trips(in: "ALL TIME") == history && archive.trips(in: "2026") == history)
        precondition(archive.trips(in: "MAY 26").isEmpty)
        let report = PassportMetrics(trips: history)
        precondition(report.trips.count == 9 && report.international == 5)
        precondition(report.lateMinutes == 37 && report.earlyMinutes == 17)
        precondition(report.late.count == 1 && report.early.count == 1 && report.unchanged == 7)
        let whole = TripSummary(trips: history)
        precondition(whole.compactDuration == "2d 17h" && whole.minutes == 3952)
        precondition(whole.carriers == 7 && whole.airports.count == 12 && whole.countries.count == 7)
        let dec = TripSummary(trips: archive.trips(in: "DEC 26"))
        precondition(dec.compactDuration == "6h 53m" && dec.minutes == 413)
        precondition(dec.carriers == 2 && dec.airports.count == 3 && dec.countries.count == 1)
        precondition(dec.lateMinutes == 0 && whole.lateMinutes == 37)
        let decemberText = dec.passportSummary(period: "DEC 26") { "\($0) mi" }
        precondition(decemberText.contains("DEC 26") && decemberText.contains("2 flights · "))
        precondition(decemberText.contains("3 airports in 1 country or territory"))
        precondition(decemberText.contains("6h 53m") && decemberText.contains("Includes example flights."))
        precondition(!decemberText.contains("ALL TIME") && !decemberText.contains("9 flights"))
        precondition(report.arrivalLoss == ("37", "minutes lost to delays"))
        precondition(PassportMetrics(trips: dec.trips).arrivalLoss == ("0", "minutes lost to delays"))
        var flight = history[0]
        for (delay, number, words) in [(1, "1", "minute lost to delays"), (60, "1", "hour lost to delays"),
                                       (61, "1h 1m", "lost to late arrivals"), (120, "2", "hours lost to delays")] {
            flight.arrivalDelay = delay
            let item = PassportMetrics(trips: [flight])
            precondition(item.arrivalLoss == (number, words))
        }
        flight.airline = " \t\n"
        precondition(TripSummary(trips: [flight]).carriers == 0)
        flight.airline = "  " + history[0].airline
        precondition(TripSummary(trips: [flight, history[0]]).carriers == 1)
        let planes = report.ranked(.aircraft)
        precondition(planes[0].id == "Airbus A380" && planes[0].flights == 3)
        precondition(planes[1].id == "Boeing 737" && planes[1].flights == 2)
        precondition(planes.reduce(0) { $0 + $1.minutes } == 3952)
        let distance = history.reduce(0) { $0 + $1.miles }
        precondition(planes.reduce(0) { $0 + $1.miles } == distance)
        precondition(report.ranked(.registration).map(\.id) == ["EX-321", "EX-380", "EX-777"])
        for metric in PassportMetrics.Metric.allCases {
            let rows = report.ranked(.aircraft, by: metric)
            for (a,b) in zip(rows, rows.dropFirst()) {
                precondition(a.value(for: metric) >= b.value(for: metric))
            }
        }
        let jumbo = report.breakdown(.aircraft, named: "Airbus A380")!
        precondition(jumbo.flights.map(\.flight) == ["SQ 322", "QF 1", "EK 203"])
        precondition(jumbo.totals.flights == 3 && jumbo.totals.minutes == 2145)
        precondition(report.breakdown(.registration, named: "EX-380")!.flights.map(\.flight) == ["SQ 322"])
        precondition(report.breakdown(.aircraft, named: "EX-380") == nil)
        precondition(report.breakdown(.registration, named: "Airbus A380") == nil)
        precondition(PassportMetrics(trips: dec.trips).breakdown(.aircraft, named: "Airbus A380") == nil)
        let monthly = PassportMetrics(trips: dec.trips).breakdown(.aircraft, named: "Boeing 737")!
        precondition(monthly.totals.flights == 2 && monthly.totals.minutes == 413)
        for field in FlightReportStatistics.Rank.allCases {
            for period in archive.periods {
                let stats = PassportMetrics(trips: archive.trips(in: period))
                for row in stats.ranked(field) {
                    let match = stats.breakdown(field, named: row.id)!
                    precondition(match.flights.count == row.flights && match.totals.id == row.id)
                    precondition(match.flights.allSatisfy { !($0.isFriend) && field.value(for: $0) == row.id })
                    for metric in PassportMetrics.Metric.allCases {
                        precondition(match.totals.value(for: metric) == row.value(for: metric))
                    }
                }
            }
        }
        precondition(report.aircraftTimes.count == 9)
        precondition(report.aircraftTimes.first!.minutes == history.map { Int($0.touchdown.timeIntervalSince($0.takeoff) / 60) }.min())
        precondition(report.aircraftTimes.last!.minutes == history.map { Int($0.touchdown.timeIntervalSince($0.takeoff) / 60) }.max())
        precondition(report.registrations.map(\.id) == ["EX-321", "EX-380", "EX-777"])
        var latest = history[0]
        latest.airline = "Example Air"
        latest.tail = "EX-555"
        latest.seat = "12J"
        latest.booking = "DEMOABC"
        latest.note = "Sample note"
        latest.aircraft = "Airbus A320"
        latest.cabin = "Example Business"
        var privateTrip = latest
        privateTrip.source = .manual
        let privateText = TripSummary(trips: [privateTrip]).passportSummary(period: "OCT 26") { "\($0) km" }
        precondition(privateText.contains("1 flight · ") && privateText.contains(" km"))
        precondition(!privateText.contains("example flights"))
        for value in [latest.booking, latest.seat, latest.cabin, latest.note, latest.tail,
                      latest.flight, latest.airline, latest.origin, latest.destination] {
            precondition(!privateText.contains(value))
        }
        var prior = latest
        prior.id = UUID()
        prior.airline = "Example North"
        prior.aircraft = "Airbus A321"
        prior.tail = " EX-555 "
        let details = PassportMetrics(trips: [latest, prior])
        let selected = details.breakdown(.registration, named: " EX-555 ")!
        precondition(selected.totals.flights == 2)
        precondition(selected.flights.map(\.id.uuidString) == [latest, prior].map(\.id.uuidString).sorted())
        precondition(details.registrations.count == 1 && details.registrations.first?.flights == 2)
        precondition(details.registrations.first?.models == ["Airbus A320", "Airbus A321"])
        precondition(details.registrations.first?.airlines == ["Example Air", "Example North"])
        for metric in PassportMetrics.Metric.allCases {
            let publicReport = details.aircraftSummary(period: "JUL 26", by: metric) { "\($0) km" }
            precondition(publicReport.contains("JUL 26") && publicReport.contains("Airbus A320"))
            precondition(publicReport.contains("Includes example flights."))
            if metric == .distance { precondition(publicReport.contains(" km")) }
            if metric == .time { precondition(publicReport.contains(duration(details.aircraftTimes[0].minutes))) }
            for value in [latest.booking, latest.seat, latest.cabin, latest.note, latest.tail, latest.flight, latest.airline] {
                precondition(!publicReport.contains(value))
            }
        }
        var empty = history[0]
        empty.aircraft = "  "
        empty.seat = ""
        empty.cabin = "\n"
        empty.tail = ""
        let sparse = PassportMetrics(trips: [empty])
        precondition(sparse.aircraftTimes.isEmpty && sparse.registrations.isEmpty)
        for field in [FlightReportStatistics.Rank.seat, .cabin, .aircraft, .registration] {
            precondition(sparse.ranked(field).isEmpty)
            precondition(sparse.breakdown(field, named: "") == nil)
            precondition(sparse.breakdown(field, named: " \n") == nil)
        }
        let bar = Date(timeIntervalSince1970: 1_798_747_200) // in 2026 UTC, 2027 in Tokyo
        var tokyo = examples[0]
        tokyo.departure = bar
        tokyo.arrival = bar + 33000
        let newYear = PassportArchive(history: [tokyo])
        precondition(newYear.trips(in: "JAN 27").count == 1 && newYear.trips(in: "2026").isEmpty)
        tokyo.reportedPhase = .cancelled
        precondition(PassportArchive(history: [tokyo]).periods == ["ALL TIME"])
        precondition(PassportArchive(history: []).trips(in: "ALL TIME").isEmpty)
        print("Passport periods, cross-year local dates, flight totals, delayed and early arrivals, and three rank metrics passed.")
    }
}
