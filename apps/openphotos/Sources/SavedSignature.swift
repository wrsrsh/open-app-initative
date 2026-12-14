import Foundation

/// The reusable drawing retains relative stroke positions only. Its view size
/// and the source photo's metadata do not enter the stored record.
struct SavedSignature: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    private let normalized: [[CGPoint]]

    init?(strokes: [[CGPoint]]) {
        let paths = strokes.map { stroke in
            stroke.filter { $0.x.isFinite && $0.y.isFinite }
        }.filter { $0.count > 1 }
        let all = paths.flatMap { $0 }
        guard let first = all.first else { return nil }
        let bounds = all.reduce(CGRect(origin: first, size: .zero)) {
            $0.union(CGRect(origin: $1, size: .zero))
        }
        let scale = max(bounds.width, bounds.height)
        guard scale > 0 && scale.isFinite else { return nil }
        id = UUID()
        normalized = paths.map { stroke in
            stroke.map { p in
                CGPoint(x: (p.x - bounds.midX) / scale, y: (p.y - bounds.midY) / scale)
            }
        }
    }

    func paths(in area: CGRect) -> [[CGPoint]] {
        guard area.width > 0, area.height > 0 else { return [] }
        let joins = normalized.flatMap { $0 }
        let width = joins.reduce(0.0) { max($0, 2 * abs($1.x)) }
        let height = joins.reduce(0.0) { max($0, 2 * abs($1.y)) }
        let zoom = min(area.width / max(0.001, width), area.height / max(0.001, height))
        return normalized.map { stroke in
            stroke.map { p in
                CGPoint(x: area.midX + p.x * zoom, y: area.midY + p.y * zoom)
            }
        }
    }
}
