import Foundation

enum ExtraMode: String, Identifiable, CaseIterable {
    case add = "Quick sums", sequence = "Number paths", price = "Pocket change", grid = "Magic squares", music = "Name the note"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .add: "plus.forwardslash.minus"
        case .sequence: "point.topleft.down.to.point.bottomright.curvepath"
        case .price: "banknote"
        case .grid: "squareshape.split.3x3"
        case .music: "music.note"
        }
    }
}

struct Puzzle: Equatable {
    var prompt: String
    var detail: String
    var answer: Int
    var options: [Int]
    var board: [Int] = []
    let hint: String
    let explanation: String

    /// The learner can navigate each row with VoiceOver without inferring
    /// column positions from the order of nine unlabelled text elements.
    var rowDescriptions: [String] {
        guard board.count == 9 else { return [] }
        return (0..<3).map { row in
            let cells = board[(3*row)..<(3*row + 3)].map { $0 == 0 ? "blank" : String($0) }
            return "Row \(row + 1), " + cells.joined(separator: ", ")
        }
    }

    static let notes = ["C", "D", "E", "F", "G", "A", "B"]
    static let frequencies = [261.63, 293.66, 329.63, 349.23, 392.0, 440.0, 493.88]
    static let positions = ["on the short line below the staff", "in the space just below the staff",
                            "on the bottom line", "in the first space", "on the second line",
                            "in the second space", "on the third line"]

    static func make(_ mode: ExtraMode, stage n: Int, seed: Int) -> Puzzle {
        let a = 3 + (seed + n * 5) % 13
        let b = 2 + (seed * 7 + n * 3) % 8
        let prompt: String
        let detail: String
        let answer: Int
        let hint: String
        let explanation: String
        var board: [Int] = []
        switch mode {
        case .add:
            prompt = "Find the total"
            detail = "\(a) + \(b) = ?"
            answer = a + b
            hint = "Start with the larger number. Count forward by the smaller one."
            let first = max(a, b)
            let step = min(a, b)
            let bridge = 10 - first % 10
            if bridge < step {
                explanation = "From \(first), add \(bridge) to reach \(first + bridge). Add the remaining \(step - bridge) to get \(answer)."
            } else {
                explanation = "Start at \(first) and count forward \(step) steps to reach \(answer)."
            }
        case .sequence:
            prompt = "Which number comes next?"
            detail = "\(a), \(a+b), \(a+2*b), …"
            answer = a + 3*b
            hint = "Subtract the first number from the second. Does that step repeat?"
            explanation = "Each step adds \(b). Start at \(a + 2*b) and add \(b) to get \(answer)."
        case .price:
            prompt = "How much change?"
            let price = 5 * (1 + (a + b) % 17)
            detail = "Pay $1 for \(price)¢"
            answer = 100 - price
            hint = "A dollar is 100 cents. Count up from the price to 100."
            explanation = "100¢ minus \(price)¢ leaves \(answer)¢ in change."
        case .grid:
            prompt = "Complete the square"
            detail = "Each row and column adds to 15."
            let squares = [[8,1,6,3,5,7,4,9,2], [4,3,8,9,5,1,2,7,6], [6,7,2,1,5,9,8,3,4], [2,9,4,7,5,3,6,1,8]]
            board = squares[(n + seed) % 4]
            let blank = (a+b*n) % 9
            answer = board[blank]
            board[blank] = 0
            let row = blank / 3
            let visible = board[(row*3)..<(row*3 + 3)].filter { $0 != 0 }
            let sum = visible[0] + visible[1]
            hint = "Add the two numbers in row \(row + 1). How much more makes 15?"
            explanation = "Row \(row + 1) has \(visible[0]) + \(visible[1]) = \(sum). Subtract \(sum) from 15 to get \(answer)."
        case .music:
            prompt = "Name this note"
            detail = "C major · natural notes"
            answer = (seed + n * 3) % notes.count
            hint = "Middle C is on the short line below the staff. Each line or space up is the next letter in C, D, E, F, G, A, B."
            explanation = "\(notes[answer]) sits \(positions[answer]) in the treble clef."
        }
        let options: [Int]
        if mode == .music { options = [answer, (answer+2)%7, (answer+5)%7, (answer+1)%7] }
        else if mode == .grid { options = [answer, answer%9+1, (answer+3)%9+1, (answer+6)%9+1] }
        else if mode == .price { options = [answer, answer%95+5, (answer+5)%95+5, (answer+30)%95+5] }
        else { options = [answer, answer+1, answer-2, answer+4] }
        let offset = (seed + n * 3) % 4
        return Puzzle(prompt: prompt, detail: detail, answer: answer,
                      options: Array(options.dropFirst(offset)) + Array(options.prefix(offset)), board: board,
                      hint: hint, explanation: explanation)
    }
}

struct Drill {
    let mode: ExtraMode
    let seed: Int
    private(set) var progress = 0
    private(set) var selected: Int?
    private(set) var score = 0
    private(set) var done = false
    var puzzle: Puzzle { .make(mode, stage: progress, seed: seed) }

    init(_ mode: ExtraMode, seed: Int = Int.random(in: 0..<200)) {
        self.mode = mode
        self.seed = seed
    }
    mutating func tryAnswer(_ choice: Int) {
        guard !done && selected == nil && puzzle.options.contains(choice) else { return }
        selected = choice
        if choice == puzzle.answer { score += 1 }
    }
    mutating func next() -> Int? {
        guard !done, selected != nil else { return nil }
        if progress == 4 {
            done = true
            return score
        }
        progress += 1
        selected = nil
        return nil
    }
}
