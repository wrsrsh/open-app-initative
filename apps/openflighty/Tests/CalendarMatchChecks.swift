import Foundation

@main enum CalendarMatchChecks {
    static func main() throws {
        let now = Date(timeIntervalSince1970: 1797159600)
        let records = FlightEvent.examples(at: now)
        let scan = CalendarMatch(records, library: [], sample: true)
        precondition(scan.events == 4 && scan.allDay == 1 && scan.ambiguous == 1 && scan.duplicate == 1)
        precondition(scan.proposals.count == 1 && scan.saved == 0)
        let first = scan.proposals[0]
        precondition(first.flight == "BA 178" && first.origin == "JFK" && first.destination == "LHR" && first.source == .example)
        let alternate = FlightEvent("6E515 DEL to BLR", start: now, end: now.addingTimeInterval(9900))
        precondition(alternate.candidate(sample: false)?.flight == "6E 515")
        precondition(alternate.candidate(sample: false)?.source == .calendar)
        for title in ["1234 JFK LHR", "Meet JFK LHR", "BA 1 JFK SFO LHR", "BA 1 JFK JFK", "BA 1 XXX JFK", "Call BA 123 JFK LHR"] {
            let event = FlightEvent(title, start: now, end: now.addingTimeInterval(9900))
            precondition(event.candidate(sample: false) == nil)
        }
        var second = RouteExample.samples(now)[1]
        second.seat = "99B"
        second.booking = "SECRET"
        second.note = "Private"
        let export = FlightEvent(second)
        precondition(export.title == "UA 215 SFO → JFK" && export.start == second.departure)
        let bytes = try JSONEncoder().encode(export)
        let decoded = try JSONDecoder().decode(FlightEvent.self, from: bytes)
        precondition(decoded == export)
        let after = CalendarMatch(records + [decoded], library: [first, second], sample: true)
        precondition(after.proposals.isEmpty && after.saved == 2 && after.events == 5)
        let changed = FlightEvent("BA178 JFK LHR", start: first.departure + 60, end: first.arrival + 60)
        precondition(CalendarMatch([changed], library: [first], sample: false).saved == 1)
        print("Calendar fixture checks passed")
    }
}
