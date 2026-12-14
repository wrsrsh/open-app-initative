import Foundation

@main
struct CaptureChecks {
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
        var library = RoamLibrary(graph: graph)
        precondition(library.create("Private") != nil)
        library.mutate { otherGraph in
            _ = otherGraph.ensure("Book fair")
            precondition(!otherGraph.selectCapture(other))
            precondition(otherGraph.captureDraft.isEmpty && otherGraph.captures.isEmpty)
        }
        precondition(library.graphs.first == graph)
        print("Capture checks passed across year rollover, nesting, double send, drafts, deletion and graph boundaries")
    }
}
