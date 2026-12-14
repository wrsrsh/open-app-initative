import Foundation

@main enum FlightHistoryChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1797159600)
        let examples = RouteExample.samples(now)
        let personal = examples.filter { !$0.isFriend && $0.phase(at: now) == .landed }
        let report = FlightReportStatistics(trips: personal)
        precondition(report.trips.count == 9 && report.totalMinutes == 3952)
        precondition(Set(personal.flatMap { [$0.origin,$0.destination] }).count == 12)
        precondition(report.ranked(.airline).count == 7)
        precondition(report.buckets(.month).map(\.1) == [2,1,1,1,2,2])
        precondition(report.buckets(.weekday).map(\.1) == [1,1,0,1,0,1,5])
        precondition(report.ranked(.aircraft).first?.0 == "Airbus A380")
        precondition(report.ranked(.aircraft).first?.1 == 3)
        precondition(report.ranked(.aircraft)[1].0 == "Boeing 737" && report.ranked(.aircraft)[1].1 == 2)
        for group in FlightReportStatistics.Group.allCases {
            let indexed = report.buckets(group)
            let flattened = indexed.flatMap { key, count in
                let rows = report.members(group, named: key)
                precondition(rows.count == count)
                return rows
            }
            precondition(indexed.reduce(0) { $0 + $1.1 } == 9)
            precondition(Set(flattened.map(\.id)) == Set(personal.map(\.id)))
        }
        precondition(report.members(.month, named: "2026-07").count == 2)
        precondition(report.members(.weekday, named: "Sun").count == 5)
        precondition(report.members(.weekday, named: "Wed").isEmpty)
        precondition(report.members(.year, named: "2026").count == 9)
        let summary = report.trendSummary(.weekday, selected: "Sun")
        precondition(summary.contains("5 flights") && summary.contains("Sun · 5"))
        precondition(!summary.contains("Mon") && !summary.contains("12A") && !summary.contains("EX-777"))
        precondition(report.trendSummary(.weekday).contains("Wed · 0"))
        let jl = examples[0]
        var ua = examples[1]
        precondition(FlightStop.interval(jl, ua) == 135 * 60)
        func offset(_ hours: Double) -> Trip {
            var copy = ua
            copy.departure = jl.arrival.addingTimeInterval(hours * 3600)
            copy.arrival = copy.departure.addingTimeInterval(7200)
            return copy
        }
        precondition(FlightStop.kind(jl, offset(7.99)) == .connection)
        precondition(FlightStop.kind(jl, offset(8)) == .layover)
        precondition(FlightStop.kind(jl, offset(24)) == .layover)
        precondition(FlightStop.kind(jl, offset(24.01)) == nil && FlightStop.kind(jl, offset(-1)) == nil)
        precondition(FlightDensity([jl,ua]).visits["SFO"] == 1)
        precondition(FlightDensity([jl,offset(8)]).visits["SFO"] == 2)
        var back = offset(1)
        back.destination = jl.origin
        precondition(FlightStop.kind(jl, back) == .roundTrip)
        let returns = FlightDensity([jl,back])
        precondition(returns.visits["SFO"] == 2 && returns.routes.count == 1)
        var third = offset(5)
        third.id = UUID()
        third.origin = ua.destination
        third.destination = jl.origin
        let via = FlightDensity([jl, offset(1), third])
        precondition(via.visits["SFO"] == 2 && via.visits["JFK"] == 2)
        ua.friend = "Maya"
        precondition(FlightStop.kind(jl, ua) == nil)
        ua.friend = ""
        ua.reportedPhase = .cancelled
        precondition(FlightStop.kind(jl, ua) == nil)
        ua.reportedPhase = nil
        ua.origin = "LAX"
        precondition(FlightStop.kind(jl, ua) == nil)
        var early = jl
        early.arrivalDelay = -25
        early.aircraft = ""
        var late = ua
        late.arrivalDelay = 21
        let times = FlightReportStatistics(trips: [early,late])
        precondition(times.early == 25 && times.late == 21 && times.ranked(.aircraft).count == 1)
        for count in [1,2,9,10] {
            let history = FlightDensity(Array(repeating: jl, count: count))
            precondition(history.visits["SFO"] == count && history.frequencies["HND-SFO"] == count)
            precondition(FlightDensity.Weight(count).rawValue == (count == 9 ? 2 : count))
        }
        let limited = FlightDensity(personal, routeLimit: 2)
        precondition(limited.routes.count == 2 && limited.omitted == limited.frequencies.count - 2)
        precondition(limited.visits == FlightDensity(personal).visits)
        print("History, interval and report checks passed")
    }
}
