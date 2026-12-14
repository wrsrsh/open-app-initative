import Foundation

@main
struct TaskBookChecks {
    static func main() throws {
        let calendar = Calendar.current
        let now = calendar.startOfDay(for: Date())
        func day(_ amount: Int) -> Date { calendar.date(byAdding: .day, value: amount, to: now)! }
        var book = TaskBook.sample(now: now)
        precondition(book.items(.smart(.today), now: now).count == 8)
        precondition(book.items(.smart(.today), now: now).filter(\.evening).count == 3)
        precondition(book.items(.smart(.inbox), now: now).count == 2)
        precondition(book.items(.smart(.tomorrow), now: now).count == 2)
        precondition(book.timeline(now: now).count == 7)
        let item = Todo(title: "Book a table", notes: "Dinner", checks: [Check(text: "Patio", checked: true)],
                        tags: ["Friends"], inbox: false, start: day(2), deadline: day(4),
                        reminder: day(2).addingTimeInterval(36000), rule: .weekly)
        book.save(item)
        precondition(book.tags.contains("Friends"))
        precondition(!item.search("patio", deep: false) && item.search("patio", deep: true))
        precondition(book.timeline(now: now).filter { $0.items.contains(item) }.count == 2)
        precondition(!item.matches(.smart(.anytime), now: now))
        precondition(item.matches(.smart(.anytime), now: day(2)))
        precondition(item.matches(.smart(.today), now: day(3)))
        precondition(!item.matches(.smart(.upcoming), now: day(5)))
        book.complete(item.id, now: day(3))
        precondition(book.items(.smart(.logbook)).first?.id == item.id)
        let next = book.todos.last!
        precondition(next.start == day(9) && next.deadline == day(11) && next.checks.first?.checked == false)
        precondition(calendar.component(.hour, from: next.reminder!) == 10)
        book.complete(item.id)
        book.complete(item.id)
        precondition(book.todos.last?.id == next.id)
        let recurring = RepeatRule.daily.next(after: day(-100), relativeTo: now)
        precondition(recurring == day(1))
        let project = book.projects.first { !$0.headings.isEmpty }!
        let heading = project.headings[0]
        book.move([item.id, next.id], before: book.todos.first!.id, heading: heading.id, project: project.id)
        precondition(book.todos[0].id == item.id && book.todos[1].heading == heading.id)
        book.removeHeading(heading.id, project: project.id)
        precondition(book.todos.allSatisfy { $0.heading != heading.id })
        book.removeContainer(.project(project.id))
        precondition(book.todos[0].area == project.area)
        book.removeContainer(.area(project.area!))
        precondition(book.todos[0].area == nil)
        book.removeContainer(.tag("Friends"))
        precondition(book.todos.allSatisfy { !$0.tags.contains("Friends") })
        book.todos[0].deleted = now
        precondition(book.items(.smart(.trash)).first?.id == item.id)
        precondition(!book.items(.smart(.logbook)).contains { $0.id == item.id })

        var zone = Calendar(identifier: .gregorian)
        zone.timeZone = TimeZone(identifier: "America/New_York")!
        func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0) -> Date {
            zone.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
        }
        let end = Todo(title: "Month end", inbox: false, start: date(2026, 1, 31),
                       reminder: date(2026, 1, 31, 10), rule: .monthly)
        var february = end.copyForNextOccurrence(after: date(2026, 1, 31), calendar: zone)!
        precondition(february.start == date(2026, 2, 28))
        let march = february.copyForNextOccurrence(after: date(2026, 2, 27), calendar: zone)!
        precondition(march.start == date(2026, 3, 31) && march.reminder == date(2026, 3, 31, 10))
        february.plan(date(2026, 2, 20), calendar: zone)
        let rescheduled = february.copyForNextOccurrence(after: date(2026, 2, 20), calendar: zone)!
        precondition(rescheduled.start == date(2026, 3, 20))
        let leap = Todo(title: "Leap year", inbox: false, start: date(2024, 2, 29), rule: .yearly)
        let regular = leap.copyForNextOccurrence(after: date(2024, 2, 29), calendar: zone)!
        let nextLeap = regular.copyForNextOccurrence(after: date(2027, 5, 1), calendar: zone)!
        precondition(regular.start == date(2025, 2, 28) && nextLeap.start == date(2028, 2, 29))
        var scheduled = end
        scheduled.deadline = date(2026, 2, 2)
        scheduled.checks = [Check(text: "Collect invoices", checked: true)]
        var series = TaskBook(todos: [scheduled])
        let origin = date(2026, 1, 31)
        let preview = scheduled.upcomingOccurrences(after: origin, count: 3, calendar: zone)
        precondition(preview.map(\.start) == [date(2026, 2, 28), date(2026, 3, 31), date(2026, 4, 30)])
        precondition(preview[1].deadline == date(2026, 4, 2) && preview[1].reminder == date(2026, 3, 31, 10))
        precondition(scheduled.upcomingOccurrences(after: origin, count: 0, calendar: zone).isEmpty)
        precondition(!series.skipOccurrence(UUID(), now: origin, calendar: zone))
        for expected in preview {
            precondition(series.skipOccurrence(scheduled.id, now: origin, calendar: zone))
            let active = series.todos[0]
            precondition(series.todos.count == 1 && active.id == scheduled.id && active.active)
            precondition(active.start == expected.start && active.deadline == expected.deadline && active.reminder == expected.reminder)
            precondition(active.checks.count == 1 && !active.checks[0].checked)
            precondition(series.pendingReminders(at: origin).count == 1)
            precondition(series.items(.smart(.logbook)).isEmpty)
        }
        series.complete(scheduled.id, now: origin, calendar: zone)
        precondition(series.todos.count == 2 && series.todos[1].start == date(2026, 5, 31))
        precondition(!series.skipOccurrence(scheduled.id, now: origin, calendar: zone))
        series.complete(scheduled.id, now: origin, calendar: zone)
        precondition(!series.skipOccurrence(scheduled.id, now: origin, calendar: zone))
        precondition(series.todos.count == 2)
        series.todos[1].rule = .never
        precondition(!series.skipOccurrence(series.todos[1].id, now: origin, calendar: zone))
        let overdue = scheduled.upcomingOccurrences(after: date(2027, 8, 14), count: 1, calendar: zone)
        precondition(overdue.first?.start == date(2027, 8, 31))
        var alerts = TaskBook(todos: [end])
        let original = alerts.pendingReminders(at: date(2026, 1, 30))
        alerts.todos[0].reminder = date(2026, 1, 31, 12)
        let adjusted = alerts.pendingReminders(at: date(2026, 1, 30))
        precondition(original.count == 1 && adjusted.count == 1 && original[0].id == adjusted[0].id)
        precondition(adjusted[0].reminder == date(2026, 1, 31, 12))
        alerts.complete(end.id, now: date(2026, 1, 31), calendar: zone)
        precondition(alerts.pendingReminders(at: date(2026, 1, 31)).count == 1)
        precondition(alerts.pendingReminders(at: date(2026, 3, 1)).isEmpty)

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let disk = PlannerDisk(url: dir.appendingPathComponent("test.json"))
        try disk.write(book)
        let loaded = try disk.read(default: TaskBook())
        precondition(loaded == book)
        try Data("{".utf8).write(to: disk.url)
        do {
            _ = try disk.read(default: book)
            fatalError("Corrupt library was accepted")
        } catch is DecodingError { }
        print("OpenThings model checks passed")
    }
}
