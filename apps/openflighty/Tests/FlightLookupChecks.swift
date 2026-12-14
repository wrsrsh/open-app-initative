import Foundation

@main struct FlightLookupChecks {
    static func main() {
        let jfk = Airport.byCode["JFK"]!
        let lhr = Airport.byCode["LHR"]!
        precondition(Airport.matches("SEA").first?.code == "SEA")
        precondition(Airport.matches(" sea ").first?.code == "SEA")
        precondition(Airport.matches("Seattle").contains { $0.code == "SEA" })
        let instant = Date(timeIntervalSince1970: 1_797_159_600)
        let shown = FlightLookup.dayOfFlight(instant, at: jfk)
        let compact = RouteExample.search("BA178", day: shown)
        precondition(compact.count == 1)
        var outbound = compact[0]
        let key = outbound.flightKey
        precondition(outbound.from.time(outbound.departure, pattern: "yyyy-MM-dd HH:mm") == "2026-12-13 08:05")
        precondition(outbound.to.time(outbound.arrival, pattern: "yyyy-MM-dd HH:mm") == "2026-12-13 20:05")
        precondition(outbound.scheduledMinutes == 420)
        precondition(RouteExample.search("ba 178", day: shown).map(\.flightKey) == [key])
        precondition(RouteExample.search("British Airways", day: shown).count == 3)
        precondition(RouteExample.search("xy00000", day: shown).isEmpty)
        let all = RouteExample.search("", day: shown) + compact
        let filtered = FlightLookup.results(all, route: true, from: jfk, to: lhr, alternativeTo: nil)
        precondition(filtered.map(\.flightKey) == [key])
        let swapped = FlightLookup.results(all, route: true, from: lhr, to: jfk, alternativeTo: nil)
        precondition(swapped.count == 1 && swapped[0].flight == "BA 117")
        precondition(FlightLookup.results(all, route: false, from: jfk, to: nil, alternativeTo: nil, airline: "British Airways").count == 3)
        outbound.flight = " ba178 "
        precondition(outbound.flightKey == key)
        outbound.friend = "Maya"
        precondition(outbound.flightKey != key)
        precondition(FlightLookup.results(all, route: true, from: jfk, to: lhr, alternativeTo: outbound).isEmpty)
        precondition(FlightLookup.recent(" BA 178 ", after: ["BA178", "BA 117", "ba 178"]) == ["BA 178", "BA 117"])
        let next = FlightLookup.typedDate("Tomorrow", from: shown)!
        let other = RouteExample.search("BA178", day: next)[0]
        precondition(other.flightKey != key)
        precondition(FlightLookup.daysToGo(other, now: instant) == 1)
        precondition(FlightLookup.daysToGo(compact[0], now: instant) == 0)
        for zone in ["America/New_York", "Pacific/Kiritimati", "Asia/Kolkata", "Pacific/Pago_Pago"] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: zone)!
            let day = FlightLookup.dayOfFlight(instant, at: jfk, on: calendar)
            func date(_ input: String) -> String? {
                guard let date = FlightLookup.typedDate(input, from: day, calendar: calendar) else { return nil }
                let start = jfk.instant(day: date, hour: 8, minute: 5, userCalendar: calendar)
                return jfk.time(start, pattern: "yyyy-MM-dd HH:mm")
            }
            precondition(date("9/20/00") == "2000-09-20 08:05")
            precondition(date("  Friday ") == "2026-12-18 08:05")
            precondition(date("Dec 31") == "2026-12-31 08:05")
            precondition(date("Jan 1") == "2027-01-01 08:05")
            precondition(date("December 13, 2026") == "2026-12-13 08:05")
            precondition(date("2028-02-29") == "2028-02-29 08:05")
            precondition(date("2026-02-29") == nil && date("9/31/26") == nil)
            precondition(date("BA178") == nil && date("") == nil)
        }
        let spring = FlightLookup.typedDate("2026-03-08", from: shown)!
        let flight = RouteExample.search("BA 178", day: spring)[0]
        let before = jfk.instant(day: spring, hour: 0, minute: 5).addingTimeInterval(-600)
        precondition(FlightLookup.daysToGo(flight, now: before) == 1)
        print("Flight search dates, airport-local days, swaps, traveler identities and recents passed")
    }
}
