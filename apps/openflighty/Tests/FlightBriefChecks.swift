import Foundation

@main enum FlightBriefChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1797159600)
        let archive = RouteExample.samples(now).map { value in
            var trip = value
            trip.note = "test note"
            trip.booking = "XX7777"
            trip.seat = "97F"
            trip.cabin = "test class"
            trip.tail = "DEMO000"
            return trip
        }
        let friends = archive.filter { $0.friend == "Maya" }
        let solo = FlightBrief(visible: friends, title: "Friends")!
        precondition(solo.count == 1 && solo.text.contains("BA 117"))
        for forbidden in ["Maya", "Sam", "AA 121", "JL 2", "test note", "XX7777", "97F", "test class", "DEMO000"] {
            precondition(solo.text.range(of: "\\b" + forbidden + "\\b", options: .regularExpression) == nil)
        }
        precondition(solo.text.hasPrefix("Sample itinerary"))
        let personal = archive.filter { !$0.isFriend && $0.phase(at: now) != .landed }
        let current = FlightBrief(visible: personal, title: "My Flights")!
        precondition(current.count == 3 && current.text.contains("JL 2") && !current.text.contains("BA 117"))
        let past = archive.filter { !$0.isFriend && $0.phase(at: now) == .landed }
        let history = FlightBrief(visible: past, title: "Past Flights")!
        precondition(history.count == 9 && !history.text.contains("JL 2") && history.text.contains("AS 331"))
        precondition(FlightBrief(visible: [], title: "Airports") == nil)
        print("Flight brief privacy checks passed")
    }
}
