import Foundation

@main enum FlightRosterChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1_797_159_600)
        let seed = RouteExample.samples(now)
        var trips = seed
        func roster() -> FlightRoster {
            FlightRoster(ordered: trips.sorted { $0.takeoff < $1.takeoff }, now: now)
        }
        precondition(roster().names == ["Maya", "Sam"])
        precondition(roster().active("maya").map(\.flight) == ["BA 117"])
        precondition(roster().active("Sam").map(\.flight) == ["AA 121"])
        precondition(roster().active(nil).count == 2)
        precondition(roster().upcoming.count == 3 && roster().history.count == 9)
        let id = trips[1].id
        trips[1] = trips[1].reassigned(to: "  Sam \t ", defaultReminders: "Arrival only")
        precondition(trips[1].id == id && trips[1].alertLevel == "Arrival only")
        precondition(trips[1].travelerLabel == "Sam")
        precondition(roster().names == ["Maya", "Sam"])
        precondition(roster().active("Sam").map(\.flight) == ["AA 121", "UA 215"])
        precondition(roster().own.count == 11 && roster().upcoming.count == 2)
        precondition(roster().history.count == 9)
        trips[1] = trips[1].reassigned(to: " All ", defaultReminders: "Off")
        precondition(roster().active("All").count == 1 && roster().active(nil).count == 3)
        precondition(trips[1].alertLevel == "Arrival only")
        trips[1] = trips[1].reassigned(to: "", defaultReminders: "All")
        precondition(trips[1].id == id && trips[1].alertLevel == "Basics")
        precondition(roster().selected("All") == nil && roster().active("All").count == 2)
        trips[12].reportedPhase = .landed
        precondition(roster().active(nil).count == 1 && roster().selected("Maya") == nil)
        precondition(roster().own.count == 12 && roster().history.count == 9)
        precondition(roster().history.allSatisfy { !$0.isFriend })
        print("Flight roster checks passed")
    }
}
