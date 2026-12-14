import Foundation

@main
struct LinearChecks {
    static func main() throws {
        let now = Date()
        var workspace = LinearWorkspace.example(now: now)
        let sample = workspace.activeIssues.first { $0.code == "HBT-1" }!
        var project = workspace.project(sample.project)!
        let old = workspace.progress(project.id)
        precondition(old.total == 5 && old.completed == 1)
        precondition(workspace.visible(.mine).first?.priority == .urgent)
        precondition(workspace.visible(.triage).count == 1)
        precondition(workspace.visible(.children(sample.id)).count == 1)
        precondition(workspace.visible(.all, filter: IssueFilter(query: "three fields")).first?.id == sample.id)
        precondition(workspace.visible(.project(project.id), filter: .init(states: [.backlog])).count == 1)
        var changed = sample
        changed.status = .done
        changed.priority = .urgent
        precondition(workspace.save(changed))
        precondition(workspace.progress(project.id).completed == old.completed + 1)
        precondition(workspace.issue(changed.id)!.activity.count == sample.activity.count + 2)
        var cycle = workspace.issue(changed.id)!
        cycle.parent = workspace.visible(.children(sample.id)).first?.id
        precondition(!workspace.save(cycle))
        project.milestones = []
        precondition(workspace.save(project))
        precondition(workspace.issue(sample.id)?.milestone == nil)
        let inboxCount = workspace.inbox.count
        workspace.comment(on: sample.id, text: "A local reply")
        precondition(workspace.inbox.count == inboxCount)
        workspace.comment(on: sample.id, text: "A sample reply", author: "mira")
        precondition(workspace.inbox.count == inboxCount + 1)
        let entry = workspace.inbox[0]
        workspace.updateInbox(entry.id) { $0.snoozed = now.addingTimeInterval(3600) }
        precondition(!workspace.notifications(at: now).contains { $0.id == entry.id })
        precondition(workspace.notifications(at: now, snoozed: true).count == 1)
        precondition(workspace.notifications(at: now.addingTimeInterval(3601)).contains { $0.id == entry.id })
        workspace.archiveIssue(sample.id)
        precondition(workspace.issue(sample.id) == nil)
        precondition(workspace.visible(.children(sample.id)).isEmpty)
        workspace.restore(sample.id)
        precondition(workspace.issue(sample.id) != nil)
        workspace.archiveProject(project.id)
        precondition(workspace.project(project.id) == nil)
        workspace.restore(project.id)
        precondition(workspace.project(project.id) != nil)
        precondition(workspace.addTeam("Writers", prefix: "wr-it"))
        precondition(!workspace.addTeam("Other", prefix: "WRIT"))
        var moved = workspace.issue(sample.id)!
        moved.team = "WRIT"
        precondition(workspace.save(moved))
        precondition(workspace.issue(sample.id)?.code == "WRIT-1")
        var draft = workspace.newIssue(team: "WRIT")
        precondition(!workspace.save(draft))
        draft.title = "Write the overview"
        precondition(workspace.save(draft))
        precondition(workspace.issue(draft.id)?.code == "WRIT-2")
        var invalid = project
        invalid.start = now
        invalid.target = now.addingTimeInterval(-86400)
        precondition(!workspace.save(invalid))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = LinearDisk(url: folder.appendingPathComponent("workspace.json"))
        try disk.save(workspace)
        let loaded = try disk.read()
        precondition(workspace == loaded)
        print("OpenLinear workspace, IDs, filters, hierarchy, milestones, inbox, storage checks passed")
    }
}
