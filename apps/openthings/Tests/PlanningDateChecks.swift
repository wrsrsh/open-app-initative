import Foundation

@main struct PlanningDateChecks {
    static func main() throws {
        for (zone, month, friday, hours) in [
            ("America/Chicago", 3, 6, 71), ("Europe/Berlin", 3, 27, 71),
            ("Asia/Kolkata", 3, 6, 72), ("America/New_York", 10, 30, 73)
        ] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: zone)!
            calendar.locale = Locale(identifier: "en_US")
            let start = calendar.date(from: DateComponents(year: 2026, month: month, day: friday))!
            let before = calendar.date(byAdding: .day, value: -5, to: start)!
            let today = calendar.date(byAdding: .hour, value: 17, to: before)!
            let saturday = calendar.date(byAdding: .day, value: 1, to: start)!
            let monday = calendar.date(byAdding: .day, value: 3, to: start)!
            func parse(_ text: String, after day: Date? = nil) -> Date? {
                TaskBook.plannedDay(text, from: today, after: day, calendar: calendar)
            }
            precondition(parse(" Friday\n") == start)
            precondition(parse("next fri") == start)
            precondition(parse("monday", after: start) == monday)
            precondition(parse("in 3 days", after: start) == monday)
            precondition(parse("today", after: monday) == before)
            precondition(parse("tomorrow") == calendar.date(byAdding: .day, value: 1, to: before))
            precondition(parse("Friday afternoon") == nil && parse("") == nil)
            precondition(TaskBook.plannedDay("Friday", from: start, calendar: calendar) ==
                         calendar.date(byAdding: .day, value: 7, to: start))
            precondition(Int(monday.timeIntervalSince(start)) == hours * 3600)
            var item = Todo(title: "Book the studio")
            item.plan(start, calendar: calendar)
            item.deadline = monday
            precondition(!item.today(today, calendar: calendar))
            precondition(item.role(on: start, calendar: calendar) == .start)
            precondition(item.role(on: monday, calendar: calendar) == .deadline)
            precondition(item.role(on: saturday, calendar: calendar) == nil)
            item.plan(today, evening: true, calendar: calendar)
            precondition(item.evening && item.today(today, calendar: calendar) && item.deadline == monday)
            item.plan(start, calendar: calendar)
            precondition(!item.evening && item.deadline == monday)
            var book = TaskBook()
            book.save(item)
            func visibleDates() -> [Date] {
                book.timeline(now: today, calendar: calendar)
                    .filter { $0.items.contains(where: { $0.id == item.id }) }.map(\.day)
            }
            precondition(visibleDates() == [start, monday])
            item.plan(saturday, calendar: calendar)
            book.save(item)
            precondition(visibleDates() == [saturday, monday])
            precondition(item.deadline == monday)
            item.plan(monday, calendar: calendar)
            book.save(item)
            precondition(item.role(on: monday, calendar: calendar) == .both)
            precondition(visibleDates() == [monday])
            let mondayGroup = book.timeline(now: today, calendar: calendar).first { $0.day == monday }
            precondition(mondayGroup?.items.count == 1)
            item.plan(calendar: calendar)
            book.save(item)
            precondition(visibleDates() == [monday])
            precondition(!item.today(start, calendar: calendar) && item.today(monday, calendar: calendar))
            item.plan(start, calendar: calendar)
            book.save(item)
            book.complete(item.id, now: today, calendar: calendar)
            precondition(visibleDates().isEmpty)
            book.complete(item.id, now: today, calendar: calendar)
            precondition(visibleDates() == [start, monday])
            let restored = try JSONDecoder().decode(TaskBook.self, from: JSONEncoder().encode(book))
            precondition(restored.todos.count == 1 && restored.todos.first == item)
        }
        print("Weekend starts, deadlines, evening changes and distinct timeline rows passed")
    }
}
