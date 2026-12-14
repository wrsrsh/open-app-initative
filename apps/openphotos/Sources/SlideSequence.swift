import Foundation

enum SlideSequence {
    /// Reorder visible slides without discarding hidden or recently deleted
    /// entries. Their positions are restored if those photos reappear.
    static func merging(_ visibleSlides: [String], into saved: [String], visible: Set<String>) -> [String] {
        var pending = visibleSlides.makeIterator()
        var merged = [String]()
        for previous in saved {
            if !visible.contains(previous) { merged.append(previous) }
            else if let next = pending.next() { merged.append(next) }
        }
        while let next = pending.next() { merged.append(next) }
        return merged
    }
}
