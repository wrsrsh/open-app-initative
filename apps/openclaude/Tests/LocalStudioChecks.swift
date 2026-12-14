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
        let files = [ChatAttachment.fieldNotes, .readingList]
        let sourced = answer("Who will book the studio?", files: files)
        precondition(sourced.references?.count == 1 && sourced.references?.first?.line == 2)
        precondition(sourced.text.contains("Workshop notes.md") && !sourced.text.contains("Reading list.txt"))
        let second = answer("Which term means space between pairs of letters?", files: files)
        precondition(second.text.contains("Kerning") && second.text.contains("Reading list.txt"))
        precondition(!second.text.contains("Workshop notes.md"))
        let absent = answer("Where is the lavender?", files: files)
        precondition(absent.references == nil && absent.text.contains("couldn’t find"))
        var dialogue = ChatThread(draft: .init(text: "Summarize", files: files))
        let question = dialogue.request()!
        let summary = LocalStudio.reply(to: question)
        precondition(summary.references?.count ?? 0 > 0)
        dialogue.receive(question, text: summary.text, state: .ready, references: summary.references)
        dialogue.draft.text = "In the notes, who will book the studio?"
        let next = LocalStudio.reply(to: dialogue.request()!)
        precondition(next.references?.first?.messageID == question.prompt.id)
        precondition(next.text.contains("Maya"))
        let actions = answer("List action items", files: [.fieldNotes])
        precondition(actions.text.contains("Theo") && !actions.text.contains("budget"))
        let csv = "Item,Amount\n\"Books, pens\",120\nInk,40\nFood,80"
        let table = LocalTable(csv)!
        precondition(table.rows[0][0] == "Books, pens" && table.rows.count == 3)
        let analysis = answer("Analyze these numbers:\n" + csv)
        precondition(analysis.text.contains("Total 240") && analysis.text.contains("mean 80"))
        guard let block = ReplyBlock.parse(analysis.text).last, case .table(let data) = block.kind else {
            preconditionFailure("Missing Markdown preview")
        }
        precondition(data.rows == [table.headers] + table.rows)
        precondition(data.columns == [.leading, .trailing])
        let example = "Name | Symbol | Amount\n:--- | :---: | ---:\nA\\|B | \u{60}x|y\u{60} | 42\n\nNext"
        let parts = ReplyBlock.parse(example)
        guard case .table(let symbols) = parts[0].kind else { preconditionFailure() }
        precondition(parts.count == 2 && parts[1].text == "Next")
        precondition(symbols.columns == [.leading, .center, .trailing])
        precondition(symbols.rows.last == ["A|B", "\u{60}x|y\u{60}", "42"])
        precondition(ReplyBlock.parse("A | B\n--- | invalid\n1 | 2").first?.kind == .paragraph)
        precondition(ReplyBlock.parse("~~~txt\n" + example + "\n~~~").first?.kind == .code("txt"))
        let rows = String(repeating: "A|B,25\n", count: 10)
        let sample = answer("Analyze CSV:\nItem,Count\n" + rows)
        precondition(sample.text.contains("first 8 rows") && sample.text.contains("Total 250"))
        guard case .table(let preview) = ReplyBlock.parse(sample.text).last?.kind else { preconditionFailure() }
        precondition(preview.rows.count == 9 && preview.rows[1][0] == "A|B")
        precondition(LocalTable("A,B\n" + String(repeating: "1,2\n", count: 46_000)) == nil)
        let incomplete = answer("Analyze CSV:\nItem,Count\nBad,10\nMissing")
        precondition(incomplete.artifact == nil && incomplete.text.contains("matching columns"))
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
