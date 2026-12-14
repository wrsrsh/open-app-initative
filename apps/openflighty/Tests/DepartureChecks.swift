import Foundation

@main enum DepartureChecks {
    static func main() throws {
        let airport = Airport.byCode["MSP"]!
        let tick = Date(timeIntervalSince1970: 1797159600)
        let start = airport.instant(day: tick, hour: 13, minute: 16)
        var plan = DeparturePlan()
        precondition(plan.airportMinutes == 120 && plan.total == 120)
        precondition(airport.time(plan.leave(before: start)) == "11:16 AM")
        plan.drive = 15
        plan.buffer = 10
        precondition(plan.total == 145 && airport.time(plan.leave(before: start)) == "10:51 AM")
        precondition(airport.time(plan.arrive(before: start)) == "11:16 AM")
        let original = plan.steps
        plan.showSteps = true
        precondition(plan.steps == original && plan.total == 145)
        plan.toggle(.parking)
        precondition(plan.airportMinutes == 135)
        precondition(airport.time(plan.begin(.security, before: start)) == "11:16 AM")
        plan.toggle(.security)
        plan.toggle(.lounge)
        precondition(plan.airportMinutes == 45 && plan.total == 70)
        plan.setMinutes(20, for: .parking)
        precondition(plan.airportMinutes == 50 && plan.total == 75)
        plan.setAirportTotal(70)
        precondition(plan.extra == 20 && plan.total == 95)
        plan.setAirportTotal(35)
        precondition(plan.extra == 0 && plan.airportMinutes == 35)
        plan.showSteps = false
        precondition(plan.total == 60)
        let changed = start.addingTimeInterval(1500)
        precondition(plan.leave(before: changed).timeIntervalSince(plan.leave(before: start)) == 1500)
        for target in 0...300 {
            var editable = DeparturePlan()
            editable.setAirportTotal(target)
            precondition(editable.airportMinutes == target && editable.selected.count == 3)
            let saved = try JSONDecoder().decode(DeparturePlan.self, from: JSONEncoder().encode(editable))
            precondition(saved == editable)
        }
        print("Departure planner checks passed")
    }
}
