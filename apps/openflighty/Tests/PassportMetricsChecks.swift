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
        var empty = history[0]
        empty.aircraft = "  "
        empty.seat = ""
        empty.cabin = "\n"
        empty.tail = ""
        let sparse = PassportMetrics(trips: [empty])
        for field in [FlightReportStatistics.Rank.seat, .cabin, .aircraft, .registration] {
            precondition(sparse.ranked(field).isEmpty)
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
