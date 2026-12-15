import Foundation

@main
struct StarterGuideChecks {
    static func local() -> LinearWorkspace {
        var value = LinearWorkspace.local(name: "Meadow", team: "Meadow", prefix: "MDO", user: "Kai", theme: "Dark")
        value.regionalDates = "European Union"
        return value
    }

    static func verifyEarlierFiles(on disk: LinearDisk) throws {
        for lesson in PullRequestLesson.allCases {
            var old = local()
            lesson.apply(to: &old)
            let original = old
            old.starterGuide = nil
            try disk.save(old)
            let data = try Data(contentsOf: disk.url)
            precondition(!String(decoding: data, as: UTF8.self).contains("starterGuide"))
            let restored = try disk.read()!
            precondition(restored == original && restored.starterProgress?.lesson == lesson)
            let untouched = try Data(contentsOf: disk.url)
            precondition(data == untouched)
            old.issues[2].details += "\nMy own project notes."
            try disk.save(old)
            let custom = try disk.read()!
            precondition(custom.starterProgress == nil && custom == old)
        }
        var example = LinearWorkspace.example()
        example.regionalDates = "United States"
        try disk.save(example)
        let untouched = try disk.read()!
        precondition(untouched.starterProgress == nil && untouched == example)
    }

    static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = LinearDisk(url: folder.appendingPathComponent("workspace.json"))
        try verifyEarlierFiles(on: disk)
        var book = local()
        let initial = book.starterProgress!
        precondition(initial.rows.map(\.code) == ["MDO-1", "MDO-2", "MDO-3", "MDO-4"])
        precondition(initial.lesson == .draft && initial.completed == 0 && initial.project.code == "MDO-3")
        let stale = initial.transition!
        var edited = initial.project
        edited.status = .doing
        precondition(book.save(edited))
        precondition(book.starterProgress?.transition == nil && book.starterProgress?.lesson == .draft)
        let manual = book
        precondition(!book.advanceStarter(stale) && book == manual)
        edited = book.issue(edited.id)!
        edited.status = .todo
        edited.details = "Keep these notes."
        edited.title = "Organize the fieldwork"
        edited.priority = .high
        edited.assignee = book.me
        book.teams.append(LocalTeam(id: "NEW", name: "Fieldwork", icon: "leaf"))
        edited.team = "NEW"
        precondition(book.save(edited))
        let moved = book
        precondition(!book.advanceStarter(stale) && book == moved)
        let active = book.starterProgress!
        precondition(active.project.id == initial.project.id && active.project.code == "NEW-1")
        book.archiveIssue(edited.id)
        let archived = book
        precondition(book.starterProgress?.transition == nil && book.starterProgress?.project.deleted != nil)
        precondition(!book.advanceStarter(active.transition!) && book == archived)
        book.restore(edited.id)
        var item = book.starterProgress!.rows[0]
        item.status = .done
        precondition(book.save(item))
        precondition(book.starterProgress!.completed == 1)
        book.archiveIssue(item.id)
        precondition(book.starterProgress!.completed == 0)
        book.restore(item.id)
        let notices = book.inbox
        for event in [PullRequestLesson.opened, .merged, .reverted] {
            let action = book.starterProgress!.transition!
            precondition(action.next == event && book.advanceStarter(action))
            let advanced = book
            precondition(!book.advanceStarter(action) && book == advanced)
            try disk.save(book)
            book = try disk.read()!
            let progress = book.starterProgress!
            precondition(progress.lesson == event && progress.project.status == event.status)
            precondition(progress.completed == (event == .merged ? 2 : 1))
            precondition(progress.project.details == "Keep these notes.\n\n" + StarterGuide.link)
            precondition(progress.project.title == edited.title && progress.project.priority == .high)
            precondition(progress.project.assignee == book.me && progress.project.id == edited.id)
            precondition(book.inbox == notices && book.issues.count == 4)
        }
        precondition(book.starterProgress?.transition == nil)
        var invalid = book
        invalid.starterGuide = StarterGuide(issueIDs: Array(repeating: edited.id, count: 4))
        precondition(invalid.starterProgress == nil)
        invalid.starterGuide = StarterGuide(issueIDs: [edited.id])
        precondition(invalid.starterProgress == nil)
        invalid.starterGuide = StarterGuide(issueIDs: [UUID(), UUID(), UUID(), UUID()])
        precondition(invalid.starterProgress == nil)
        print("Starter guide preserved all four earlier stages, real IDs, manual changes and archive safety")
    }
}
