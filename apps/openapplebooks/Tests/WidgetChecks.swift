import Foundation

@main
struct WidgetChecks {
    static func main() throws {
        typealias Model = ReadingWidgetModel
        typealias Route = Model.Route
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.firstWeekday = 2
        let sunday = calendar.date(from: DateComponents(year: 2026, month: 3, day: 8, hour: 19))!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: sunday)!
        let summary = Model.sample(on: sunday, calendar: calendar)
        let encoded = try JSONEncoder().encode(summary)
        let copy = try JSONDecoder().decode(Model.self, from: encoded)
        precondition(summary == copy && summary.items.count == 2)
        precondition(summary.currentMinutes(at: sunday, calendar: calendar) == 7)
        precondition(summary.currentMinutes(at: tomorrow, calendar: calendar) == 0)
        precondition(summary.reached(on: sunday, calendar: calendar))
        precondition(!summary.reached(on: tomorrow, calendar: calendar))
        let days = Model.week(at: sunday, calendar: calendar)
        precondition(days.count == 7 && calendar.component(.weekday, from: days[0]) == 2)
        precondition(calendar.isDate(days[6], inSameDayAs: sunday))
        precondition(Route(url: Route.home.url) == .home)
        for item in summary.items {
            let route = Route.resume(item.id)
            precondition(Route(url: route.url) == route)
            precondition(route.allowedID(in: nil) == nil)
            precondition(route.allowedID(in: summary) == item.id)
        }
        precondition(Route.resume("unknown").allowedID(in: summary) == nil)
        for invalid in ["https://reading/pride", "openapplebooks://other/pride", "openapplebooks://reading:80/pride",
                        "openapplebooks://reading/pride#form", "openapplebooks://reading/%2e%2e",
                        "openapplebooks://reading/a/b", "openapplebooks://reading/pride?cmd=add",
                        "openapplebooks://user@reading/pride", "openapplebooks://reading/%70ride",
                        "openapplebooks://reading/" + String(repeating:"a",count:43)] {
            precondition(Route(url: URL(string: invalid)!) == nil)
        }
        print("Reading summary, week boundary, DST, private mode and route checks passed")
    }
}
