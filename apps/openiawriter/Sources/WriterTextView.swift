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
        if !closing.isEmpty {
            if let change = WriterTextEdit.wrap(view.text, selection: selection, start: text, end: closing) {
                apply(change)
            }
            return
        }
        guard Range(selection, in: view.text) != nil else { return }
        view.selectedRange = selection
        view.insertText(text)
        reveal(NSRange(location: selection.location + text.utf16.count, length: 0))
    }

    func prefix(_ marker: String) {
        guard let view, let edit = WriterTextEdit.prefix(view.text, selection: view.selectedRange, marker: marker) else { return }
        apply(edit)
    }

    func apply(_ edit: WriterTextEdit) {
        guard let view, view.markedTextRange == nil, edit.applying(to: view.text) != nil,
              let coordinator = view.delegate as? WriterTextView.Coordinator else { return }
        view.becomeFirstResponder()
        view.undoManager?.registerUndo(withTarget: self) { selection in selection.apply(edit.inverse) }
        view.undoManager?.setActionName("Format")
        coordinator.painting = true
        view.textStorage.replaceCharacters(in: edit.range, with: edit.replacement)
        view.selectedRange = edit.after
        coordinator.painting = false
        coordinator.textViewDidChange(view)
        reveal(edit.after)
    }

    func paragraph(end: Bool = false) {
        guard let view else { return }
        let span = WriterPassage(view.text, selection: view.selectedRange).paragraph
        reveal(end ? NSRange(location: NSMaxRange(span), length: 0) : span)
    }

    func adjacentParagraph(next: Bool) {
        guard let view else { return }
        let text = view.text as NSString
        let caret = NSRange(location: view.selectedRange.location, length: 0)
        let current = text.paragraphRange(for: caret)
        let offset = next ? NSMaxRange(current) : max(0, current.location - 1)
        let target = WriterPassage(view.text, selection: NSRange(location: offset, length: 0))
        reveal(NSRange(location: target.paragraph.location, length: 0))
    }

    func adaptToSizeChange() {
        guard let view, view.markedTextRange == nil,
              let coordinator = view.delegate as? WriterTextView.Coordinator else { return }
        let mode = coordinator.parent.options.focus
        let options = coordinator.parent.options
        if mode == .off && !view.isFirstResponder && !options.syntax && !options.style && !options.authors {
            coordinator.updateMargins(view)
            return
        }
        coordinator.paint(view)
        if mode != .typewriter { view.scrollRangeToVisible(view.selectedRange) }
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
        let changed = context.coordinator.renderedOptions != options || context.coordinator.renderedSources != file.sources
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
        private(set) var renderedOptions: WriterOptions?
        private var refresh: Task<Void, Never>?
        private var inspection: (source: String, options: WriterOptions, result: WriterInspection)?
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

        private func inspect(_ source: String, options: WriterOptions, in view: UITextView) -> WriterInspection {
            if let inspection, inspection.source == source, inspection.options == options { return inspection.result }
            refresh?.cancel()
            let result = WriterInspection(source: source, options: options)
            inspection = (source, options, result)
            // Local taggers can return no tags while their assets are loading.
            // Never cache that first empty pass indefinitely. A tag outside the
            // selected categories is already a valid result and needs no retry.
            if options.syntax && !options.parts.isEmpty && !result.receivedTags &&
                source.rangeOfCharacter(from: .letters) != nil {
                refresh = Task { @MainActor [weak self, weak view] in
                    for pause in [300, 900] {
                        try? await Task.sleep(for: .milliseconds(pause))
                        guard !Task.isCancelled, let self, let view, self.parent.selection.view === view,
                              self.parent.options == options, view.markedTextRange == nil, view.text == source else { return }
                        let updated = WriterInspection(source: source, options: options)
                        self.inspection = (source, options, updated)
                        self.paint(view)
                        if updated.receivedTags { return }
                    }
                }
            }
            return result
        }

        func paint(_ view: UITextView) {
            guard !painting else { return }
            painting = true
            defer { painting = false }
            let options = parent.options
            let sources = parent.file.sources
            renderedSources = sources
            renderedOptions = options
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
            if options.syntax || options.style {
                inspect(source, options: options, in: view).decorate(storage)
            } else {
                refresh?.cancel()
                inspection = nil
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
                let passage = WriterPassage(source, selection: view.selectedRange)
                var span = passage.paragraph
                if options.focus == .sentence && span.length > 0 {
                    let paragraph = (source as NSString).substring(with: span)
                    let tokenizer = NLTokenizer(unit: .sentence)
                    tokenizer.string = paragraph
                    let offset = passage.cursor - span.location
                    let index = String.Index(utf16Offset: offset, in: paragraph)
                    let token = NSRange(tokenizer.tokenRange(at: index), in: paragraph)
                    if token.length > 0 { span = NSRange(location: span.location + token.location, length: token.length) }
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
            let report = inspection?.result
            view.accessibilityLabel = options.editorLabel(syntaxAvailable: report?.lexical == true,
                                                            words: report?.words.count ?? 0,
                                                            warnings: report?.flags.count ?? 0,
                                                            attributions: sources.count)
            view.typingAttributes = attrs
            updateMargins(view)
        }

        func updateMargins(_ view: UITextView) {
            let centered = parent.options.focus == .typewriter
            let inset: CGFloat = centered ? max(60, view.bounds.height * 0.35) : 34
            let column = 34 * CGFloat(parent.options.fontSize)
            let side = max(23, (view.bounds.width - column) * 0.5)
            let margins = UIEdgeInsets(top: inset, left: side, bottom: centered ? inset : 130, right: side)
            if margins != view.textContainerInset { view.textContainerInset = margins }
            if centered, let position = view.selectedTextRange?.end {
                let y = max(0, view.caretRect(for: position).minY - inset)
                view.setContentOffset(CGPoint(x: 0, y: y), animated: false)
            }
        }
    }
}
