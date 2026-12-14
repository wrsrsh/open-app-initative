import Foundation

@main
struct ThingsWidgetChecks {
    static func main() throws {
        let calendar = Calendar.current
        let date = calendar.startOfDay(for: Date())
        var book = TaskBook.sample(now: date)
        let projection = book.widgetData(from: date)
        precondition(projection.days.count == 8)
        precondition(projection.summary(at: date)?.count == book.items(.smart(.today), now: date).count)
        precondition(projection.summary(at: date)?.urgent == 1)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: date)!
        precondition(projection.summary(at: tomorrow)?.count == book.items(.smart(.today), now: tomorrow).count)
        let row = projection.days[0].rows[0]
        let route = ThingsWidgetData.Route.item(row.id)
        precondition(ThingsWidgetData.Route(url: route.url) == route)
        precondition(ThingsWidgetData.Route(url: ThingsWidgetData.Route.today.url) == .today)
        precondition(ThingsWidgetData.Route(url: ThingsWidgetData.Route.add.url) == .add)
        for bad in ["openthings://todo", "openthings://add?title=Unknown", "https://today",
                    "openthings://todo/\(row.id)/backup", "openthings://member@today", "openthings://today#link"] {
            precondition(ThingsWidgetData.Route(url: URL(string: bad)!) == nil)
        }
        precondition(book.linkedTodo(row.id)?.title == row.title)
        book.complete(row.id)
        precondition(book.widgetData(from: date).days[0].count == projection.days[0].count - 1)
        let index = book.todos.firstIndex { $0.id == row.id }!
        book.todos[index].deleted = date
        precondition(book.linkedTodo(row.id) == nil)
        let encoded = try JSONEncoder().encode(projection)
        let output = String(decoding: encoded, as: UTF8.self)
        precondition(!output.contains("\"notes\"") && !output.contains("\"tags\"") && !output.contains("\"checks\""))
        print("OpenThings widget projection, day rollover, minimal payload and stale link checks passed")
    }
}
