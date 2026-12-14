import Foundation

enum FinchChecks {
    static func run() {
        let birds = FinchPortrait.studies
        precondition(birds.count == 4)
        var tips = Set<Double>()
        var marks = 0
        var points = 0
        func validate(_ x: Double, _ y: Double) {
            precondition((-72...480).contains(x) && (-72...370).contains(y))
            points += 1
        }
        for bird in birds {
            guard case let .move(x, _) = bird.bill.first else { preconditionFailure("Missing tip") }
            tips.insert(x)
            precondition(bird.marks.count >= 50)
            precondition(bird.marks.filter { $0.mask == .plumage }.count >= 24)
            precondition(bird.marks.filter { $0.mask == .beak }.count >= 8)
            for mark in bird.marks {
                precondition(!mark.path.isEmpty && !mark.colors.isEmpty)
                precondition(mark.colors.allSatisfy { (0...0xffffff).contains($0) })
                precondition(mark.width.isFinite && mark.width >= 0 && (0...1).contains(mark.opacity))
                if mark.colors.count > 1 { precondition(mark.start != mark.end) }
                for part in mark.path {
                    switch part {
                    case let .move(x, y), let .line(x, y): validate(x, y)
                    case let .curve(a, b, c, d, e, f):
                        validate(a, b)
                        validate(c, d)
                        validate(e, f)
                    case .close: break
                    }
                }
                marks += 1
            }
        }
        precondition(tips.count == 4 && points > 65_000)
        print("Checked \(points) drawing points and \(marks) washes and pen passes on four field profiles")
    }
}
