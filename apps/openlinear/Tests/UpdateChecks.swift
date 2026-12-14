import Foundation

@main
struct UpdateChecks {
    static func main() throws {
        var book = LinearWorkspace.example()
        let habit = book.activeProjects.first { $0.team == "HBT" }!
        let ride = book.activeProjects.first { $0.team == "RIDE" }!
        let update = habit.updates[0]
        let initial = book.inbox
        precondition(!book.changeUpdate(update.id, in: ride.id, .draft("Outside")))
        precondition(book.changeUpdate(update.id, in: habit.id, .draft("Check the **build**")))
        precondition(book.changeUpdate(update.id, in: habit.id, .react("👀")))
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        let disk = LinearDisk(url: path.appendingPathComponent("sample.json"))
        try disk.save(book)
        var copy = try disk.read()!
        precondition(copy.update(update.id, in: habit.id)?.commentDraft == "Check the **build**")
        precondition(copy.update(update.id, in: habit.id)?.reactions?["👀"] == [copy.me])
        precondition(copy.changeUpdate(update.id, in: habit.id, .post("Check the **build**")))
        precondition(!copy.changeUpdate(update.id, in: habit.id, .post("Check the **build**")))
        let posted = copy.update(update.id, in: habit.id)!
        precondition(posted.commentDraft == nil && posted.comments.count == 1)
        let note = posted.comments[0]
        copy.me = "mira"
        precondition(!copy.changeUpdate(update.id, in: habit.id, .remove(note.id)))
        precondition(!copy.changeUpdate(update.id, in: habit.id, .edit(note.id, "Someone else")))
        precondition(copy.changeUpdate(update.id, in: habit.id, .react("👀")))
        copy.me = book.me
        precondition(copy.changeUpdate(update.id, in: habit.id, .react("👀")))
        precondition(copy.update(update.id, in: habit.id)?.reactions?["👀"] == ["mira"])
        precondition(copy.changeUpdate(update.id, in: habit.id, .edit(note.id, "Reviewed")))
        precondition(copy.update(update.id, in: habit.id)?.comments[0].edited != nil)
        copy.archiveProject(habit.id)
        precondition(!copy.changeUpdate(update.id, in: habit.id, .remove(note.id)))
        copy.restore(habit.id)
        precondition(copy.changeUpdate(update.id, in: habit.id, .remove(note.id)))
        precondition(copy.update(update.id, in: habit.id)?.comments.isEmpty == true)
        precondition(copy.inbox == initial && copy.project(ride.id) == ride)
        print("Project update checks passed for scoped replies, ownership, drafts, reactions and replay protection")
    }
}
