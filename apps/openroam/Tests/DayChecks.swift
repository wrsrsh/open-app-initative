import Foundation

@main
struct DayChecks {
    static func main() throws {
        var zone = Calendar(identifier: .gregorian)
        zone.timeZone = TimeZone(identifier: "America/New_York")!
        func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
            zone.date(from: DateComponents(year: y, month: m, day: d))!
        }
        let february = date(2028, 2, 29), march = date(2028, 3, 1)
        precondition(DailyStepper.firstOfNextMonth.date(from: february, calendar: zone) == march)
        precondition(DailyStepper.lastOfPreviousMonth.date(from: march, calendar: zone) == february)
        precondition(DailyStepper.firstOfNextMonth.date(from: date(2026, 12, 3), calendar: zone) == date(2027, 1, 1))
        for day in [date(2026, 3, 8), date(2026, 11, 1), february] {
            let next = DailyStepper.next.date(from: day, calendar: zone)
            precondition(DailyStepper.previous.date(from: next, calendar: zone) == day)
            precondition(zone.component(.hour, from: next) == 0)
        }
        var graph = NoteGraph(name: "Archive")
        let title = RoamDate.title(february, calendar: zone)
        let id = graph.ensure(title)
        let daily = graph.ensure(title, date: february)
        precondition(id == daily && graph.pages.count == 1)
        graph.update(id) { $0.append("February notes") }
        graph.ensure(RoamDate.title(march, calendar: zone), date: march)
        let data = try JSONEncoder().encode(graph)
        var saved = try JSONDecoder().decode(NoteGraph.self, from: data)
        precondition(saved.ensure(title, date: february) == id)
        precondition(saved.page(id)?.blocks.first?.text == "February notes" && saved.pages.count == 2)
        print("Daily navigation passed: leap day, year boundary, DST and stable identity")
    }
}
