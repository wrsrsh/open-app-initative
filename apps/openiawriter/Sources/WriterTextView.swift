import SwiftUI
import UIKit
import NaturalLanguage

@MainActor
final class WriterSelection: ObservableObject {
    weak var view: UITextView?
    @Published var range = NSRange(location: 0, length: 0)
    @Published var editing = false

    func reveal(_ span: NSRange, focus: Bool = true) {
        guard let view, NSMaxRange(span) <= view.text.utf16.count else { return }
        if focus { view.becomeFirstResponder() }
        view.selectedRange = span
        view.scrollRangeToVisible(span)
        range = span
    }

    func insert(_ text: String, closing: String = "", replacing span: NSRange? = nil) {
        guard let view else { return }
        let selection = span ?? view.selectedRange
        guard let actual = Range(selection, in: view.text) else { return }
        let current = closing.isEmpty ? "" : String(view.text[actual])
        view.selectedRange = selection
        view.insertText(text + current + closing)
        reveal(NSRange(location: selection.location + text.utf16.count, length: current.utf16.count))
    }

    func prefix(_ marker: String) {
        guard let view else { return }
        let source = view.text as NSString
        let line = source.lineRange(for: view.selectedRange)
        let value = source.substring(with: line)
        let remove = value.hasPrefix(marker)
        let start = NSRange(location: line.location, length: remove ? marker.utf16.count : 0)
        let old = view.selectedRange
        insert(remove ? "" : marker, replacing: start)
        let offset = remove ? -marker.utf16.count : marker.utf16.count
        reveal(NSRange(location: max(start.location, old.location + offset), length: 0))
    }

    func find(_ query: String, after selection: NSRange) {
        guard let view, !query.isEmpty else { return }
        let source = view.text as NSString
        let start = min(NSMaxRange(selection), source.length)
        var match = source.range(of: query, options: .caseInsensitive, range: NSRange(location: start, length: source.length - start))
        if match.location == NSNotFound { match = source.range(of: query, options: .caseInsensitive) }
        if match.location != NSNotFound { reveal(match) }
    }
}

struct WriterTextView: UIViewRepresentable {
    @Binding var file: Manuscript
    var options: WriterOptions
    var selection: WriterSelection
    var focusOnOpen: Bool

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.accessibilityIdentifier = "writer.editor"
        view.accessibilityLabel = "Document"
        view.textContainer.lineFragmentPadding = 0
        view.textContainerInset = UIEdgeInsets(top: 34, left: 25, bottom: 130, right: 25)
        view.keyboardDismissMode = .interactive
        view.backgroundColor = .clear
        view.tintColor = UIColor(red: 0, green: 0.68, blue: 0.86, alpha: 1)
        view.autocapitalizationType = .sentences
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.isScrollEnabled = true
        view.alwaysBounceVertical = true
        view.text = file.text
        if Range(selection.range, in: file.text) != nil {
            view.selectedRange = selection.range
            if selection.range.location > 0 { view.scrollRangeToVisible(selection.range) }
        }
        view.delegate = context.coordinator
        selection.view = view
        context.coordinator.paint(view)
        if focusOnOpen {
            DispatchQueue.main.async { [weak view] in view?.becomeFirstResponder() }
        }
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let previous = context.coordinator.parent
        let changed = previous.options != options || context.coordinator.renderedSources != file.sources
        context.coordinator.parent = self
        guard view.markedTextRange == nil else { return }
        if view.text != file.text {
            context.coordinator.painting = true
            let caret = min(view.selectedRange.location, file.text.utf16.count)
            view.text = file.text
            view.selectedRange = NSRange(location: caret, length: 0)
            context.coordinator.painting = false
            context.coordinator.paint(view)
        } else if changed { context.coordinator.paint(view) }
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: WriterTextView
        var painting = false
        var renderedSources: [Attribution] = []
        init(parent: WriterTextView) { self.parent = parent }

        func textViewDidBeginEditing(_ textView: UITextView) { parent.selection.editing = true }
        func textViewDidEndEditing(_ textView: UITextView) { parent.selection.editing = false }

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            guard range.length == 0, textView.markedTextRange == nil else { return true }
            let source = textView.text as NSString
            if text == "[", range.location > 0, range.location <= source.length,
               source.character(at: range.location - 1) == 91,
               (range.location == 1 || source.character(at: range.location - 2) != 92),
               let position = textView.selectedTextRange {
                textView.replace(position, withText: "[]]")
                textView.selectedRange = NSRange(location: range.location + 1, length: 0)
                return false
            }
            if text == "]", range.location < source.length, source.character(at: range.location) == 93 {
                let matches = Markdown.wikilinks(textView.text)
                if matches.contains(where: { match in
                    (NSMaxRange(match.range) - 2..<NSMaxRange(match.range)).contains(range.location)
                }) {
                    textView.selectedRange = NSRange(location: range.location + 1, length: 0)
                    return false
                }
            }
            guard text == "\n" else { return true }
            let line = source.lineRange(for: range)
            let before = NSRange(location: line.location, length: range.location - line.location)
            guard let marker = Markdown.continuation(source.substring(with: before)) else { return true }
            if marker.isEmpty {
                textView.selectedRange = before
                textView.replace(textView.selectedTextRange!, withText: "")
            } else {
                textView.replace(textView.selectedTextRange!, withText: "\n" + marker)
            }
            return false
        }

        func textViewDidChange(_ textView: UITextView) {
            guard !painting else { return }
            var updated = parent.file
            updated.updateText(textView.text)
            parent.file = updated
            if textView.markedTextRange == nil { paint(textView) }
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !painting, textView.markedTextRange == nil else { return }
            if parent.selection.range != textView.selectedRange { parent.selection.range = textView.selectedRange }
            if parent.options.focus != .off { paint(textView) }
        }

        func paint(_ view: UITextView) {
            guard !painting else { return }
            painting = true
            defer { painting = false }
            let options = parent.options
            let sources = parent.file.sources
            renderedSources = sources
            let storage = view.textStorage
            let source = storage.string
            let full = NSRange(location: 0, length: storage.length)
            let size = CGFloat(options.fontSize)
            let font: UIFont
            switch options.typeface {
            case .mono: font = .monospacedSystemFont(ofSize: size, weight: .regular)
            case .duo: font = UIFont(name: "Menlo-Regular", size: size) ?? .monospacedSystemFont(ofSize: size, weight: .regular)
            case .quattro: font = .systemFont(ofSize: size, weight: .regular)
            }
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = size * 0.45
            paragraph.paragraphSpacing = 1
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.label, .paragraphStyle: paragraph]
            storage.beginEditing()
            storage.setAttributes(attrs, range: full)

            for span in Markdown.ranges(#"(?m)^#{1,6} .+$|\*\*[^*\n]+\*\*"#, in: source) {
                storage.addAttribute(.font, value: UIFont.monospacedSystemFont(ofSize: size, weight: .bold), range: span)
            }
            for span in Markdown.ranges(#"\[\[[^\]\n]+\]\]|(?<!\w)#[\w-]+"#, in: source) {
                storage.addAttribute(.foregroundColor, value: UIColor.systemTeal, range: span)
            }
            for span in Markdown.ranges(#"(?im)^\s*[-*+] \[x\] .+$"#, in: source) {
                storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: span)
                storage.addAttribute(.foregroundColor, value: UIColor.secondaryLabel, range: span)
            }
            if options.syntax {
                let tagger = NLTagger(tagSchemes: [.lexicalClass])
                tagger.string = source
                let shades: [NLTag: UIColor] = [.adjective: .systemOrange, .noun: .systemBlue, .verb: .systemPink,
                                                 .adverb: .systemPurple, .conjunction: .systemTeal]
                tagger.enumerateTags(in: source.startIndex..<source.endIndex, unit: .word, scheme: .lexicalClass,
                                     options: [.omitWhitespace, .omitPunctuation]) { tag, token in
                    if let tag, let color = shades[tag] {
                        storage.addAttribute(.foregroundColor, value: color, range: NSRange(token, in: source))
                    }
                    return true
                }
            }
            if options.style {
                for span in Markdown.warnings(source, patterns: options.patterns) {
                    storage.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: span)
                    storage.addAttribute(.strikethroughColor, value: UIColor.systemRed, range: span)
                }
            }
            if options.authors {
                for mark in sources where NSMaxRange(mark.range) <= storage.length {
                    let color = mark.author == .ai ? UIColor.systemPurple : UIColor.secondaryLabel
                    storage.addAttribute(.foregroundColor, value: color, range: mark.range)
                    if mark.author == .ai {
                        let words = (source as NSString).substring(with: mark.range)
                        for (i, word) in Markdown.ranges(#"\S+"#, in: words).enumerated() {
                            let hue = CGFloat(i % 18) / 27 + 0.10
                            let tint = UIColor(hue: hue, saturation: 0.76, brightness: 0.82, alpha: 1)
                            let relative = NSRange(location: mark.range.location + word.location, length: word.length)
                            storage.addAttribute(.foregroundColor, value: tint, range: relative)
                        }
                    }
                }
            }
            if (options.focus == .sentence || options.focus == .paragraph), !source.isEmpty {
                let cursor = min(view.selectedRange.location, max(0, storage.length - 1))
                let caret = NSRange(location: cursor, length: 0)
                var span = (source as NSString).paragraphRange(for: caret)
                if options.focus == .sentence {
                    let tokenizer = NLTokenizer(unit: .sentence)
                    tokenizer.string = source
                    let index = String.Index(utf16Offset: cursor, in: source)
                    span = NSRange(tokenizer.tokenRange(at: index), in: source)
                }
                if span.location > 0 {
                    storage.addAttribute(.foregroundColor, value: UIColor.tertiaryLabel,
                                         range: NSRange(location: 0, length: span.location))
                }
                if NSMaxRange(span) < full.length {
                    storage.addAttribute(.foregroundColor, value: UIColor.tertiaryLabel,
                                         range: NSRange(location: NSMaxRange(span), length: full.length - NSMaxRange(span)))
                }
            }
            storage.endEditing()
            view.typingAttributes = attrs
            let centered = options.focus == .typewriter
            let inset: CGFloat = centered ? max(60, view.bounds.height * 0.35) : 34
            view.textContainerInset = UIEdgeInsets(top: inset, left: 25, bottom: centered ? inset : 130, right: 25)
            if centered, view.isFirstResponder, let position = view.selectedTextRange?.end {
                let y = max(0, view.caretRect(for: position).minY - inset)
                view.setContentOffset(CGPoint(x: 0, y: y), animated: false)
            }
        }
    }
}
