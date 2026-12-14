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
        let imported = try workspace.importCopy(data)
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
        let badInputs = try [Data("{}".utf8), Data("[]".utf8), GraphTransfer.data(for: repeated),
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
        print("OpenRoam graph transfer, reference integrity, duplicate IDs, malformed archive and local backup passed")
    }
}
