import Foundation

@main
struct NavigationChecks {
    static func main() {
        var graph = NoteGraph(name: "Workshop")
        let pageID = graph.ensure("Journal")
        let paper = graph.ensure("Paper")
        var page = graph.page(pageID)!
        let parent = page.append("Research")
        let child = page.append("Ink", after: parent, child: true)
        let grandchild = page.append("Collect swatches", after: child, child: true)
        let leaf = page.append("Try ochre", after: grandchild, child: true)
        let next = page.append("Press", after: parent, child: true)
        let later = page.append("Drafts")
        let item = page.append("Proofs", after: later, child: true)
        precondition(page.ancestors(of: leaf).map(\.id) == [parent, child, grandchild])
        precondition(page.ancestors(of: item).map(\.id) == [later])
        precondition(page.ancestors(of: parent).isEmpty)
        precondition(page.visible(root: child).map(\.id) == [child, grandchild, leaf])
        page.blocks[0].folded = true
        page.blocks[1].folded = true
        page.reveal(grandchild)
        precondition(!page.blocks[0].folded && !page.blocks[1].folded)
        let original = page
        let removed = page.removedBranch(child)!
        let source = page.blocks[2]
        graph.update(paper) { $0.append(source.reference) }
        graph.update(pageID) { $0 = page }
        precondition(graph.resolve(source.uid)?.id == grandchild && !graph.canRestore(removed))
        _ = page.take(child)
        graph.update(pageID) { $0 = page }
        precondition(graph.resolve(source.uid) == nil && graph.canRestore(removed))
        precondition(page.restore(removed) && !page.restore(removed))
        precondition(page.blocks == original.blocks)
        graph.update(pageID) { $0 = page }
        precondition(graph.resolve(source.uid)?.id == grandchild)
        precondition(page.previousSibling(of: grandchild) == nil && page.previousSibling(of: next) == child)
        let reference = page.blocks[page.index(next)!].reference
        graph.update(paper) { $0.append(reference) }
        precondition(graph.mergePrevious(next, on: pageID) == child)
        let merged = graph.page(pageID)!
        precondition(merged.blocks[merged.index(child)!].body == "Ink Press")
        precondition(graph.page(paper)!.blocks.last!.text == merged.blocks[merged.index(child)!].reference)
        precondition(merged.ancestors(of: leaf).map(\.id) == [parent, child, grandchild])
        var atEnd = original
        let record = atEnd.removedBranch(item)!
        _ = atEnd.take(later)
        precondition(atEnd.restore(record) && atEnd.blocks.last?.level == 0)
        print("Outline navigation passed: ancestry, focus, fold, merge, recovery and stable references")
    }
}
