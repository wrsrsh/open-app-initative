import Foundation

enum BonusChecks {
    static func check() {
        for option in ExtraMode.allCases {
            for seed in 0..<200 {
                var test = Drill(option, seed: seed)
                for stage in 0..<5 {
                    let p = test.puzzle
                    precondition(test.progress == stage && test.next() == nil)
                    precondition(p.options.count == 4 && Set(p.options).count == 4 && p.options.contains(p.answer))
                    if option == .price { precondition(p.options.allSatisfy { (1...95).contains($0) && $0 % 5 == 0 }) }
                    if option == .grid {
                        let board = p.board.map { $0 == 0 ? p.answer : $0 }
                        precondition(Set(board) == Set(1...9))
                        for i in 0..<3 {
                            precondition((0..<3).map { board[3*i + $0] }.reduce(0, +) == 15)
                            precondition((0..<3).map { board[3*$0 + i] }.reduce(0, +) == 15)
                        }
                    }
                    if option == .music { precondition(p.options.allSatisfy { Puzzle.notes.indices.contains($0) && Puzzle.frequencies.indices.contains($0) }) }
                    test.tryAnswer(-1)
                    precondition(test.selected == nil)
                    if stage == 1 { test.tryAnswer(p.options.first { $0 != p.answer }!) }
                    test.tryAnswer(p.answer)
                    test.tryAnswer(p.answer)
                    let receipt = test.next()
                    precondition(receipt == (stage == 4 ? 4 : nil))
                }
                precondition(test.done && test.next() == nil && test.score == 4)
            }
        }
        print("Checked 5,000 math and music prompts with repeated taps, wrong and incomplete answers")
    }
}
