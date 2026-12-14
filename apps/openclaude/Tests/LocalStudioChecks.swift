import Foundation

@main
struct LocalStudioChecks {
    static func main() throws {
        func answer(_ text: String, files: [ChatAttachment] = [], engine: ReplyEngine = .studio) -> LocalAnswer {
            var thread = ChatThread(engine: engine, draft: .init(text: text, files: files))
            return LocalStudio.reply(to: thread.request()!)
        }
        for (input, result) in [("2^3^2",512.0), ("(8+2)*4/2", 20), ("-2^2", -4), ("8 × 25%", 2)] {
            var parser = Arithmetic(input)
            let value = try parser.evaluate()
            precondition(value == result)
        }
        precondition(answer("What is 18% of 450?").text.contains("**81**"))
        precondition(answer("Calculate 9 / 0").text.contains("zero"))
        precondition(answer("Calculate 2 3").text.contains("Check"))
        let notes = answer("Summarize the workshop", files: [.fieldNotes])
        precondition(notes.text.contains("Maya") && notes.artifact?.content == notes.text)
        let cards = answer("Make flashcards", files: [.readingList])
        precondition(cards.text.contains("### Kerning") && cards.text.contains("### Leading"))
        let search = answer("Who will book the studio?", files: [.fieldNotes])
        precondition(search.text.contains("Maya") && !search.text.contains("Theo"))
        let actions = answer("List action items", files: [.fieldNotes])
        precondition(actions.text.contains("Theo") && !actions.text.contains("budget"))
        let csv = "Item,Amount\n\"Books, pens\",120\nInk,40\nFood,80"
        let table = LocalTable(csv)!
        precondition(table.rows[0][0] == "Books, pens" && table.rows.count == 3)
        let analysis = answer("Analyze these numbers:\n" + csv)
        precondition(analysis.text.contains("Total 240") && analysis.text.contains("mean 80"))
        let code = answer("JSON list:\nFirst item\nSecond item")
        let array = try JSONDecoder().decode([String].self, from: Data(code.artifact!.content.utf8))
        precondition(array == ["First item", "Second item"])
        let draft = answer("Draft an email about guest passes:\nPlace an envelope on each desk.")
        precondition(draft.text.contains("guest passes") && draft.text.contains("envelope"))
        let count = answer("Count words:\nUse a real example.")
        precondition(count.text.contains("**Words**  4"))
        let brief = answer("Make a plan for a book club", engine: .brief)
        precondition(brief.text.contains("3. ") && !brief.text.contains("4. "))
        var thread = ChatThread(draft: .init(text: "Summarize", files: [.fieldNotes]))
        let first = thread.request()!
        thread.receive(first, text: notes.text, state: .ready)
        thread.draft.text = "Find action items in the notes"
        let followup = LocalStudio.reply(to: thread.request()!)
        precondition(followup.text.contains("Theo"))
        print("Local tool checks passed: arithmetic, CSV, document Q&A, summaries, action items, cards, JSON and drafting")
    }
}
