import Foundation

@main
struct ChatLibraryChecks {
    static func main() throws {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        let disk = ChatDisk(url: path)
        var library = ChatLibrary(started: true)
        library.compose()
        var thread = library.active!
        precondition(thread.request() == nil)
        thread.draft.text = "Plan a reading group\nUse a weekly cadence"
        thread.engine = .brief
        try thread.draft.attach(.fieldNotes)
        do { try thread.draft.attach(.fieldNotes); preconditionFailure() } catch ChatError.duplicate {}
        do {
            _ = try ChatAttachment.text(Data(count: ChatAttachment.maximumBytes + 1), name: "Large")
            preconditionFailure()
        } catch ChatError.size {}
        do { _ = try ChatAttachment.text(Data([255, 0]), name: "Binary"); preconditionFailure() }
        catch ChatError.format {}
        let first = thread.request()!
        precondition(first.prompt.files.count == 1 && first.engine == .brief && !thread.draft.canSend)
        precondition(thread.request(retry: true) == nil)
        precondition(thread.receive(first, text: "Some text"))
        thread.stop()
        precondition(!thread.receive(first, text: "Late partial"))
        let second = thread.request(retry: true)!
        precondition(second.answer != first.answer && thread.messages[1].state == .stopped)
        precondition(!thread.receive(first, text: "Late completion", state: .ready))
        precondition(thread.receive(second, text: "Preserved text"))
        library.change(thread.id) { $0 = thread }
        library.compose()
        let other = library.selected!
        library.change(other) {
            $0.draft.text = "Another conversation"
            precondition(!$0.receive(second, text: "Wrong thread"))
        }
        try disk.write(library)
        var restored = try disk.read()!
        precondition(restored.list(query: "weekly cadence").count == 1)
        let resumed = restored.list(query: "weekly cadence")[0]
        precondition(resumed.messages.last?.state == .interrupted && resumed.messages.last?.text == "Preserved text")
        precondition(restored.active?.draft.text == "Another conversation")
        var retried = resumed
        let third = retried.request(retry: true)!
        precondition(third.prompt.id == first.prompt.id && third.history.isEmpty)
        precondition(retried.turns.count == 1 && retried.turns[0].id == first.prompt.id)
        precondition(retried.turns[0].attempts.map(\.state) == [.stopped, .interrupted, .streaming])
        precondition(retried.receive(third, text: "Final answer", state: .ready))
        let latest = retried.turns[0]
        precondition(latest.current.map(\.text) == [first.prompt.text, "Final answer"])
        precondition(latest.attempts[1].text == "Preserved text" && latest.attempts[1].state == .interrupted)
        precondition(!retried.receive(second, text: "Stale", state: .ready))
        retried.draft.text = "Continue the plan"
        let next = retried.request()!
        precondition(next.history == latest.current && retried.turns.count == 2)
        precondition(retried.turns[1].attempts.count == 1 && retried.turns[1].id == next.prompt.id)
        precondition(retried.searchHit("preserved")?.source == .response)
        let legacy = ChatThread(messages: [.init(author: .assistant, text: "Welcome"),
                                           .init(author: .assistant, text: "More information")])
        precondition(legacy.turns.count == 2 && legacy.turns.flatMap(\.current) == legacy.messages)
        precondition(resumed.searchHit("Weekly")?.source == .prompt)
        precondition(resumed.searchHit("weekly")?.before == "Use a ")
        precondition(resumed.searchHit("workshop")?.source == .attachment)
        precondition(resumed.searchHit("studio by Friday") == nil) // Attachment bodies stay out of history.
        precondition(resumed.searchHit("preserved")?.source == .response)
        precondition(restored.active?.searchHit("another")?.source == .draft)
        let dinner = ChatThread(messages: [.init(author: .assistant, text: "**Dinner:** Roast potatoes and green beans.")])
        let demo = ChatLibrary(threads: [dinner]).list(query: "green beans")
        precondition(demo.count == 1)
        let match = demo[0].searchHit("  GREEN BEANS ")!
        precondition(match.source == .response && match.match == "green beans" && match.after == ".")
        var story = ChatThread(title: "Résumé")
        precondition(story.searchHit("resume")?.source == .title)
        let passage = String(repeating: "🏔️", count: 50) + "Étude" + String(repeating: "🌊", count: 55)
        story.messages = [.init(author: .assistant, text: passage)]
        let unicode = story.searchHit("ETUDE")!
        precondition(unicode.before.count == 26 && unicode.after.count == 46)
        precondition(unicode.match == "Étude" && unicode.before.first == "…" && unicode.after.last == "…")
        story.messages[0].artifact = .init(title: "Edited", revisions: ["Old typo", "Corrected passage"])
        precondition(story.searchHit("corrected")?.source == .artifact && story.searchHit("Old typo") == nil)
        story.temporary = true
        precondition(story.searchHit("corrected") == nil)
        restored.move(resumed.id, to: "Print")
        restored.move(other, to: "print")
        precondition(restored.projects == ["Print"] && restored.list(project: "Print").count == 2)
        restored.change(resumed.id) { $0.starred = true }
        precondition(restored.list(.starred).count == 1)
        restored.archive(resumed.id)
        precondition(restored.list(.starred).isEmpty && restored.list(.archived).count == 1)
        restored.compose(temporary: true)
        let privateID = restored.selected!
        restored.change(privateID) { $0.draft.text = "Do not persist this" }
        try disk.write(restored)
        let json = try String(contentsOf: path, encoding: .utf8)
        precondition(!json.contains("Do not persist this") && !json.contains(privateID.uuidString))
        restored.delete(resumed.id)
        try disk.write(restored)
        var final = try disk.read()!
        precondition(!final.select(resumed.id))
        precondition(final.list(query: "weekly cadence").isEmpty && final.list(.archived).isEmpty)
        precondition(final.list().first?.id == other)
        var artifact = ChatArtifact(title: "Draft", revisions: ["Version one"])
        artifact.revise("Version two")
        artifact.revise("Version two")
        artifact.revise("")
        precondition(artifact.revisions == ["Version one", "Version two"])
        print("Chat library checks passed: isolated streams, recovery, privacy, search, attachments, history and versions")
    }
}
