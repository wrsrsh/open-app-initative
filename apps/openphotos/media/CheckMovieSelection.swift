/// Run with the same MovieSelection.swift that the editor uses, on either Swift toolchain.
@main
struct CheckMovieSelection {
    static func main() {
        var cut = MovieSelection(duration: 12)
        precondition(cut.isOriginal)
        cut.moveStart(to: 2.5)
        cut.moveEnd(to: 9.5)
        precondition(!cut.isOriginal && cut.length == 7)
        precondition(cut.sourcePosition(fraction: 0.5) == 6)
        precondition(cut.sourcePosition(fraction: -2) == 2.5)
        precondition(cut.sourcePosition(fraction: 2) == 9.5)
        precondition(cut.playPosition(from: 9.49) == 2.5)
        precondition(cut.playPosition(from: 6.5) == 6.5)
        precondition(cut.playPosition(from: .nan) == 2.5)
        let restored = MovieSelection(duration: 12, start: cut.start, end: cut.end)
        precondition(restored == cut)
        cut.moveStart(to: .nan)
        cut.moveEnd(to: .infinity)
        precondition(restored == cut)
        precondition(MovieSelection(duration: 12, start: 10, end: 5).isOriginal)
        precondition(MovieSelection(duration: 12, start: 5, end: .nan).isOriginal)
        precondition(MovieSelection(duration: .infinity).length == 0)

        var adjustments = 0
        for length in [0, 0.033, 0.15, 0.5, 1.0, 12, 3600, 10800] {
            for a in -5...25 {
                for b in -5...25 {
                    var selected = MovieSelection(duration: length)
                    selected.moveStart(to: length * Double(a) / 20)
                    selected.moveEnd(to: length * Double(b) / 20)
                    selected.moveStart(to: length * Double(a + 1) / 20)
                    precondition(selected.start >= 0 && selected.end <= length)
                    precondition(selected.length + 0.000001 >= selected.minimum)
                    precondition(selected == MovieSelection(duration: length, start: selected.start, end: selected.end))
                    adjustments += 1
                }
            }
        }
        print("Movie timeline verified across \(adjustments) boundary combinations")
    }
}
