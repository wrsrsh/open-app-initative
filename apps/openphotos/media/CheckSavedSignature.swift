import Foundation

@main struct CheckSavedSignature {
    static func main() throws {
        precondition(SavedSignature(strokes: []) == nil)
        precondition(SavedSignature(strokes: [[.zero, .zero]]) == nil)
        precondition(SavedSignature(strokes: [[.zero, CGPoint(x: CGFloat.nan, y: 4)]]) == nil)
        let paths = [[CGPoint(x: 10, y: 30), CGPoint(x: 24, y: 14), CGPoint(x: 48, y: 31)],
                     [CGPoint(x: 20, y: 23), CGPoint(x: 41, y: 23)]]
        let first = SavedSignature(strokes: paths)!
        let shifted = SavedSignature(strokes: paths.map { line in
            line.map { p in CGPoint(x: p.x * 2 + 20, y: p.y * 2 - 9) }
        })!
        let data = try JSONEncoder().encode([first, shifted])
        let decoded = try JSONDecoder().decode([SavedSignature].self, from: data)
        precondition(decoded == [first, shifted])
        precondition(decoded[0].id != decoded[1].id)
        for preview in [CGRect(x: 0, y: 0, width: 190, height: 45),
                        CGRect(x: 40, y: 90, width: 42, height: 150)] {
            let expected = first.paths(in: preview)
            precondition(shifted.paths(in: preview) == expected)
            precondition(expected.map(\.count) == [3, 2])
            precondition(expected.joined().allSatisfy { preview.insetBy(dx: -1e-5, dy: -1e-5).contains($0) })
        }
        precondition(first.paths(in: .zero).isEmpty)
        print("Saved signature checks passed for pen lifts, scaling, persistence and invalid input")
    }
}
