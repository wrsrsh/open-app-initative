import Foundation

@main
struct SetupDraftChecks {
    static func reject(_ operation: () throws -> Void) {
        do {
            try operation()
            preconditionFailure("An invalid or stale setup action was accepted")
        } catch { /* Expected failure, verified by the following read. */ }
    }

    static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = LinearDisk(url: folder.appendingPathComponent("local/workspace.json"))
        let second = LinearDisk(url: folder.appendingPathComponent("other/workspace.json"))
        var draft = WorkspaceSetupDraft(step: .workspace, name: "  Indigo  ", prefix: "p1", personal: "Kai",
                                        region: "European Union", theme: "Dark", teammates: [.mira, .iman],
                                        lesson: .merged, preferences: .init(projects: true, assignments: false))
        var revision: UUID?
        var eligible = 0
        for stage in WorkspaceSetupStage.allCases {
            draft.step = stage
            if [.choice, .demo, .issues].contains(stage) {
                reject { _ = try disk.saveSetup(draft, replacing: revision) }
                precondition(draft.makeWorkspace() == nil)
                continue
            }
            let written = try disk.saveSetup(draft, replacing: revision)
            let reopened = try LinearDisk(url: disk.url).readSetup()
            precondition(reopened == written && written.id != revision)
            precondition(written.step == stage && written.identity.issuePrefix == "P1")
            precondition(written.personal == "Kai" && written.teammates == [.mira, .iman])
            precondition(written.preferences == draft.preferences && written.lesson == .merged)
            precondition(written.region == draft.region && written.theme == draft.theme)
            reject { _ = try disk.saveSetup(draft, replacing: revision) }
            if let revision { reject { try disk.discardSetup(revision) } }
            revision = written.id
            eligible += 1
        }
        precondition(eligible == 8)
        let empty = try disk.read()
        let independent = try second.readSetup()
        precondition(empty == nil && independent == nil)
        let serialized = try String(contentsOf: disk.setupURL, encoding: .utf8)
        for profile in SetupPractice.Identity.allCases {
            precondition(!serialized.contains(profile.address) && !serialized.contains(profile.code))
        }
        precondition(!serialized.contains("@") && !serialized.contains("selection"))
        let review = try disk.readSetup()!
        precondition(review.step == .finish && review.id == revision)
        for (field, value) in [(\WorkspaceSetupDraft.name, "  "), (\.prefix, "too-long"),
                               (\.region, "Unknown"), (\.theme, "Other")] {
            var invalid = review
            invalid[keyPath: field] = value
            precondition(invalid.makeWorkspace() == nil)
            reject { _ = try disk.saveSetup(invalid, replacing: review.id) }
        }
        let preserved = try disk.readSetup()
        precondition(preserved == review)
        var entry = WorkspaceEntry.setup
        let seed = review.makeWorkspace()!
        var invalid = seed
        invalid.teams = []
        reject { _ = try entry.accept(invalid, on: disk) }
        let before = try disk.readSetup()
        precondition(before == review && entry == .setup)
        let accepted = try entry.accept(seed, on: disk)
        let reopened = try LinearDisk(url: disk.url).read()
        precondition(accepted == reopened && reopened?.name == "Indigo" && reopened?.primaryTeam == "P1")
        precondition(reopened?.theme == "Dark" && reopened?.regionalDates == "European Union")
        precondition(reopened?.notifyAssigned == false && reopened?.notifyProjects == true)
        precondition(reopened?.members.count == 3 && reopened?.member(seed.me)?.name == "Kai")
        precondition(reopened?.activeIssues.first { $0.code == "P1-3" }?.status == .done)
        precondition(!FileManager.default.fileExists(atPath: disk.setupURL.path))
        reject { _ = try disk.saveSetup(review, replacing: nil) }
        // Simulate a process exit after publishing the workspace but before cleanup.
        try Data(serialized.utf8).write(to: disk.setupURL)
        let hidden = try disk.readSetup()
        precondition(hidden == nil)

        var automatic = review
        automatic.prefix = ""
        automatic.personal = "   "
        let stored = try second.saveSetup(automatic, replacing: nil)
        let defaultBook = stored.makeWorkspace()!
        precondition(defaultBook.primaryTeam == "IND" && defaultBook.member(defaultBook.me)?.name == "You")
        try second.discardSetup(stored.id)
        let cleared = try second.readSetup()
        precondition(cleared == nil && !FileManager.default.fileExists(atPath: second.url.path))
        let damaged = Data("broken".utf8)
        try damaged.write(to: second.setupURL)
        reject { _ = try second.readSetup() }
        reject { _ = try second.saveSetup(review, replacing: nil) }
        reject { try second.discardSetup(stored.id) }
        var replacement = WorkspaceEntry.setup
        _ = try replacement.accept(defaultBook, on: second)
        let bytes = try Data(contentsOf: second.setupURL)
        precondition(bytes == damaged)
        print("Setup resumed at eight stages with isolated, revision-checked drafts and safe acceptance")
    }
}
