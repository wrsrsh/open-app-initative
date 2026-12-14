import Foundation

enum BonusChecks {
    private static func restored(_ learner: Learner) -> Learner {
        do {
            let data = try JSONEncoder().encode(learner)
            return try JSONDecoder().decode(Learner.self, from: data)
        } catch { preconditionFailure("A practice record failed to round-trip: \(error)") }
    }

    private static func checkScores() {
        for mode in ExtraMode.allCases {
            var learner = Learner()
            let name = mode.rawValue
            let date = Date(timeIntervalSince1970: 1_700_000_000)
            precondition(learner.activityScores[name] == nil)
            learner.completeActivity(name, correct: -1, date: date)
            learner.completeActivity(name, correct: 6, date: date)
            precondition(learner.activityScores[name] == nil)

            var drill = Drill(mode, seed: 0)
            for i in 0..<5 {
                let prompt = drill.puzzle
                drill.tryAnswer(prompt.options.first { $0 != prompt.answer }!)
                let score = drill.next()
                if i < 4 {
                    precondition(score == nil && learner.activityScores[name] == nil)
                } else {
                    precondition(score == 0 && drill.done)
                    learner.completeActivity(name, correct: score!, date: date)
                }
            }
            learner = restored(learner)
            precondition(learner.activityScores[name] == 0)
            precondition(learner.bonusPoints == 0 && learner.score == 0 && learner.activeDays.isEmpty)
            learner.completeActivity(name, correct: 4, date: date)
            learner = restored(learner)
            precondition(learner.activityScores[name] == 4)
            precondition(learner.bonusPoints == 4 && learner.activeDays.count == 1)
            let nextDay = date.addingTimeInterval(86_400)
            learner.completeActivity(name, correct: 0, date: nextDay)
            precondition(learner.activityScores[name] == 4)
            precondition(learner.bonusPoints == 4 && learner.activeDays.count == 1)
            learner.completeActivity(name, correct: 2, date: nextDay)
            precondition(learner.activityScores[name] == 4)
            precondition(learner.bonusPoints == 6 && learner.activeDays.count == 2)
        }
        print("Verified cancellation, zero scores, first improvements and retained bests in all five activities")
    }

    static func check() {
        checkScores()
        for option in ExtraMode.allCases {
            for seed in 0..<200 {
                var test = Drill(option, seed: seed)
                for stage in 0..<5 {
                    let p = test.puzzle
                    precondition(test.progress == stage && test.next() == nil)
                    precondition(p.options.count == 4 && Set(p.options).count == 4 && p.options.contains(p.answer))
                    precondition(!p.hint.isEmpty && !p.explanation.isEmpty && p.hint != p.explanation)
                    if option == .music {
                        let expected = (seed + stage * 3) % 7
                        precondition(p.answer == expected)
                        precondition(p.explanation.hasPrefix(Puzzle.notes[expected] + " "))
                        precondition(p.explanation.contains(Puzzle.positions[expected]))
                    } else {
                        precondition(p.explanation.contains(String(p.answer)))
                    }
                    if option != .grid { precondition(p.rowDescriptions.isEmpty) }
                    let a = 3 + (seed + stage * 5) % 13
                    let b = 2 + (seed * 7 + stage * 3) % 8
                    switch option {
                    case .add:
                        precondition(p.answer == a + b)
                        precondition(p.explanation.hasSuffix(" \(a + b)."))
                    case .sequence:
                        precondition(p.answer == a + 3 * b)
                        precondition(p.explanation.contains("adds \(b)"))
                    case .price:
                        let cost = 5 * (1 + (a+b) % 17)
                        precondition(p.answer + cost == 100)
                        precondition(p.explanation.contains("minus \(cost)¢"))
                    case .grid:
                        let row = p.board.firstIndex(of: 0)! / 3
                        precondition(p.rowDescriptions.count == 3)
                        precondition(p.rowDescriptions.filter { $0.contains("blank") }.count == 1)
                        precondition(p.rowDescriptions[row].contains("blank"))
                        precondition(p.hint.contains("row \(row + 1)"))
                        precondition(p.explanation.contains("Subtract \(15 - p.answer) from 15"))
                    case .music: break
                    }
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
        print("Checked 5,000 practice hints, worked answers, accessible grids, repeated taps and incomplete activities")
    }
}
