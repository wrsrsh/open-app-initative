import Foundation

@main
struct DraftChecks {
    static func main() throws {
        var workspace = LinearWorkspace.example()
        let project = workspace.activeProjects.first { $0.team == "HBT" }!
        let count = workspace.issues.count
        var habit = workspace.newIssue(project: project.id)
        habit.title = "Schedule the next reminder"
        habit.details = "Show **only** enabled days."
        habit.assignee = workspace.me
        habit.priority = .high
        habit.status = .doing
        habit.milestone = project.milestones.first?.id
        habit.attachments = [Data("example image".utf8)]
        workspace.issueDraft = habit
        let legacy = try JSONEncoder().encode(workspace)
        let loaded = try JSONDecoder().decode(LinearWorkspace.self, from: legacy)
        precondition(loaded.issueDrafts == [habit])

        var mobile = workspace.newIssue(team: "MOB")
        mobile.title = "Tidy icons"
        precondition(workspace.storeDraft(mobile))
        precondition(workspace.issueDrafts.map(\.id) == [mobile.id, habit.id])
        precondition(workspace.draft(team: "RIDE") == nil)
        precondition(workspace.draft(project: project.id)?.id == habit.id)
        precondition(workspace.draft(team: "MOB")?.id == mobile.id)
        precondition(workspace.draft(team: "MOB", project: project.id) == nil)
        mobile.details = "Check at 2×"
        precondition(workspace.storeDraft(mobile) && workspace.issueDrafts.count == 2)
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        let disk = LinearDisk(url: path.appendingPathComponent("drafts.json"))
        try disk.save(workspace)
        var resumed = try disk.read()!
        precondition(resumed == workspace && resumed.issueDrafts.count == 2)
        let reopened = resumed.draft(team: "HBT")!
        precondition(reopened == habit)
        precondition(resumed.save(reopened))
        let after = resumed
        precondition(!resumed.save(reopened) && !resumed.storeDraft(reopened))
        precondition(after == resumed && resumed.issues.count == count + 1)
        precondition(resumed.issueDrafts.map(\.id) == [mobile.id])
        let created = resumed.issue(habit.id)!
        precondition(created.attachments == habit.attachments && created.code == "HBT-6")
        precondition(created.status == .doing && created.priority == .high)
        precondition(resumed.visible(.project(project.id)).filter { $0.id == habit.id }.count == 1)
        precondition(resumed.visible(.all, filter: .init(query: "HBT-6")).first?.id == habit.id)
        precondition(resumed.inbox.filter { $0.issue == habit.id }.count == 1)
        resumed.discardDraft(mobile.id)
        precondition(resumed.issueDrafts.isEmpty && resumed.issueDraft == nil)
        resumed.archiveIssue(created.id)
        precondition(!resumed.save(created) && resumed.issue(created.id) == nil)
        resumed.restore(created.id)
        precondition(resumed.issue(created.id)?.code == "HBT-6")

        resumed.navigation = [.inbox, .views, .inbox]
        resumed.placeTab(.projects, at: 0)
        precondition(resumed.navigation.prefix(3) == [.projects, .inbox, .views])
        precondition(Set(resumed.navigation) == Set(LinearTab.allCases))
        resumed.placeTab(.teams, at: 1)
        resumed.placeTab(.inbox, at: Int.max)
        precondition(resumed.navigation[1] == .teams && resumed.navigation.last == .inbox)
        try disk.save(resumed)
        let stored = try disk.read()!
        precondition(stored == resumed)
        print("OpenLinear multi-team drafts, migration, duplicate submits, restored IDs and tab order passed")
    }
}
