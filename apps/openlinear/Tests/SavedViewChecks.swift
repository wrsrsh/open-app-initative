import Foundation

@main
struct SavedViewChecks {
    static func main() throws {
        var workspace = LinearWorkspace.example()
        let project = workspace.activeProjects.first { $0.code == "P-HBT-1" }!
        let filter = IssueFilter(states: [.doing], project: project.id, assignee: "me")
        let view = SavedIssueView(title: "Habit development", scope: .mine, filter: filter, board: true, grouped: false, pinned: true)
        precondition(workspace.saveView(view))
        var duplicate = view
        duplicate.id = UUID()
        duplicate.title = " habit DEVELOPMENT "
        precondition(!workspace.saveView(duplicate))
        duplicate.title = " "
        precondition(!workspace.saveView(duplicate))
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        let disk = LinearDisk(url: path.appendingPathComponent("sample.json"))
        try disk.save(workspace)
        var restored = try disk.read()!
        let first = restored.savedViews.first!
        precondition(first == view && first.pinned && !first.grouped && first.board)
        precondition(restored.visible(first.scope, filter: first.filter).map(\.code) == ["HBT-1"])
        var issue = restored.visible(first.scope, filter: first.filter)[0]
        issue.status = .review
        restored.save(issue)
        precondition(restored.visible(first.scope, filter: first.filter).isEmpty)
        var updated = first
        updated.title = "Ready for review"
        updated.filter.states = [.review]
        updated.pinned = false
        precondition(restored.saveView(updated) && restored.savedViews == [updated])
        precondition(restored.visible(updated.scope, filter: updated.filter).count == 2)
        restored.removeView(first.id)
        precondition(restored.savedViews.isEmpty && restored.issue(issue.id) != nil)
        var older = LinearWorkspace.example()
        older.viewRecords = nil
        try disk.save(older)
        let imported = try disk.read()!
        precondition(imported.savedViews.isEmpty)
        print("Saved issue views passed: scope, filters, layout, pins, rename, removal and older workspace compatibility")
    }
}
