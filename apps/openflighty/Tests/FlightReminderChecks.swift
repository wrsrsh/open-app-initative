import Foundation

@main enum FlightReminderChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1797159600)
        var item = RouteExample.samples(now)[1]
        func records(_ flight: Trip, plan: DeparturePlan? = nil) -> [FlightReminder] {
            FlightReminder.pending(for: flight, lead: 90, now: now, plan: plan)
        }
        precondition(records(item).isEmpty)
        item.source = .manual
        item.alertLevel = "Off"
        precondition(records(item).isEmpty)
        item.alertLevel = "Basics"
        precondition(records(item).count == 2)
        item.alertLevel = "All"
        let all = records(item)
        precondition(all.count == 3 && all.first?.date == item.takeoff.addingTimeInterval(-5400))
        item.gate = "Z27"
        item.friend = "Casey"
        item.delay += 15
        let updated = records(item)
        precondition(updated.map(\.id) == all.map(\.id))
        precondition(updated[0].date.timeIntervalSince(all[0].date) == 900)
        precondition(updated[0].title.contains("Casey") && updated[0].text.contains("Z27"))
        var plan = DeparturePlan()
        plan.notify = true
        plan.drive = 35
        // Personal leave-for-airport reminders must not follow a moved trip.
        precondition(records(item, plan: plan) == updated)
        item.alertLevel = "Arrival only"
        let arrival = records(item, plan: plan)
        precondition(arrival.count == 1 && arrival[0].date == item.touchdown)
        precondition(arrival[0].id == all[2].id && arrival[0].title.contains("Casey"))
        item.friend = ""
        item.alertLevel = "All"
        let planned = records(item, plan: plan)
        precondition(!planned.contains { $0.title.contains("Casey") })
        precondition(planned.count == 4 && planned[0].date == plan.leave(before: item.takeoff))
        let capped = FlightReminder.schedule([item], plans: [item.id:plan], lead: 90, now: now, maximum: 2)
        precondition(capped == Array(planned.prefix(2)))
        for phase in [FlightPhase.cancelled, .diverted, .landed] {
            item.reportedPhase = phase
            precondition(records(item, plan: plan).isEmpty)
        }
        precondition(FlightReminder.schedule([], plans: [item.id:plan], lead: 90, now: now).isEmpty)
        print("Flight reminder checks passed")
    }
}
