import Foundation

@main
struct ContentBlockChecks {
    static func main() {
        let folder = WriterFolder(name: "Chapters")
        var book = WriterLibrary(folders: [folder])
        let summary = book.add("Outline.md", text: "# Outline\n\n/Chapters/One.md\n\n/Two.txt")
        let one = book.add("One.md", text: "## First\n- [ ] Check 📓\n../Two.txt", in: folder.id)
        let two = book.add("Two.txt", text: "Résumé")
        var value = book.file(two)!
        value.annotate(NSRange(location: 0, length: value.text.utf16.count), as: .reference)
        book.put(value)
        var result = book.assemble(book.file(summary)!)
        precondition(result.problems.isEmpty)
        precondition(result.document.text == "# Outline\n\n## First\n- [ ] Check 📓\nRésumé\n\nRésumé")
        precondition(result.document.sources.count == 2)
        let task = Markdown.blocks(result.document.text).first { $0.kind == .task(false) }!
        let origin = result.origins[task.range.location]!
        precondition(origin.id == one && origin.offset == "## First\n".utf16.count)
        value.text = "/Outline.md\n/Missing.md"
        value.sources = []
        book.put(value)
        result = book.assemble(book.file(summary)!)
        precondition(result.problems.contains("Circular content · Outline.md"))
        precondition(result.problems.contains("Missing content · Missing.md"))
        precondition(book.resolveContent("../../Outside.md", from: folder.id) == nil)
        let fenced = Manuscript(name: "Code.md", text: "~~~\n/Outline.md\n~~~")
        precondition(book.assemble(fenced).document == fenced)
        precondition(result.includedIDs == [one, two])
        let starter = "📗\n/Chapters/On"
        let pending = WriterLibrary.pendingContent(in: starter, caret: NSRange(location: starter.utf16.count, length: 0))
        precondition(pending?.query == "Chapters/On" && pending?.span.location == 3)
        for literal in [" /One", "//One", "https://example.com", "~~~\n/One", "Sentence /One"] {
            let caret = NSRange(location: literal.utf16.count, length: 0)
            precondition(WriterLibrary.pendingContent(in: literal, caret: caret) == nil)
        }

        var library = WriterLibrary(folders: [folder])
        let mainID = library.add("Atlas.md", text: "# Book\n/Chapters/One.md")
        let chapterID = library.add("One.md", text: "## Tide\nAtlas.md", in: folder.id)
        let secondID = library.add("Atlas.md", text: "Low water", in: folder.id)
        let root = library.file(mainID)!
        let chapter = library.file(chapterID)!
        precondition(library.assemble(root).document.text == "# Book\n## Tide\nLow water")
        precondition(library.assemble(root).includedIDs == [chapterID, secondID])
        precondition(library.resolveContent("/Atlas.md", from: folder.id)?.id == mainID)
        precondition(library.resolveContent("Atlas.md", from: folder.id)?.id == secondID)
        var edit = WriterSourceEdit(chapter)
        precondition(edit.changeHeading("Reef 🐚"))
        precondition(edit.appendContent("Absent.md"))
        precondition(edit.appendContent(library.contentPath(root)))
        precondition(!edit.appendContent("https://example.org/Atlas.md"))
        var live = library
        live.put(edit.working)
        let withErrors = live.assemble(root)
        precondition(withErrors.document.text.contains("## Reef 🐚\nLow water"))
        precondition(withErrors.problems == ["Missing content · Absent.md", "Circular content · Atlas.md"])
        precondition(library.file(chapterID) == chapter && library.file(mainID) == root)
        edit.undo()
        live.put(edit.working)
        precondition(live.assemble(root).problems == ["Missing content · Absent.md"])
        edit.undo()
        live.put(edit.working)
        precondition(live.assemble(root).problems.isEmpty)
        precondition(edit.working.text == "## Reef 🐚\nAtlas.md")
        var stale = chapter
        stale.updateText("Changed elsewhere")
        precondition(edit.saved(over: stale) == nil && edit.saved(over: root) == nil)
        var starred = chapter
        starred.starred = true
        let saved = edit.saved(over: starred)!
        precondition(saved.starred && saved.versions.first?.text == chapter.text)
        library.put(saved)
        let recovered = library.assemble(root)
        precondition(recovered.problems.isEmpty && recovered.document.text == "# Book\n## Reef 🐚\nLow water")
        precondition(library.file(mainID) == root)
        precondition(recovered.includedIDs == [chapterID, secondID])
        var reopened = WriterSourceEdit(library.file(chapterID)!)
        precondition(reopened.sessionID != edit.sessionID && !reopened.changed)
        precondition(reopened.working.text == "## Reef 🐚\nAtlas.md")
        precondition(reopened.changeHeading("Discard this edit"))
        precondition(reopened.changed && library.file(chapterID) == saved)
        precondition(library.assemble(root).document == recovered.document)
        print("OpenIAWriter content sources, same-name paths, completion, live updates, cycle recovery and versions passed")
    }
}
