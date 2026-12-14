import Foundation

enum GraphTransferError: LocalizedError {
    case invalidData, emptyName, ambiguousPages, repeatedBlocks, invalidIndentation, invalidRecord
    var errorDescription: String? {
        switch self {
        case .invalidData: "Choose a complete JSON export from OpenRoam or paste its full contents."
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
        if case .page(let id) = graph.captureDestination, !pageIDs.contains(id) {
            throw GraphTransferError.invalidRecord
        }
        // Captures may point at a block removed after the capture was made. Limit the
        // history to surviving destinations without changing any valid reference IDs.
        let surviving = Dictionary(uniqueKeysWithValues: graph.pages.map { ($0.id, Set($0.blocks.map(\.id))) })
        graph.captures.removeAll { surviving[$0.page]?.contains($0.block) != true }
        return graph
    }
}

/// Import reviews keep the validated snapshot in memory. A change to the
/// file in Files cannot silently substitute a different graph after review.
struct GraphImportReview: Equatable {
    let graph: NoteGraph
    let title: String
    let pageCount: Int
    let noteCount: Int
    let dayCount: Int
    let referenceCount: Int
    let draftCount: Int
    let trashedCount: Int

    fileprivate init(graph: NoteGraph, title: String) {
        self.graph = graph
        self.title = title
        let pages = graph.available
        pageCount = pages.count
        noteCount = pages.reduce(0) { $0 + $1.blocks.count }
        dayCount = pages.filter { $0.daily != nil }.count
        referenceCount = pages.reduce(0) { total, page in
            total + page.blocks.reduce(0) { $0 + $1.tokens.count }
        }
        draftCount = graph.drafts.values.filter { !$0.isEmpty }.count
        trashedCount = graph.pages.count - pages.count
    }
}

extension RoamLibrary {
    private func copyTitle(_ original: String) -> String {
        let title = original.trimmingCharacters(in: .whitespacesAndNewlines)
        var candidate = title
        var suffix = 1
        let taken = Set(graphs.map { $0.name.lowercased() })
        while taken.contains(candidate.lowercased()) {
            suffix += 1
            candidate = title + " (\(suffix))"
        }
        return candidate
    }

    func reviewCopy(_ data: Data) throws -> GraphImportReview {
        let graph = try GraphTransfer.decode(data)
        return GraphImportReview(graph: graph, title: copyTitle(graph.name))
    }

    /// Graph identifiers belong to the workspace. Keeping page and block IDs
    /// local to each graph preserves internal links without sharing edits.
    @discardableResult
    mutating func importCopy(_ review: GraphImportReview) -> UUID {
        var value = review.graph
        value.name = copyTitle(value.name)
        value.id = UUID()
        value.visited = Date()
        graphs.append(value)
        current = value.id
        return value.id
    }

    @discardableResult
    mutating func importCopy(_ data: Data) throws -> UUID {
        let review = try reviewCopy(data)
        return importCopy(review)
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
