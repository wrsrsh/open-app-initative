import Foundation

enum TeachingChecks {
    static func run() throws {
        var details = Set<String>()
        var words = 0, prompted = 0
        for language in StudyLanguage.allCases {
            for lesson in MiniUnit.lessons(for: language) {
                let all = lesson.phrases
                for phrase in all {
                    let note = LessonNote(language: language, phraseID: phrase.id)!
                    precondition(note.sentence.id / 10 == lesson.id && note.sentence.id % 10 >= 5)
                    precondition(!note.detail.isEmpty)
                    if phrase.id % 10 >= 5 {
                        precondition(phrase.id == note.sentence.id)
                        precondition(details.insert(note.detail).inserted)
                    }
                    let letters = SpellingPad(phrase, language: language)
                    precondition(Set(letters.letters).count == letters.letters.count)
                    precondition(letters.letters == SpellingPad(phrase, language: language).letters)
                    precondition(phrase.display.allSatisfy { letters.letters.contains(String($0)) })
                    if language == .japanese { precondition(!phrase.display.contains(" ")) }
                    for text in ["", "?", phrase.display, "unexpected ✧", "  ", all.last!.display] {
                        let expected = phrase.kind == .translate ? phrase.english : phrase.display
                        let note = AnswerNote.make(language: language, phrase: phrase, input: text,
                                                   kind: phrase.kind, correct: language.grade(text, expected: expected))
                        precondition(!note.message.isEmpty)
                        prompted += 1
                    }
                    if phrase.id % 10 < 5 {
                        let other = all[(phrase.id + 1) % 5]
                        let explanation = AnswerNote.make(language: language, phrase: phrase, input: other.local,
                                                          kind: .picture, correct: false)
                        precondition(explanation.focus == .meaning && explanation.message.contains(other.english))
                        continue
                    }
                    var student = Learner()
                    student.switchTo(language)
                    student.track.attempt = Round(mode: .review, unit: lesson.id, queue: [phrase.id])
                    for token in phrase.tiles {
                        let i = student.bank.indices.first { student.bank[$0] == token && !student.round!.tiles.contains($0) }!
                        student.toggleTile(i)
                    }
                    let original = student.round!
                    for (position, id) in original.tiles.enumerated() {
                        for direction in [-1, 1] {
                            let moved = student.moveWord(id, by: direction, in: original.id, at: 0)
                            precondition(moved == original.tiles.indices.contains(position+direction))
                            if moved {
                                precondition(student.round!.tiles[position+direction] == id)
                                let ordered = student.round!.tiles.map { student.bank[$0] }
                                precondition(student.round!.selection == ordered.joined(separator: " "))
                                precondition(student.moveWord(id, by: -direction, in: original.id, at: 0))
                                words += 1
                            }
                            precondition(student.round == original)
                        }
                    }
                    precondition(!student.clearWords(in: UUID(), at: 0))
                    precondition(!student.clearWords(in: original.id, at: 1))
                    precondition(student.clearWords(in: original.id, at: 0))
                    precondition(!student.canCheck && student.round?.selection == "")
                    student.track.attempt = original
                    precondition(student.check() == true)
                    precondition(!student.moveWord(original.tiles[0], by: 1, in: original.id, at: 0))
                    precondition(!student.clearWords(in: original.id, at: 0))
                }
            }
        }
        precondition(details.count == 84 && LessonNote(language: .french, phraseID: -1) == nil)
        precondition(!StudyLanguage.spanish.grade("ano", expected: "año"))
        precondition(StudyLanguage.spanish.grade("¡CAFE!", expected: "café"))
        precondition(StudyLanguage.vietnamese.grade("ca\u{301}", expected: "cá"))
        let coffee = MiniUnit.lessons(for: .french)[0].phrases[0]
        let fish = MiniUnit.lessons(for: .vietnamese)[2].phrases[2]
        precondition(AnswerNote.make(language: .french, phrase: coffee, input: "Cafe!", kind: .write,
                                     correct: true).focus == .accent)
        precondition(AnswerNote.make(language: .vietnamese, phrase: fish, input: "ca", kind: .write,
                                     correct: false).focus == .accent)
        var a = Learner()
        a.language = .french
        a.track.attempt = Round(mode: .review, unit: 0, queue: [0])
        a.answer("pain")
        precondition(a.check() == false && !a.round!.retry)
        precondition(a.advance() && a.round!.retry)
        let saved = try CourseChecks.copy(a)
        precondition(saved.round!.retry && !saved.canCheck)
        print("Verified \(details.count) example notes, \(prompted) feedback cases and \(words) reversible tile moves")
    }
}
