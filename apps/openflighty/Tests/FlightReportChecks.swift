import Foundation

@main enum FlightReportChecks {
    static func main() throws {
        let now = Date(timeIntervalSince1970: 1797159600)
        var trip = RouteExample.samples(now)[0]
        trip.booking = "EXAMPLE"
        trip.note = "Private note"
        trip.friend = "Maya"
        trip.alertLevel = "Off"
        let first = try SampleReport.current.apply(to: trip, now: now)
        precondition(first.id == trip.id && first.hasPosition(at: now))
        precondition(!first.hasPosition(at: now.addingTimeInterval(1201)))
        precondition(first.booking == trip.booking && first.seat == trip.seat && first.cabin == trip.cabin)
        precondition(first.note == trip.note && first.friend == trip.friend && first.alertLevel == "Off")
        var other = first
        other.flight = "XX 93"
        precondition(!first.matchingFlight(other))
        other.flight = "jl2"
        precondition(first.matchingFlight(other))
        other.departure += 86400
        precondition(!first.matchingFlight(other))
        for (sample, expected) in [(SampleReport.wrong, ReportIssue.route), (.expired, .expired), (.offline, .offline)] {
            do { _ = try sample.apply(to: first, now: now); preconditionFailure() }
            catch let error as ReportIssue { precondition(error == expected) }
        }
        let missing = try SampleReport.missing.apply(to: first, now: now)
        precondition(missing.latitude == nil && missing.speed == nil && missing.altitude == nil)
        var stale = first
        stale.positionDate = now.addingTimeInterval(-2400)
        let schedule = try first.refreshing(with: stale, now: now)
        precondition(!schedule.hasPosition(at: now) && schedule.positionDate == nil)
        let saved = try JSONEncoder().encode(missing)
        let reopened = try JSONDecoder().decode(Trip.self, from: saved)
        precondition(reopened == missing)
        let recovered = try SampleReport.retry.apply(to: reopened, now: now)
        precondition(recovered.gate == "115" && recovered.hasPosition(at: now))
        print("Flight status checks passed")
    }
}
