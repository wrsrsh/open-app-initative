import Foundation

@main
struct DraftSelectionChecks {
    static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let disk = ChatDisk(url: folder.appendingPathComponent("threads.json"))
        let text = "📘 Outline the trip\nUse Kyoto and Zürich"
        var draft = ChatDraft(text: text)
        let selected = (text as NSString).range(of: "Kyoto")
        precondition(draft.remember(selected, in: text))
        precondition(!draft.remember(.init(location: 1, length: 1), in: text))
        precondition(!draft.remember(.init(location: Int.max, length: 99), in: text))
        precondition(!draft.remember(selected, in: "A different prompt"))
        precondition(draft.selection == selected && String(draft.text[draft.selectedText]) == "Kyoto")
        precondition(draft.selectParagraph())
        precondition(String(draft.text[draft.selectedText]) == "Use Kyoto and Zürich")
        var book = ChatLibrary(started: true)
        book.compose()
        let id = book.selected!
        book.change(id) { $0.draft = draft; $0.engine = .brief }
        book.compose()
        let file = ChatAttachment.fieldNotes
        var attachmentOnly = ChatDraft()
        try attachmentOnly.attach(file)
        book.change(book.selected!) { $0.draft = attachmentOnly }
        precondition(book.list(.drafts).count == 2)
        precondition(book.list(.drafts, query: file.name).first?.draft.summary == file.name)
        precondition(book.select(id))
        try disk.write(book)
        var loaded = try disk.read()!
        var restored = loaded.active!
        precondition(restored.engine == .brief && restored.draft == draft)
        restored.draft.quoteSelection()
        precondition(restored.draft.text == "📘 Outline the trip\n> Use Kyoto and Zürich")
        precondition(String(restored.draft.text[restored.draft.selectedText]) == "> Use Kyoto and Zürich")
        precondition(restored.request()?.prompt.text == "📘 Outline the trip\n> Use Kyoto and Zürich")
        precondition(restored.draft.selection == nil)
        loaded.change(id) { $0 = restored }
        precondition(loaded.list(.drafts).count == 1)
        loaded.compose(temporary: true)
        let hidden = loaded.selected!
        loaded.change(hidden) { $0.draft = draft }
        precondition(loaded.list(.drafts).count == 1)
        try disk.write(loaded)
        let final = try disk.read()!
        precondition(!final.threads.contains { $0.id == hidden })
        let older = try JSONDecoder().decode(ChatDraft.self, from: Data(#"{"text":"First draft","files":[]}"#.utf8))
        precondition(older.selection == nil && older.selectedText.lowerBound == older.text.endIndex)
        draft.text = "Changed in another editor"
        precondition(draft.selection == nil)
        print("OpenClaude prompt selection, Unicode, paragraph quotes, legacy drafts, attachments and private filtering passed")
    }
}
