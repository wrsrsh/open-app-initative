import Foundation

@main enum GateTimeChecks {
    static func main() throws {
        let seed = RouteExample.samples(Date(timeIntervalSince1970: 1_797_159_600))
        var flight = seed[1]
        flight.destination = "LAX"
        var typed = GateTimeInput(flight)
        typed.departure = "2026-12-13 12:00"
        func issue(_ entry: GateTimeInput) -> GateTimeInput.Issue? {
            if case .failure(let problem) = entry.assessment { return problem }
            return nil
        }
        typed.arrival = "2026-12-13 11:59"
        precondition(issue(typed) == .reversed)
        typed.arrival = "2026-12-15 00:01"
        precondition(issue(typed) == .tooLong)
        typed.arrival = "2026-12-15 00:00"
        let limit = try typed.assessment.get()
        precondition(limit.scheduledMinutes == 36 * 60)
        typed.arrival = "2026-12-13 13:30"
        let saved = try typed.assessment.get()
        precondition(saved.scheduledMinutes == 90)
        var edited = GateTimeInput(saved)
        edited.arrival = "14:10"
        let longer = try edited.assessment.get()
        precondition(longer.scheduledMinutes == 130)
        edited.arrival = "2026-03-08 02:30"
        precondition(issue(edited) == .arrival("LAX"))
        edited.arrival = "2026-02-29 11:25"
        precondition(issue(edited) == .arrival("LAX"))
        var same = saved
        same.destination = same.origin
        precondition(GateTimeInput.issue(same) == .sameAirport)
        same.destination = "XXXX"
        precondition(GateTimeInput.issue(same) == .unknownAirport)
        var changed = saved
        changed.delay = 105
        precondition(GateTimeInput.issue(changed) == .estimates)
        let pacific = try GateTimeInput(seed[0]).assessment.get()
        precondition(pacific == seed[0])
        var overnight = GateTimeInput(seed[0])
        overnight.departure = "2026-12-14 00:20"
        overnight.arrival = "2026-12-13 17:00"
        let west = try overnight.assessment.get()
        precondition(west.scheduledMinutes == 580)
        print("Gate times, local dates, DST gap, duration limits and route validation passed")
    }
}
