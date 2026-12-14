import Foundation

enum GraphTransferError: LocalizedError {
    case invalidData, emptyName, ambiguousPages, repeatedBlocks, invalidIndentation, invalidRecord
    var errorDescription: String? {
        switch self {
        case .invalidData: "Choose a JSON graph exported by OpenRoam."
        case .emptyName: "The graph or a page has no title."
        case .ambiguousPages: "The graph contains duplicate page names or identifiers."
        case .repeatedBlocks: "The graph contains duplicate block identifiers."
        case .invalidIndentation: "A block has no parent at its indentation level."
        case .invalidRecord: "This graph contains invalid page history or capture records."
        }
    }
}

enum GraphTransfer {
    static func data(for graph: NoteGraph) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        return try encoder.encode(graph)
    }

    static func decode(_ data: Data) throws -> NoteGraph {
        guard var graph = try? JSONDecoder().decode(NoteGraph.self, from: data) else {
            throw GraphTransferError.invalidData
        }
        guard !graph.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw GraphTransferError.emptyName
        }
        var pageIDs: Set<UUID> = []
        var blockIDs: Set<String> = []
        var titles: Set<String> = []
        for page in graph.pages {
            let clean = page.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { throw GraphTransferError.emptyName }
            guard pageIDs.insert(page.id).inserted else { throw GraphTransferError.ambiguousPages }
            if page.trashed == nil && !titles.insert(clean.lowercased()).inserted { throw GraphTransferError.ambiguousPages }
            var previous = -1
            for block in page.blocks {
                guard block.level >= 0, block.level <= previous + 1, (0...3).contains(block.heading)
                else { throw GraphTransferError.invalidIndentation }
                guard blockIDs.insert(block.uid).inserted else { throw GraphTransferError.repeatedBlocks }
                previous = block.level
            }
        }
        guard Set(graph.recent).count == graph.recent.count,
              Set(graph.captures.map(\.id)).count == graph.captures.count,
              graph.recent.allSatisfy(pageIDs.contains) else { throw GraphTransferError.invalidRecord }
        // Captures may point at a block removed after the capture was made. Limit the
        // history to surviving destinations without changing any valid reference IDs.
        let surviving = Dictionary(uniqueKeysWithValues: graph.pages.map { ($0.id, Set($0.blocks.map(\.id))) })
        graph.captures.removeAll { surviving[$0.page]?.contains($0.block) != true }
        return graph
    }
}

extension RoamLibrary {
    /// Graph identifiers are workspace-level. Page and block identifiers are local
    /// to the imported graph, so retaining them preserves all internal references.
    @discardableResult
    mutating func importCopy(_ data: Data) throws -> UUID {
        var value = try GraphTransfer.decode(data)
        let title = value.name.trimmingCharacters(in: .whitespacesAndNewlines)
        var candidate = title
        var suffix = 1
        while graphs.contains(where: { $0.name.caseInsensitiveCompare(candidate) == .orderedSame }) {
            suffix += 1
            candidate = title + " (\(suffix))"
        }
        value.name = candidate
        value.id = UUID()
        value.visited = Date()
        graphs.append(value)
        current = value.id
        return value.id
    }
}

extension RoamDisk {
    var backupURL: URL { url.deletingLastPathComponent().appendingPathComponent("Latest Graph.json") }
    func backup(_ graph: NoteGraph) throws {
        let bytes = try GraphTransfer.data(for: graph)
        _ = try GraphTransfer.decode(bytes)
        try FileManager.default.createDirectory(at: backupURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try bytes.write(to: backupURL, options: .atomic)
    }
}
