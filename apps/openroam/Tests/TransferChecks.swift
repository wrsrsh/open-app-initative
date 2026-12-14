import Foundation

@main
struct TransferChecks {
    static func main() throws {
        var example = NoteGraph.example()
        let day = Date()
        let page = example.ensure(RoamDate.title(day), date: day)
        let ref = example.page(named: "Field Notes")!.blocks[0].reference
        _ = example.capture("My note \(ref)\nLink to [[Reading Group]]", into: page, at: day)
        var workspace = RoamLibrary(graph: example)
        let data = try GraphTransfer.data(for: example)
        let result = try GraphTransfer.decode(data)
        precondition(result == example)
        let preview = try workspace.reviewCopy(data)
        precondition(preview.title == "Serena_Cearra (2)" && preview.graph == example)
        precondition(preview.pageCount == example.available.count && preview.dayCount == 1)
        precondition(preview.noteCount == 9 && preview.referenceCount >= 5)
        precondition(workspace.graphs == [example] && workspace.current == example.id)
        let imported = workspace.importCopy(preview)
        precondition(imported != example.id && workspace.graph.name == "Serena_Cearra (2)")
        precondition(workspace.graph.pages == example.pages && workspace.graph.captures == example.captures)
        precondition(workspace.graph.backlinks(to: example.page(named: "Field Notes")!.id).count == 2)
        workspace.mutate { graph in graph.update(page) { $0.blocks.removeAll() } }
        precondition(workspace.graphs.first?.page(page)?.blocks.count == 3)
        let before = workspace
        var repeated = example
        repeated.pages.append(repeated.pages[0])
        var twins = example
        twins.pages[1].blocks.append(twins.pages[0].blocks[0])
        var orphan = example
        orphan.pages[0].blocks[0].level = 1
        var missingPage = example
        missingPage.captureDestination = .page(UUID())
        let badInputs = try [Data("{}".utf8), Data("[]".utf8), GraphTransfer.data(for: repeated),
                             GraphTransfer.data(for: missingPage),
                             GraphTransfer.data(for: twins), GraphTransfer.data(for: orphan)]
        for bytes in badInputs {
            do {
                try workspace.importCopy(bytes)
                fatalError("Invalid archive accepted")
            } catch is GraphTransferError { }
            precondition(workspace == before)
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let disk = RoamDisk(url: dir.appendingPathComponent("graphs.json"))
        try disk.save(workspace)
        try disk.backup(example)
        let loaded = try GraphTransfer.decode(Data(contentsOf: disk.backupURL))
        precondition(loaded == example)
        let original = try Data(contentsOf: disk.url)
        let file = dir.appendingPathComponent("Field Notes.json")
        try data.write(to: file, options: .atomic)
        let checked = try workspace.reviewCopy(Data(contentsOf: file))
        try data.prefix(data.count / 2).write(to: file, options: .atomic)
        do {
            _ = try workspace.reviewCopy(Data(contentsOf: file))
            fatalError("Truncated JSON file was accepted")
        } catch GraphTransferError.invalidData { }
        let retained = try Data(contentsOf: disk.url)
        precondition(workspace == before && retained == original)
        precondition(checked.title == "Serena_Cearra (3)")
        let newID = workspace.importCopy(checked)
        precondition(workspace.graph.id == newID && workspace.graph.pages == example.pages)
        precondition(workspace.graph.captures == example.captures)
        workspace.importCopy(checked)
        precondition(workspace.graph.name == "Serena_Cearra (4)")
        try disk.save(workspace)
        let reopened = try disk.open(sample: false)
        precondition(reopened == workspace && reopened.graphs[0] == example)
        print("OpenRoam transfer, preview, identity, malformed files and backup recovery passed")
    }
}
