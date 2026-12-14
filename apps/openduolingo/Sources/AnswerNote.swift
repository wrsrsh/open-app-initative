import Foundation

extension StudyLanguage {
    /// Preserve letters whose marks change identity, such as Spanish ñ,
    /// Vietnamese tones, and German umlauts. The unaccented form is used
    /// separately to explain an error without weakening the grading rule.
    func spellingKey(_ text: String, acceptAccents: Bool = false) -> String {
        let local = text.precomposedStringWithCanonicalMapping.lowercased()
        let joined = local.split { $0.isPunctuation || $0.isWhitespace }
            .joined(separator: self == .japanese ? "" : " ")
        guard acceptAccents && [.french, .spanish, .italian, .portuguese].contains(self) else { return joined }
        if self == .spanish {
            return joined.map { c in
                c == "ñ" ? "ñ" : String(c).folding(options: .diacriticInsensitive, locale: Locale(identifier: voice))
            }.joined()
        }
        return joined.folding(options: .diacriticInsensitive, locale: Locale(identifier: voice))
    }
}

struct SpellingPad {
    let letters: [String]
    let hint: String

    init(_ phrase: Phrase, language: StudyLanguage) {
        let target = phrase.display
        var seen = Set(target.map(String.init))
        let distractors: String
        switch language {
        case .japanese: distractors = "水月ドアバナうぎパン車犬"
        case .german: distractors = "echsnäüßRo"
        case .french: distractors = "eonrséûm"
        case .spanish: distractors = "lscnéoíña"
        case .portuguese: distractors = "asçmrãiêt"
        case .italian: distractors = "clmtèors"
        case .vietnamese: distractors = "aáàđượữêôt"
        }
        let count = seen.count + 4
        for symbol in distractors where seen.count < count { seen.insert(String(symbol)) }
        // Stable after a resume. Keys are reusable, including repeated letters.
        letters = seen.sorted()
        let characters = target.filter { !$0.isWhitespace }.count
        let unit = characters == 1 ? "character" : "characters"
        hint = "It starts with “\(target.prefix(1))” and has \(characters) \(unit), excluding spaces."
    }
}

struct AnswerNote: Equatable {
    enum Focus: Equatable { case spelling, accent, order, meaning, example }
    let focus: Focus
    let message: String

    static func make(language: StudyLanguage, phrase: Phrase, input: String,
                     kind: Challenge, correct: Bool) -> Self {
        let english = kind == .translate
        let expected = english ? phrase.english : phrase.local
        let answer = language.spellingKey(input)
        let target = language.spellingKey(expected)
        if !english && target != answer {
            let locale = Locale(identifier: language.voice)
            if answer.folding(options: .diacriticInsensitive, locale: locale)
                == target.folding(options: .diacriticInsensitive, locale: locale) {
                let guidance: String
                if correct {
                    guidance = "Your answer counts. Notice the spelling of “\(phrase.display)”."
                } else if language == .vietnamese {
                    guidance = "Check the tone and vowel marks in “\(phrase.display)”. They can change the meaning."
                } else {
                    guidance = "Keep the marks in “\(phrase.display)”. They change the spelling."
                }
                return Self(focus: .accent, message: guidance)
            }
        }
        if correct {
            return Self(focus: .example, message: "See this lesson’s example")
        }
        if [.arrange, .hearAndArrange].contains(kind) {
            let words = input.split(whereSeparator: \.isWhitespace).map(String.init)
            for (i, word) in phrase.tiles.enumerated() {
                if !words.indices.contains(i) || !language.grade(words[i], expected: word) {
                    return Self(focus: .order, message: "Word \(i + 1) should be “\(word)”.")
                }
            }
        }
        let candidates = MiniUnit.lessons(for: language).flatMap(\.phrases)
        if let choice = candidates.first(where: {
            language.grade(input, expected: english ? $0.english : $0.local)
        }), choice.id != phrase.id {
            return Self(focus: .meaning, message: "“\(choice.display)” means “\(choice.english)”.")
        }
        let start = zip(answer, target).prefix { $0.0 == $0.1 }.count
        if start < target.count {
            let letter = target[target.index(target.startIndex, offsetBy: start)]
            let detail = letter.isWhitespace ? "a space" : "“\(letter)”"
            return Self(focus: .spelling, message: "At position \(start + 1), try \(detail).")
        }
        return Self(focus: .spelling, message: "Check for extra characters after “\(phrase.display)”.")
    }
}

extension Learner {
    /// Use the exact chip ID. Repeated words may have the same text.
    @discardableResult mutating func moveWord(_ index: Int, by offset: Int, in attempt: UUID, at cursor: Int) -> Bool {
        guard [-1, 1].contains(offset), var round, round.id == attempt, round.cursor == cursor,
              !round.nextAvailable, let prior = round.tiles.firstIndex(of: index),
              round.tiles.indices.contains(prior + offset) else { return false }
        let currentBank = bank
        guard round.tiles.allSatisfy(currentBank.indices.contains) else { return false }
        round.tiles.swapAt(prior, prior + offset)
        round.selection = round.tiles.map { currentBank[$0] }.joined(separator: " ")
        track.attempt = round
        return true
    }

    @discardableResult mutating func clearWords(in attempt: UUID, at cursor: Int) -> Bool {
        guard var round, round.id == attempt, round.cursor == cursor,
              !round.nextAvailable, !round.tiles.isEmpty else { return false }
        round.selection = ""
        round.tiles.removeAll()
        track.attempt = round
        return true
    }
}
