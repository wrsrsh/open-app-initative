import Foundation

enum ContentChecks {
    static func check() {
        let locales = StudyLanguage.allCases
        for language in locales {
            let chapters = MiniUnit.lessons(for: language)
            precondition(chapters.count == 6)
            let all = chapters.flatMap(\.phrases)
            precondition(Set(all.map(\.id)).count == 42)
            for c in chapters {
                precondition(c.phrases.count == 7)
                precondition(Set(c.phrases.prefix(5).map(\.local)).count == 5)
                for phrase in c.phrases {
                    precondition(!phrase.symbol.isEmpty && !phrase.english.isEmpty && !phrase.display.isEmpty)
                    precondition(language.grade(phrase.display, expected: phrase.local))
                    precondition(!language.grade("   ", expected: phrase.display))
                    if phrase.id % 10 >= 5 { precondition(phrase.tiles.count > 1) }
                }
            }
        }
        precondition(StudyLanguage.french.grade(" Cafe! ", expected: "café"))
        precondition(!StudyLanguage.french.grade("caff", expected: "café"))
        precondition(!StudyLanguage.vietnamese.grade("ca", expected: "cá"))
        precondition(!StudyLanguage.german.grade("schon", expected: "schön"))
        print("Checked 294 original prompts, token groups and localized matching")
    }
}
