import Foundation

@main enum WritingScanChecks {
    static func main() throws {
        let old = WriterOptions()
        func summary(_ options: WriterOptions, available: Bool = true, words: Int = 0) -> String {
            options.editorLabel(syntaxAvailable: available, words: words, warnings: 2, attributions: 1)
        }
        var decorated = old
        precondition(summary(decorated, words: 5) == "Document")
        decorated.syntax = true
        precondition(summary(decorated, available: false) == "Document, Syntax unavailable")
        precondition(summary(decorated) == "Document, No syntax matches")
        precondition(summary(decorated, words: 1) == "Document, 1 syntax highlight")
        decorated.authors = true
        decorated.style = true
        precondition(summary(decorated, words: 3) ==
            "Document, 3 syntax highlights, 2 style suggestions, 1 marked passage")
        let saved = try JSONEncoder().encode(old)
        let initial = try JSONDecoder().decode(WriterOptions.self, from: saved)
        precondition(initial.enabledParts == nil && initial.parts.count == 5 && initial.checks.count == 6)
        var options = initial
        options.parts = [.noun, .verb]
        options.analysisLanguage = "en"
        options.patterns = "night ~~train~~, -very quiet, c++, (a+b), landing"
        options.style = true
        let copy = try JSONDecoder().decode(WriterOptions.self, from: JSONEncoder().encode(options))
        precondition(copy == options && copy.parts == [.noun, .verb])
        let draft = "✏️ Very quiet. The night **train** was delayed. Train train TRAIN.\nA free **gift**. C++ (a+b) landing."
        let ns = draft as NSString
        let marks = WritingScan.inspect(draft, options: options, language: "en")
        func matched(_ type: WriterWarning) -> [String] {
            marks.filter { $0.kind == type }.map { ns.substring(with: $0.range) }
        }
        precondition(matched(.duplicate) == ["train", "TRAIN"])
        precondition(matched(.filler).isEmpty && matched(.redundancy) == ["free **gift"])
        precondition(matched(.passive) == ["was delayed"])
        precondition(matched(.custom) == ["train", "C++", "(a+b)", "landing"])
        precondition(marks.allSatisfy { Range($0.range, in: draft) != nil })
        let code = "\u{60}very really\u{60} [[Night train]]\n~~~\ntrain train\n~~~\nLink [site](https://host/very) 🎡"
        precondition(WritingScan.prose(code).utf16.count == code.utf16.count)
        precondition(WritingScan.inspect(code, options: options, language: "en").isEmpty)
        let lists = ["de": "Eigentlich ist das ein kostenloses Geschenk.",
                     "fr": "En fait, il faut monter en haut.", "es": "En realidad, debo volver a repetir."]
        for (language, sample) in lists {
            let found = WritingScan.inspect(sample, options: options, language: language)
            precondition(found.map(\.kind) == [.filler, .redundancy])
        }
        let unknown = WritingScan.inspect("Very silent silent. A night train.", options: options, language: "eo")
        precondition(unknown.map(\.kind) == [.duplicate, .custom])
        options.checks = [.passive]
        precondition(WritingScan.inspect(draft, options: options, language: "en").map(\.kind) == [.passive])
        precondition(WritingScan.inspect(draft, options: options, language: "eo").isEmpty)
        print("Writer category settings, multilingual checks, duplicates, code exclusions and UTF-16 offsets passed.")
    }
}
