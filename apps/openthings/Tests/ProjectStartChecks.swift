import Foundation

@main
struct ProjectStartChecks {
    static func main() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let before = calendar.date(from: DateComponents(year: 2026, month: 3, day: 7, hour: 16))!
        let start = calendar.date(byAdding: .day, value: 9, to: before)!
        let midnight = calendar.startOfDay(for: start)
        let older = Data(#"{"id":"12EF3549-033F-4563-BBA7-FDDD42EF603B","title":"May","notes":"","headings":[]}"#.utf8)
        let legacy = try JSONDecoder().decode(Project.self, from: older)
        precondition(legacy.start == nil && legacy.placement(at: before) == .anytime)
        let trip = Project(title: "Train trip", start: .on(start))
        let later = Project(title: "Kitchen", start: .someday)
        let deferred = Todo(title: "Pick a hotel", project: trip.id, inbox: false)
        let active = Todo(title: "Buy tickets", project: trip.id, inbox: false, start: before)
        let other = Todo(title: "Buy tiles", project: later.id, inbox: false)
        let due = Todo(title: "Return samples", project: later.id, inbox: false, deadline: before)
        var book = TaskBook(projects: [trip, later], todos: [deferred, active, other, due])
        precondition(trip.placement(at: midnight.addingTimeInterval(-1), calendar: calendar) == .upcoming)
        precondition(trip.placement(at: midnight, calendar: calendar) == .today)
        precondition(later.placement(at: midnight) == .someday)
        precondition(book.projectDates(now: before, calendar: calendar) == [midnight: [trip]])
        precondition(book.timeline(now: before, calendar: calendar).last?.day == midnight)
        precondition(book.items(.smart(.anytime), now: before) == [active, due])
        precondition(book.items(.smart(.today), now: before) == [active, due])
        precondition(book.items(.project(trip.id), now: before) == [deferred, active])
        precondition(book.items(.smart(.anytime), now: start) == [deferred, active, due])
        let data = try JSONEncoder().encode(book)
        let restored = try JSONDecoder().decode(TaskBook.self, from: data)
        precondition(restored == book)
        book.projects[1].start = nil
        precondition(book.items(.smart(.anytime), now: start) == book.todos)
        print("Project scheduling passed: migration, local midnight, explicit child dates, future plans and Someday")
    }
}
