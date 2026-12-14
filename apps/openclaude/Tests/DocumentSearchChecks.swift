import Foundation

@main enum DocumentSearchChecks {
    static func main() throws {
        func file(_ name: String, _ body: String) throws -> ChatAttachment {
            try ChatAttachment.text(Data(body.utf8), name: name)
        }
        let accent = try file("Second.txt", "🎨\r\n\r\nThe café budget is $45.\r\nWorkshops are open.")
        let all = [ChatAttachment.fieldNotes, .readingList, accent]
        var thread = ChatThread(draft: ChatDraft(text: "Who will book the studio?", files: all))
        let request = thread.request()!
        let found = DocumentSearch.lookup(request.prompt.text, in: request.prompt, limit: 4)
        precondition(found.count == 1 && found[0].fileName == "Workshop notes.md")
        precondition(found[0].reference.line == 2 && found[0].quote.contains("Maya"))
        precondition(DocumentSearch.lookup("book", in: request.prompt, limit: 5).count == 1)
        let accented = DocumentSearch.lookup("Where is the cafe?", in: request.prompt, limit: 2)
        precondition(accented.count == 1 && accented[0].reference.line == 3)
        precondition(accented[0].quote == "The café budget is $45.")
        precondition(DocumentSearch.lookup("Find “the café budget”", in: request.prompt, limit: 1).first?.quote == accented[0].quote)
        precondition(DocumentSearch.lookup("budget", in: request.prompt, limit: 4).count == 2)
        precondition(DocumentSearch.lookup("Does it mention lavender?", in: request.prompt, limit: 3).isEmpty)
        precondition(DocumentSearch.lookup("Does it mention lavender?", in: request.prompt, limit: 0).isEmpty)
        let reference = found[0].reference
        precondition(thread.receive(request, text: found[0].quote, state: .ready, references: [reference]))
        let data = try JSONEncoder().encode(thread)
        let decoded = try JSONDecoder().decode(ChatThread.self, from: data)
        let restored = decoded.messages.last!.references!.first!
        precondition(restored == reference)
        precondition(restored.excerpt(in: decoded.attachment(for: restored)!) == found[0].quote)
        precondition(restored.excerpt(in: accent) == nil && ChatThread().attachment(for: restored) == nil)
        var other = ChatThread(draft: .init(text: "study", files: all))
        _ = other.request()
        precondition(other.attachment(for: restored) == nil)
        let invalid = ChatReference(messageID: reference.messageID, fileID: reference.fileID, line: 1,
                                    location: Int.max, length: Int.max)
        precondition(thread.attachment(for: invalid) == nil)
        let long = try file("Long.txt", String(repeating: "🌍 word ", count: 12000) + "vermilion 🌞")
        let huge = ChatMessage(author: .user, text: "Find vermilion", files: [long])
        let tail = DocumentSearch.lookup(huge.text, in: huge, limit: 1).first!
        precondition(tail.quote.contains("vermilion"))
        precondition(tail.reference.excerpt(in: long) == tail.quote)
        print("Exact file, Unicode line, quoted phrase, missing term, late match and conversation isolation checks passed.")
    }
}
