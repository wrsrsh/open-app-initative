import Foundation

@main enum ArrivalHistoryChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1_797_159_600)
        let sample = RouteExample.samples(now)
        var focus = sample[0]
        func report(_ saved: [Trip], _ scope: ArrivalHistory.Scope = .flight) -> ArrivalHistory {
            ArrivalHistory(trip: focus, saved: saved, now: now, scope: scope)
        }

        let flight = report(sample)
        precondition(flight.count == 0 && flight.percent(0) == "—")
        precondition(flight.averageLateMinutes == nil && flight.fraction(.early) == 0)
        let sfo = report(sample, .destination)
        precondition(sfo.records(in: .within14).map(\.flight) == ["AS 331", "UA 209"])
        precondition(sfo.count == 2 && sfo.omitted == 0 && sfo.percent(2) == "100%")
        let all = report(sample, .all)
        precondition(all.count == 4 && all.omitted == 0 && all.lateCount == 1)
        precondition(all.percent(all.lateCount) == "25%" && all.averageLateMinutes == 37)
        precondition(all.fraction(.within14) == 0.5 && all.fraction(.delay30) == 0.25)
        precondition(all.records(in: .delay30).first?.flight == "EK 568")
        precondition(all.records(in: .early).first?.arrivalDelay == -17)
        precondition(focus.to.time(all.start, pattern: "yyyy-MM-dd HH:mm") == "2026-10-14 03:00")
        precondition(all.end.timeIntervalSince(all.start) == 60 * 86400 + 3600)

        focus.source = .manual
        func saved(_ minutes: Int, _ status: FlightPhase? = .landed, at date: Date? = nil) -> Trip {
            var item = focus
            item.id = UUID()
            item.flight = "jl2"
            item.arrival = date ?? now.addingTimeInterval(-4 * 86400)
            item.departure = item.arrival.addingTimeInterval(-550 * 60)
            item.arrivalDelay = minutes
            item.reportedPhase = status
            return item
        }

        let bands = [-1, 0, 14, 15, 29, 30, 44, 45, 76].map { saved($0) }
            + [saved(1440, .cancelled), saved(90, .diverted)]
        let split = report(bands)
        precondition(split.count == 11 && split.omitted == 0)
        precondition(split.lateCount == 6 && split.averageLateMinutes == 40)
        precondition(ArrivalHistory.Band.allCases.map { split.records(in: $0).count } == [1, 2, 2, 2, 2, 1, 1])
        precondition(split.percent(split.lateCount) == "55%")
        precondition(split.records(in: .cancelled).first?.reportedPhase == .cancelled)
        precondition(split.records(in: .diverted).first?.reportedPhase == .diverted)

        var other = saved(17)
        other.origin = "SEA"
        var wrongDestination = saved(19)
        wrongDestination.destination = "JFK"
        var friend = saved(45)
        friend.friend = "Sam"
        var different = saved(44)
        different.flight = "JL 23"
        var sameID = saved(45)
        sameID.id = focus.id
        let scoped = [saved(16), other, wrongDestination, friend, different, sameID] + sample
        precondition(report(scoped).count == 1 && report(scoped).averageLateMinutes == 16)
        precondition(report(scoped, .destination).count == 3 && report(scoped, .all).count == 4)
        precondition(report([saved(0, at: all.start.addingTimeInterval(-1)), saved(0, at: all.start),
                             saved(0, at: now), saved(-45, at: now.addingTimeInterval(1))]).count == 2)
        let fresh = report([saved(0, at: all.start), saved(0, at: now)])
        precondition(fresh.records(in: .within14).map(\.arrival) == [now, all.start])

        var calendar = saved(0, nil)
        calendar.source = .calendar
        var provider = saved(0)
        provider.source = .provider
        let skipped = report([calendar, provider, saved(0, nil), saved(21, .aloft),
                              saved(120, at: now.addingTimeInterval(-60)), saved(0, .scheduled)])
        precondition(skipped.count == 0 && skipped.omitted == 6)
        provider.arrivalDelay = -4
        precondition(report([provider]).records(in: .early) == [provider])
        let rare = report((0..<200).map { saved($0 == 0 ? -20 : 10) })
        precondition(rare.percent(1) == "<1%" && rare.percent(199) == ">99%")
        let spring = ArrivalHistory(trip: focus, saved: [], now: Date(timeIntervalSince1970: 1_775_217_600), scope: .all)
        precondition(spring.end.timeIntervalSince(spring.start) == 60 * 86400 - 3600)
        print("Arrival history passed · sample results, bands, scope, provenance, terminal states and DST")
    }
}
