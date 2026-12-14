import NaturalLanguage
import UIKit

extension WriterPart {
    @MainActor var ink: UIColor {
        switch self {
        case .adjective: .systemOrange
        case .noun: .systemBlue
        case .adverb: .systemPurple
        case .verb: .systemPink
        case .conjunction: .systemTeal
        }
    }
}

/// Plain text is always the source of truth. These ranges are ephemeral and
/// are discarded when the editor changes language, document or categories.
@MainActor
struct WriterInspection {
    struct Token {
        let part: WriterPart
        let range: NSRange
    }

    let language: String
    let lexical: Bool
    let words: [Token]
    let receivedTags: Bool
    let flags: [WritingScan.Mark]

    var languageName: String {
        if language.isEmpty { return "Undetermined" }
        return Locale.current.localizedString(forLanguageCode: language) ?? language
    }

    init(source: String, options: WriterOptions) {
        let plain = WritingScan.prose(source)
        let code = options.analysisLanguage ??
            NLLanguageRecognizer.dominantLanguage(for: String(plain.prefix(6_000)))?.rawValue ?? ""
        language = code
        let locale = NLLanguage(rawValue: code)
        lexical = !code.isEmpty && NLTagger.availableTagSchemes(for: .word, language: locale).contains(.lexicalClass)
        if lexical && options.syntax && !plain.isEmpty {
            let tagger = NLTagger(tagSchemes: [.lexicalClass])
            tagger.string = plain
            let text = plain.startIndex..<plain.endIndex
            tagger.setLanguage(locale, range: text)
            let types: [NLTag: WriterPart] = [.adjective: .adjective, .noun: .noun, .verb: .verb,
                                              .adverb: .adverb, .conjunction: .conjunction]
            let active = options.parts
            var matches = [Token]()
            var tagged = false
            tagger.enumerateTags(in: text, unit: .word, scheme: .lexicalClass,
                                 options: [.omitWhitespace, .omitPunctuation]) { tag, token in
                if let tag, let part = types[tag] {
                    tagged = true
                    if active.contains(part) {
                        matches.append(Token(part: part, range: NSRange(token, in: plain)))
                    }
                }
                return true
            }
            words = matches
            receivedTags = tagged
        } else {
            words = []
            receivedTags = false
        }
        flags = options.style ? WritingScan.inspect(source, options: options, language: code) : []
    }

    func decorate(_ storage: NSTextStorage) {
        for token in words {
            storage.addAttribute(.foregroundColor, value: token.part.ink, range: token.range)
        }
        for mark in flags {
            switch mark.kind {
            case .passive, .duplicate:
                let line: NSUnderlineStyle = mark.kind == .passive ? [.single, .patternDot] : .double
                storage.addAttribute(.underlineStyle, value: line.rawValue, range: mark.range)
                storage.addAttribute(.underlineColor, value: UIColor.systemRed, range: mark.range)
            default:
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: mark.range)
                storage.addAttribute(.strikethroughColor, value: UIColor.systemRed, range: mark.range)
            }
        }
    }
}
