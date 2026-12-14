import Foundation

enum PictureChecks {
    static func check() {
        let units = MiniUnit.lessons(for: .french)
        var pictures: [[StudyPicture.Mark]] = []
        var marks = 0
        let illustrations = [1, 0, 10, 14, 21, 20, 30, 33, 43, 44, 51, 50]
        for unit in units {
            for (offset, phrase) in unit.phrases.enumerated() {
                let image = StudyPicture(phraseID: phrase.id)
                if offset < 5 {
                    precondition(image.subject == phrase.id)
                    precondition(!pictures.contains(image.marks))
                    pictures.append(image.marks)
                } else {
                    let expected = illustrations[unit.id * 2 + offset - 5]
                    precondition(image.subject == expected)
                    precondition(image.marks == StudyPicture(phraseID: expected).marks)
                }
                marks += verifyDrawing(image)
            }
        }
        precondition(pictures.count == 30)
        print("Checked \(pictures.count) distinct illustrations and \(marks) drawing commands across all 42 prompts")

        var count = 0
        for activity in ExtraMode.allCases {
            let image = StudyPicture(practice: activity)
            precondition(image.subject < 0 && !pictures.contains(image.marks))
            pictures.append(image.marks)
            count += verifyDrawing(image)
        }
        precondition(pictures.count == 35)
        print("Checked five distinct practice illustrations and \(count) drawing commands")
    }

    private static func verifyDrawing(_ image: StudyPicture) -> Int {
        precondition(image.marks.count >= 6)
        for mark in image.marks {
            precondition((0...0xffffff).contains(mark.ink))
            switch mark.shape {
            case .line(let points, let width):
                precondition(points.count > 1 && width > 0 && width < 10)
                points.forEach { verifyBounds($0) }
            case .polygon(let points):
                precondition(points.count > 2)
                points.forEach { verifyBounds($0) }
            default:
                precondition(mark.size.width > 0 && mark.size.height > 0)
                verifyBounds(mark.center)
                let turn = Double.pi * mark.degrees / 180
                for degree in 0..<360 {
                    let a = Double.pi * Double(degree) / 180
                    let x = cos(a) * mark.size.width / 2
                    let y = sin(a) * mark.size.height / 2
                    verifyBounds(CGPoint(x: mark.center.x + x*cos(turn) - y*sin(turn),
                                         y: mark.center.y + x*sin(turn) + y*cos(turn)))
                }
            }
        }
        return image.marks.count
    }

    private static func verifyBounds(_ p: CGPoint) {
        precondition((0...120).contains(p.x) && (0...100).contains(p.y))
    }
}
