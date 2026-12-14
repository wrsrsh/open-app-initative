import Foundation

@main struct OrganizationChecks {
    static func main() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Chicago")!
        let now = calendar.date(from: DateComponents(year: 2028, month: 5, day: 12, hour: 10))!
        var book = TaskBook.sample(now: now, calendar: calendar)
        let deck = book.projects.first { $0.title == "Prepare Presentation" }!
        let first = deck.headings[0], second = deck.headings[1]
        let intro = book.todos.first { $0.title == "Revise introduction" }!
        let guide = book.todos.first { $0.title == "Borrow Emma’s travel guide" }!
        let waiting = book.todos.first { $0.tags.contains("Waiting") }!
        let completed = book.todos.first { $0.completed != nil }!
        precondition(book.progress(in: deck.id) == ProjectProgress(finished: 1, total: 9))
        precondition(book.progress(in: deck.id, under: second.id).remaining == 4)
        book.fold(second.id, in: deck.id, collapsed: true)
        let old = book
        precondition(!book.assign([intro.id,completed.id], to: second.id, in: deck.id))
        precondition(!book.assign([intro.id], to: UUID(), in: deck.id))
        precondition(book == old)
        precondition(book.assign([intro.id], to: second.id, in: deck.id))
        precondition(book.projects.first { $0.id == deck.id }?.headings.last?.collapsed == false)
        precondition(book.progress(in: deck.id, under: first.id).remaining == 3)
        precondition(book.progress(in: deck.id, under: second.id).remaining == 5)
        precondition(book.progress(in: deck.id, under: first.id).summary == "0 of 3 completed")
        precondition(book.progress(in: deck.id, under: second.id).summary == "0 of 5 completed")
        precondition(book.progress(in: deck.id) == old.progress(in: deck.id))
        let planning = Heading(title: "Planning"), planting = Heading(title: "Planting")
        let garden = Project(title: "Kitchen garden", headings: [planning, planting])
        let order = Todo(title: "Order seeds", project: garden.id, heading: planning.id, inbox: false)
        let sow = Todo(title: "Sow herbs", project: garden.id, heading: planning.id, inbox: false)
        let label = Todo(title: "Label pots", project: garden.id, heading: planting.id, inbox: false)
        var kitchen = TaskBook(projects: [garden], todos: [order, sow, label])
        kitchen.complete(order.id, now: now, calendar: calendar)
        precondition(kitchen.progress(in: garden.id, under: planning.id).summary == "1 of 2 completed")
        precondition(kitchen.assign([sow.id], to: planting.id, in: garden.id))
        precondition(kitchen.progress(in: garden.id, under: planning.id).summary == "1 of 1 completed")
        precondition(kitchen.progress(in: garden.id, under: planting.id).summary == "0 of 2 completed")
        precondition(kitchen.progress(in: garden.id).summary == "1 of 3 completed")
        kitchen.complete(sow.id, now: now, calendar: calendar)
        kitchen.finishHeading(planting.id, in: garden.id, now: now, calendar: calendar)
        precondition(kitchen.progress(in: garden.id).summary == "3 of 3 completed")
        var draft = sow
        draft.title = " \n\t "
        draft.notes = "Two rows by the window."
        draft.checks = [Check(text: "Mist the seedlings", checked: true)]
        var inline = TaskBook(todos: [sow])
        let resolved = inline.resolvingInlineEdit(draft)
        precondition(resolved.title == sow.title && resolved.notes == draft.notes)
        inline.save(resolved)
        precondition(inline.todos == [resolved] && inline.todos[0].checks == draft.checks)
        draft.title = "Sow basil"
        precondition(inline.resolvingInlineEdit(draft) == draft)
        let blank = Todo(title: "    ")
        inline.save(inline.resolvingInlineEdit(blank))
        precondition(inline.todos.count == 1)
        let newIntro = book.todos.first { $0.id == intro.id }!
        precondition(newIntro.title == intro.title && newIntro.notes == intro.notes && newIntro.active)
        let shared: Set<UUID> = [intro.id, guide.id, waiting.id]
        book.setTags(["  Field trip ", "field TRIP", ""], for: shared)
        precondition(book.sharedTags(in: shared) == ["Field trip"])
        precondition(book.tags.filter { $0 == "Field trip" }.count == 1)
        precondition(book.matching(" Prague ", deep: false, tag: "Field trip").isEmpty)
        precondition(book.matching(" Prague ", deep: true, tag: "Field trip").map(\.id) == [intro.id])
        precondition(book.matching("Prague", deep: true, tag: "Office").isEmpty)
        precondition(book.matching("proof", deep: true).count == 2)
        precondition(book.matching("", deep: true, tag: "Field trip").map(\.id) == [guide.id,intro.id,waiting.id])
        book.setTags(["Office"], for: shared)
        precondition(book.sharedTags(in: shared) == ["Office"])
        precondition(book.todos.first { $0.id == waiting.id }?.tags == ["Waiting", "Office"])
        precondition(book.matching("", deep: true, tag: "Field trip").isEmpty)
        book.complete(intro.id, now: now, calendar: calendar)
        precondition(book.progress(in: deck.id) == ProjectProgress(finished: 2, total: 9))
        precondition(book.progress(in: deck.id, under: second.id).finished == 1)
        let repeatItem = Todo(title: "Rehearse", project: deck.id, heading: first.id, inbox: false,
                              start: now, rule: .weekly)
        book.save(repeatItem)
        book.finishHeading(first.id, in: deck.id, now: now, calendar: calendar)
        let scheduled = book.todos.filter { $0.heading == first.id && $0.active }
        precondition(scheduled.count == 1 && scheduled.first?.title == "Rehearse")
        precondition(book.progress(in: deck.id, under: first.id) == ProjectProgress(finished: 4, total: 5))
        book.finishHeading(second.id, in: deck.id, now: now, calendar: calendar)
        precondition(book.progress(in: deck.id, under: second.id).fraction == 1)
        let previous = book
        book.finishHeading(second.id, in: deck.id, now: now, calendar: calendar)
        precondition(book == previous)
        book.todos[book.todos.firstIndex { $0.id == intro.id }!].deleted = now
        precondition(book.matching("Prague", deep: true).isEmpty)
        precondition(book.progress(in: deck.id, under: second.id) == ProjectProgress(finished: 4, total: 4))
        book.fold(first.id, in: deck.id, collapsed: true)
        let restored = try JSONDecoder().decode(TaskBook.self, from: JSONEncoder().encode(book))
        precondition(book == restored)
        print("Heading progress, recurring completions, safe moves, tag registration, mixed selections and scoped search passed.")
    }
}
