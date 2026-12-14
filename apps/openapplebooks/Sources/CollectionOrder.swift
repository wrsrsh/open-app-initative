import Foundation

/// The shelf stores the complete order, including temporarily hidden titles.
/// Reordering replaces only slots that are currently visible.
enum CollectionOrder {
    static func moving(_ id: String, to target: Int, visible: [String], all: [String]) -> [String] {
        let movable = Set(visible)
        guard movable.count == visible.count, Set(all).count == all.count,
              all.filter({ movable.contains($0) }) == visible,
              let origin = visible.firstIndex(of: id), visible.indices.contains(target),
              origin != target else { return all }
        var result = visible
        result.remove(at: origin)
        result.insert(id, at: target)
        var remaining = result.makeIterator()
        return all.map { element in
            movable.contains(element) ? remaining.next() ?? element : element
        }
    }
}
