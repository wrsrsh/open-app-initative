import Foundation

@main
struct CaptureChecks {
    static func checkDraftHistory(at now: Date) throws {
        var original = NoteGraph(name: "Example")
        let page = original.ensure("Field Notes")
        let target = CaptureDestination.page(page)
        original.setCaptureDraft("First idea", for: .today)
        var sent = original
        precondition(sent.sendCapture("First idea", to: .today, at: now) != nil)
        let undo = GraphHistoryFrame(restoring: original, replacing: sent)
        precondition(undo.applying(to: sent).captureDraft == "First idea")
        let otherGraph = NoteGraph(name: "Separate")
        precondition(undo.applying(to: otherGraph) == otherGraph)
        sent.name = "Renamed"
        sent.setCaptureDraft("Second idea", for: .today)
        precondition(sent.selectCapture(target, carryDraft: false))
        sent.setCaptureDraft("Page note", for: target)
        let restored = undo.applying(to: sent)
        precondition(restored.name == "Renamed" && restored.captureDraft == "Page note")
        precondition(restored.captures.isEmpty && restored.drafts["today"] == "Second idea")
        precondition(restored.savedCaptureDrafts.count == 3)
        let recovered = restored.savedCaptureDrafts.first { $0.title == "Recovered draft" }!
        precondition(recovered.text == "First idea" && recovered.target == nil)
        let redo = GraphHistoryFrame(restoring: sent, replacing: restored)
        let redone = redo.applying(to: restored)
        precondition(redone.captures.count == 1 && redone.drafts == sent.drafts)
        var exchanged = try JSONDecoder().decode(NoteGraph.self, from: JSONEncoder().encode(restored))
        precondition(!exchanged.resumeCapture(recovered.id, recoverToToday: true))
        precondition(!exchanged.exchangeWithToday(target.key))
        precondition(exchanged.exchangeWithToday(recovered.id))
        precondition(exchanged.captureDraft == "First idea" && exchanged.drafts[recovered.id] == "Second idea")
        precondition(redo.applying(to: exchanged).drafts == exchanged.drafts)
        var clean = sent
        clean.setCaptureDraft("", for: target)
        clean.drafts["today"] = nil
        let unsent = undo.applying(to: clean)
        precondition(unsent.captureTarget == target && unsent.drafts["today"] == "First idea")
        let restoreSent = GraphHistoryFrame(restoring: clean, replacing: unsent)
        var edited = unsent
        edited.drafts["today"] = "Revised after undo"
        precondition(restoreSent.applying(to: edited).drafts == edited.drafts)
        var outline = sent
        outline.update(page) { $0.append("New block") }
        let pageUndo = GraphHistoryFrame(restoring: sent, replacing: outline)
        outline.setCaptureDraft("Unrelated note", for: target)
        precondition(pageUndo.applying(to: outline).captureDraft == "Unrelated note")
    }

    static func checkSeparateDrafts(at now: Date) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("RoamDrafts-" + UUID().uuidString)
        let disk = RoamDisk(url: directory.appendingPathComponent("Library.json"))
        defer { try? FileManager.default.removeItem(at: directory) }
        var book = try disk.open(sample: true)
        let field = book.graph.page(named: "Field Notes")!
        let destination = CaptureDestination.page(field.id)
        let journal = "Check the morning tide"
        let research = "Return the field guide"
        book.mutate { graph in
            let removed = graph.ensure("Field Notes in Trash")
            graph.update(removed) { $0.trashed = now }
            precondition(graph.capturePages(matching: "  NOTES field ").map(\.id) == [field.id])
            precondition(graph.capturePages(matching: "missing page").isEmpty)
            precondition(!graph.capturePages(matching: " ").contains { $0.id == removed })
            precondition(!graph.hasDraft(at: destination))
            graph.setCaptureDraft(journal, for: .today)
            precondition(graph.selectCapture(destination, carryDraft: false))
            graph.setCaptureDraft(research, for: destination)
            precondition(graph.hasDraft(at: .today) && graph.hasDraft(at: destination))
            precondition(graph.resumeCapture("today"))
            // A late callback from the previous text field must be ignored.
            graph.setCaptureDraft("", for: destination)
            let original = graph
            precondition(!graph.selectCapture(destination) && graph == original)
            precondition(graph.captureDraft == journal && graph.drafts[destination.key] == research)
            precondition(graph.savedCaptureDrafts.map(\.active) == [true, false])
        }
        try disk.save(book)
        var reopened = try disk.open(sample: false)
        precondition(reopened == book)
        reopened.mutate { graph in
            precondition(graph.captureDraft == journal && graph.captureTarget == .today)
            precondition(graph.sendCapture(journal, to: .today, at: now) != nil)
            precondition(graph.drafts == [destination.key: research])
            precondition(graph.resumeCapture(destination.key))
            precondition(graph.captureDraft == research)
            precondition(graph.sendCapture(research, to: destination, at: now) != nil)
        }
        try disk.save(reopened)
        let saved = try disk.open(sample: false).graph
        let today = saved.page(named: RoamDate.title(now))!
        precondition(saved.drafts.isEmpty && saved.captures.map(\.page) == [field.id, today.id])
        precondition(today.blocks.last?.text == journal && !today.blocks.contains { $0.text == research })
        let notes = saved.page(field.id)!
        precondition(notes.blocks.last?.text == research && !notes.blocks.contains { $0.text == journal })
    }

    static func main() throws {
        let calendar = Calendar.current
        let now = calendar.date(from: .init(year: 2026, month: 12, day: 31, hour: 23, minute: 58))!
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: now)!
        let target = CaptureDestination.day(tomorrow)
        var graph = NoteGraph(name: "Studio")
        let note = "Make a book\n  Pick a binding\n\t\tAsk [[Mira]]\n  Buy paper\n\nGet lunch"
        graph.setCaptureDraft(note, for: .today)
        precondition(graph.selectCapture(target))
        precondition(graph.captureDraft == note && graph.pages.isEmpty && graph.drafts["today"] == nil)
        graph.setCaptureDraft("late typing from the previous page", for: .today)
        precondition(graph.captureDraft == note)
        let archived = try JSONEncoder().encode(graph)
        graph = try JSONDecoder().decode(NoteGraph.self, from: archived)
        precondition(graph.captureTarget == target)
        let anchored = RoamDate.title(tomorrow)
        precondition(graph.captureDayName == anchored)
        precondition(graph.savedCaptureDrafts.first?.title == anchored)
        for zone in ["Pacific/Kiritimati", "America/New_York", "Pacific/Pago_Pago"] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: zone)!
            guard case .day(let local) = graph.captureTarget(in: calendar) else {
                fatalError("A pinned day must remain a pinned day")
            }
            precondition(RoamDate.title(local, calendar: calendar) == anchored)
            precondition(RoamDate.date(named: "February 29th, 2027", calendar: calendar) == nil)
            precondition(RoamDate.date(named: "February 29th, 2028", calendar: calendar) != nil)
            precondition(RoamDate.date(named: "April 12st, 2028", calendar: calendar) == nil)
        }
        var legacy = graph
        legacy.captureDayName = nil
        let decoded = try JSONDecoder().decode(NoteGraph.self, from: JSONEncoder().encode(legacy))
        precondition(decoded.captureTarget == target && decoded.captureDraft == note)
        let first = graph.sendCapture(note, to: target, at: now)
        precondition(first != nil)
        let sent = graph
        precondition(graph.sendCapture(note, to: target, at: now) == nil)
        precondition(sent == graph && graph.captures.count == 1 && graph.captureDraft.isEmpty)
        let page = graph.page(named: RoamDate.title(tomorrow))!
        precondition(page.daily != nil && graph.captures[0].page == page.id)
        precondition(page.blocks.map(\.level) == [0, 1, 2, 3, 2, 1])
        precondition(page.blocks[1].id == first && page.blocks[1].text == "Make a book")
        precondition(page.blocks[0].text.contains(RoamDate.title(now)))
        precondition(graph.backlinks(to: graph.page(named: "Mira")!.id).first?.block.id == page.blocks[3].id)
        graph.setCaptureDraft("  \n\n", for: target)
        precondition(graph.sendCapture(graph.captureDraft, to: target, at: now) == nil)
        graph.setCaptureDraft("", for: target)
        precondition(graph == sent)
        let destination = graph.ensure("Book fair")
        let other = CaptureDestination.page(destination)
        graph.setCaptureDraft("first", for: target)
        graph.drafts[other.key] = "second"
        precondition(!graph.selectCapture(other) && graph.captureDraft == "first")
        precondition(graph.selectCapture(other, carryDraft: false))
        precondition(graph.captureDraft == "second" && graph.drafts[target.key] == "first")
        graph.update(destination) { $0.trashed = now }
        precondition(graph.sendCapture("second", to: other, at: now) == nil)
        precondition(graph.captureDraft == "second")
        let blocked = graph
        precondition(graph.savedCaptureDrafts.count == 2 && graph.savedCaptureDrafts.first?.active == true)
        precondition(!graph.resumeCapture(other.key) && graph == blocked)
        precondition(graph.resumeCapture(other.key, recoverToToday: true))
        precondition(graph.captureTarget == .today && graph.captureDraft == "second")
        precondition(graph.resumeCapture(target.key) && graph.captureDraft == "first")
        graph.drafts[other.key] = "third"
        let protected = graph
        precondition(!graph.resumeCapture(other.key, recoverToToday: true) && graph == protected)
        precondition(!graph.resumeCapture("unknown") && graph == protected)
        precondition(graph.resumeCapture("today") && graph.captureDraft == "second")
        precondition(graph.sendCapture("second", to: .today, at: tomorrow) != nil)
        precondition(graph.resumeCapture(other.key, recoverToToday: true))
        precondition(graph.captureDraft == "third" && graph.savedCaptureDrafts.count == 2)
        precondition(graph.resumeCapture(target.key))
        precondition(graph.captureDraft == "first")
        let roundTrip = try JSONDecoder().decode(NoteGraph.self, from: JSONEncoder().encode(graph))
        precondition(roundTrip.savedCaptureDrafts == graph.savedCaptureDrafts)
        var library = RoamLibrary(graph: graph)
        precondition(library.create("Private") != nil)
        library.mutate { otherGraph in
            _ = otherGraph.ensure("Book fair")
            precondition(!otherGraph.selectCapture(other))
            precondition(otherGraph.captureDraft.isEmpty && otherGraph.captures.isEmpty)
        }
        precondition(library.graphs.first == graph)
        try checkSeparateDrafts(at: now)
        try checkDraftHistory(at: now)
        print("Captures passed across time zones, year rollover, nesting, double send, draft recovery and graph boundaries")
    }
}
