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
