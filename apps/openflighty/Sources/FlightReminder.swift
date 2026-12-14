import Foundation

struct FlightReminder: Identifiable, Sendable, Equatable {
    let id: String
    let date: Date
    let title: String
    let text: String

    static func identifiers(_ item: Trip) -> [String] {
        ["pre", "depart", "arrive", "leave"].map { "openflighty-\(item.id)-\($0)" }
    }

    static func pending(for item: Trip, lead: Int, now: Date, plan: DeparturePlan?, includeSample: Bool = false) -> [Self] {
        guard (includeSample || item.source != .example), ["Basics", "All", "Arrival only"].contains(item.alertLevel),
              ![FlightPhase.cancelled, .landed, .diverted].contains(item.phase(at: now)) else { return [] }
        let display = item.friend.isEmpty ? item.flight : item.friend + " · " + item.flight
        let gate = item.gate.isEmpty ? "" : " · Gate " + item.gate
        let title = display + " · " + item.compact
        let ids = identifiers(item)
        var list: [Self] = []
        func add(_ key: Int, _ date: Date, _ body: String) {
            guard date.timeIntervalSince(now) > 1 else { return }
            list.append(Self(id: ids[key], date: date, title: title, text: body))
        }
        if item.alertLevel != "Arrival only" {
            add(0, item.takeoff.addingTimeInterval(-Double(lead) * 60), "Scheduled departure in " + duration(lead) + gate)
        }
        if item.alertLevel == "All" { add(1, item.takeoff, "Scheduled departure from " + item.origin + gate) }
        add(2, item.touchdown, "Expected arrival at " + item.destination)
        if !item.isFriend, let plan, plan.notify {
            add(3, plan.leave(before: item.takeoff), "Time to leave for " + item.origin + ". Allow " + duration(plan.total) + " before departure.")
        }
        return list.sorted { $0.date < $1.date }
    }

    static func schedule(_ trips: [Trip], plans: [UUID:DeparturePlan], lead: Int, now: Date, maximum: Int = 60) -> [Self] {
        let pending = trips.flatMap { item in
            Self.pending(for: item, lead: lead, now: now, plan: plans[item.id])
        }
        let ordered = pending.sorted { a, b in a.date == b.date ? a.id < b.id : a.date < b.date }
        return Array(ordered.prefix(maximum))
    }
}
