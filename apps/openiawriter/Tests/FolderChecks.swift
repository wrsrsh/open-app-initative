import Foundation

@main
struct FolderChecks {
    static func main() throws {
        var book = WriterLibrary()
        let root = WriterFolder(name: "Reading")
        let nested = WriterFolder(name: "Maps", parent: root.id)
        let sibling = WriterFolder(name: "Maps")
        precondition(book.saveFolder(root) && book.saveFolder(nested) && book.saveFolder(sibling))
        precondition(!book.saveFolder(.init(name: "  maps   ", parent: root.id)))
        precondition(book.proposedFolderName("Maps", parent: root.id) == "Maps 2")
        precondition(book.proposedFolderName("..", parent: root.id) == nil)
        precondition(book.proposedFolderName("a/b", parent: root.id) == nil)
        var cycle = root
        cycle.parent = nested.id
        precondition(!book.saveFolder(cycle))
        let note = book.add("Garden", text: "Spring flowers", in: root.id)
        let other = book.add("Garden", text: "Autumn", in: nested.id)
        let plan = book.plannedMove(note, to: nested.id)!
        precondition(plan.needsRename && plan.finalName == "Garden 2.md")
        precondition(book.file(note)?.parent == root.id)
        let collision = book.add("Garden 2", in: nested.id)
        precondition(!book.moveDocument(plan))
        let revised = book.plannedMove(note, to: nested.id)!
        var latest = book.file(note)!
        latest.starred = true
        latest.updateText("A late frost")
        book.put(latest)
        precondition(book.moveDocument(revised))
        precondition(book.file(note)?.name == "Garden 3.md")
        precondition(book.file(note)?.text == "A late frost" && book.file(note)?.starred == true)
        precondition(book.file(other)?.text == "Autumn" && book.file(collision)?.text == "")
        precondition(book.plannedMove(note, to: nested.id) == nil)
        precondition(book.plannedMove(note, to: UUID()) == nil)
        book.dissolveFolder(root.id)
        precondition(book.folder(nested.id)?.name == "Maps 2" && book.folder(nested.id)?.parent == nil)
        precondition(book.folderPath(nested.id) == ["Maps 2"] && book.folder(sibling.id)?.name == "Maps")
        let restored = try JSONDecoder().decode(WriterLibrary.self, from: JSONEncoder().encode(book))
        precondition(restored == book && restored.files.count == 3)
        print("Folders passed: nested names, conflicts, move revalidation, favorites and preserving descendants")
    }
}
