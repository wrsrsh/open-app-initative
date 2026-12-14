import Foundation

@main
struct OutlineEditingChecks {
    static func main() throws {
        var page = OutlinePage(title: "Field trip")
        let title = "Sketches 🎨 and notes"
        let root = page.append(title)
        let first = page.append("Pencil", after: root, child: true)
        let second = page.append("Ink", after: first)
        let extra = page.append("Fountain pen", after: second, child: true)
        let end = page.append("Packing list", after: root)
        page.blocks[0].folded = true
        let cursor = title.firstIndex(of: "🎨")!
        let selection = OutlineSelection(title, range: cursor..<cursor)
        let suffix = page.splitBlock(root, text: selection.split)!
        precondition(page.blocks.map(\.id) == [root, first, second, extra, suffix, end])
        precondition(page.visible().map(\.text) == ["Sketches ", "🎨 and notes", "Packing list"])
        precondition(page.blocks.map(\.level) == [0,1,1,2,0,0])
        precondition(!page.moveSibling(root, down: false))
        precondition(!page.moveSibling(end, down: true))
        precondition(!page.moveSibling(extra, down: false))
        precondition(page.moveSibling(root, down: true))
        precondition(page.visible().map(\.id) == [suffix, root, end])
        precondition(page.blocks.map(\.id) == [suffix, root, first, second, extra, end])
        precondition(page.moveSibling(root, down: false))
        precondition(page.moveSibling(second, down: false))
        precondition(page.blocks.map(\.id) == [root, second, extra, first, suffix, end])
        precondition(page.moveSibling(first, down: false))
        precondition(page.mergePrevious(suffix) == root)
        precondition(page.blocks[0].text == title)
        precondition(page.ancestors(of: extra).map(\.id) == [root, second])
        let undoPoint = page
        precondition(page.splitBlock(root, text: "No newline") == nil && page == undoPoint)
        precondition(page.splitBlock(UUID(), text: "A\nB") == nil && page == undoPoint)
        let pasted = page.splitBlock(root, text: "Sources\r\nA\n\nB\r", child: true)
        precondition(page.blocks.map(\.text) == ["Sources", "Pencil", "Ink", "Fountain pen", "A", "", "B", "", "Packing list"])
        precondition(page.blocks.map(\.level) == [0,1,1,2,1,1,1,1,0])
        precondition(page.blocks[7].id == pasted && !page.blocks[0].folded)
        let line = "🏔️ See [[Ske at dawn"
        let i = line.range(of: " at dawn")!.lowerBound
        let caret = OutlineSelection(line, range: i..<i)
        let updated = caret.inserting("[[Sketches]]", replacing: "[[")!
        precondition(updated.text == "🏔️ See [[Sketches]] at dawn")
        precondition(updated.text[updated.caret...] == " at dawn")
        precondition(caret.inserting("Unknown", replacing: "/") == nil)
        let phrase = "Family 👩‍👧‍👦 on the trail"
        let selected = OutlineSelection(phrase, range: phrase.range(of: "👩‍👧‍👦"))
        precondition(selected.inserting("trip")?.text == "Family trip on the trail")
        precondition(selected.split == "Family \n on the trail")
        precondition(OutlineSelection("").split == "\n")
        let check = try JSONDecoder().decode(OutlinePage.self, from: JSONEncoder().encode(page))
        precondition(check == page)
        print("Caret-aware splits, Unicode, multiline paste, sibling moves, subtree identity, merges and inline completions passed")
    }
}
