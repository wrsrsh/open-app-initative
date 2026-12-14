import SwiftUI
import CoreText

let annotationColors: [Color] = [.yellow, .green, .blue, .pink, .purple]

enum ReaderTheme: String, Codable, CaseIterable, Identifiable {
    case original = "Original", quiet = "Quiet", paper = "Paper", bold = "Bold", calm = "Calm", focus = "Focus"
    var id: String { rawValue }
    var paper: Color {
        switch self {
        case .original, .bold: .white
        case .quiet: Color(rgb: 0x424244)
        case .paper: Color(rgb: 0xEFEDEE)
        case .calm: Color(rgb: 0xF2E9CF)
        case .focus: Color(rgb: 0xFCFCF4)
        }
    }
}

enum ReaderMode: String, Codable, CaseIterable {
    case light = "Light", dark = "Dark", system = "Match Device", surroundings = "Match Surroundings"
}

enum PageTurn: String, Codable, CaseIterable {
    case slide = "Slide", curl = "Curl", fade = "Fast Fade", scroll = "Scroll"
    var icon: String {
        switch self {
        case .slide: "rectangle.split.2x1"
        case .curl: "note"
        case .fade: "rectangle.on.rectangle"
        case .scroll: "scroll"
        }
    }
}

struct ReaderPreferences: Codable, Equatable, Hashable, Sendable {
    var theme: ReaderTheme = .original
    var mode: ReaderMode = .system
    var turn: PageTurn = .curl
    var points = 16.5
    var face = "Original"
    var bold = false
    var advanced = false
    var lineHeight = 1.0
    var kerning = 0.0
    var words = 0.0
    var margin = 0.0
    var justify = false
    var bothMargins = false
    var brightness = 1.0
    var guideDimming = 0.85

    static let fonts = ["Original", "Athelas", "Avenir Next", "Baskerville", "Charter", "Georgia", "Iowan Old Style", "Palatino", "Times New Roman", "Verdana"]

    var sideInset: CGFloat { 54 + (advanced ? margin : 0) + (theme == .focus ? 6 : 0) }
    var serif: Bool { ![.bold, .focus].contains(theme) }
    var uiFont: UIFont {
        let name = face == "Original" ? (serif ? "Times New Roman" : "Avenir Next") : face
        let aliases = ["Iowan Old Style": "IowanOldStyle-Roman", "Avenir Next": "AvenirNext-Regular",
                       "Times New Roman": "TimesNewRomanPSMT", "Charter": "Charter-Roman",
                       "Palatino": "Palatino-Roman", "Athelas": "Athelas-Regular"]
        let base = UIFont(name: aliases[name] ?? name, size: points)
            ?? UIFont(name: name, size: points) ?? UIFont.systemFont(ofSize: points)
        if bold || theme == .bold, let face = base.fontDescriptor.withSymbolicTraits(.traitBold) {
            return UIFont(descriptor: face, size: points)
        }
        return base
    }

    func dark(_ system: ColorScheme) -> Bool {
        switch mode {
        case .light: return theme == .quiet
        case .dark: return true
        case .system, .surroundings: return system == .dark || theme == .quiet
        }
    }

    var modified: Bool {
        let originalFace = theme == .paper ? "Iowan Old Style" : "Original"
        return face != originalFace || bold || advanced || justify || margin != 0 ||
               kerning != 0 || words != 0 || lineHeight != 1
    }

    /// Use the same tracking, word spacing and paragraph alignment for both
    /// Core Text pagination and the editing and reading text views.
    func typeset(_ source: String, ink: UIColor? = nil) -> NSMutableAttributedString {
        let output = NSMutableAttributedString(string: source, attributes: bodyAttributes())
        if let ink { output.addAttribute(.foregroundColor, value: ink, range: NSRange(location: 0, length: output.length)) }
        if advanced, words != 0 {
            let text = source as NSString
            let value = points * (kerning + words) / 100
            var range = NSRange(location: 0, length: text.length)
            while range.length > 0 {
                let space = text.range(of: " ", range: range)
                guard space.location != NSNotFound else { break }
                output.addAttribute(.kern, value: value, range: space)
                let start = NSMaxRange(space)
                range = NSRange(location: start, length: text.length - start)
            }
        }
        return output
    }

    func bodyAttributes() -> [NSAttributedString.Key: Any] {
        let style = NSMutableParagraphStyle()
        style.firstLineHeadIndent = points * 1.9
        style.paragraphSpacing = points * 0.94
        style.lineHeightMultiple = (advanced ? lineHeight : 1) * (theme == .focus ? 1.28 : 1.04)
        style.alignment = advanced && justify ? .justified : .natural
        style.lineBreakMode = .byWordWrapping
        style.hyphenationFactor = 0.5
        let font = uiFont
        return [.font: font, .paragraphStyle: style, .kern: advanced ? kerning * points / 100 : 0]
    }
}

struct PrintedPage: Sendable, Identifiable {
    let id: Int
    let chapter: Int
    let start: Int
    let text: String
    let heading: String?
    let isContinuation: Bool
    var limit: Int { start + text.utf16.count }
}

struct Pagination: Sendable {
    var pages = [PrintedPage]()
    var chapterNames = [String]()
    var chapterPage = [Int]()
    var total = 0
    var isSample = false

    func index(containing position: Int) -> Int {
        var lo = 0, hi = pages.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if pages[mid].start <= position { lo = mid + 1 } else { hi = mid }
        }
        return max(0, lo - 1)
    }

    func chapterEnd(_ index: Int) -> Int {
        let next = pages[index].chapter + 1
        return next < chapterPage.count ? chapterPage[next] - 1 : max(pages.count - 1, 0)
    }

    static func layout(_ publication: Publication, size: CGSize, settings: ReaderPreferences, sample: Bool) throws -> Pagination {
        guard size.width > 60, size.height > 100 else { throw BookError.unreadable }
        var result = Pagination()
        let originalLength = publication.chapters.reduce(0) { $0 + $1.text.utf16.count }
        result.total = originalLength
        result.isSample = sample
        let preview = sample ? min(originalLength, max(3000, originalLength / 12)) : originalLength
        var global = 0
        for (index, chapter) in publication.chapters.enumerated() {
            guard global < preview else { break }
            try Task.checkCancellation()
            let name = chapter.title.range(of: "^[IVXLCDM]+$", options: .regularExpression) != nil ? "Chapter \(index + 1)" : chapter.title
            result.chapterNames.append(name)
            result.chapterPage.append(result.pages.count)
            let text = chapter.text as NSString
            let bookText = settings.typeset(chapter.text)
            let framesetter = CTFramesetterCreateWithAttributedString(bookText)
            var cursor = 0
            while cursor < text.length && global + cursor < preview {
                try Task.checkCancellation()
                let first = cursor == 0
                let available = size.height - (first ? 91 : 0) - max(settings.points * 1.6, 21)
                let path = CGPath(rect: CGRect(origin: .zero, size: CGSize(width: size.width - 1, height: max(available, 65))), transform: nil)
                let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: cursor, length: 0), path, nil)
                let fitted = CTFrameGetVisibleStringRange(frame)
                guard fitted.length > 0, fitted.location == cursor else { throw BookError.unreadable }
                let part = text.substring(with: NSRange(location: cursor, length: fitted.length))
                let continuation = cursor > 0 && text.character(at: cursor - 1) != 10
                result.pages.append(PrintedPage(id: result.pages.count, chapter: index,
                                                start: global + cursor, text: part,
                                                heading: first ? name : nil, isContinuation: continuation))
                cursor += fitted.length
            }
            global += text.length
        }
        guard !result.pages.isEmpty else { throw BookError.unreadable }
        return result
    }
}

struct PageSurface: UIViewRepresentable {
    let page: PrintedPage
    let settings: ReaderPreferences
    let annotations: [Annotation]
    let dark: Bool
    let selection: NSRange?
    var onTap: (CGFloat) -> Void
    var annotate: (Annotation, Bool) -> Void

    func makeCoordinator() -> Controller { Controller(self) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView(usingTextLayoutManager: false)
        view.backgroundColor = .clear
        view.contentInsetAdjustmentBehavior = .never
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.isScrollEnabled = false
        view.isEditable = false
        view.isSelectable = true
        view.delegate = context.coordinator
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        let touch = UITapGestureRecognizer(target: context.coordinator, action: #selector(Controller.tap(_:)))
        touch.cancelsTouchesInView = false
        touch.delegate = context.coordinator
        view.addGestureRecognizer(touch)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let coordinator = context.coordinator
        let previous = coordinator.parent
        coordinator.parent = self
        if previous.page.start == page.start && previous.page.text == page.text &&
            previous.settings == settings && previous.annotations == annotations && previous.dark == dark &&
            previous.selection == selection && !view.text.isEmpty { return }
        let content = settings.typeset(page.text, ink: dark ? .white : .black)
        let full = NSRange(location: 0, length: content.length)
        if page.isContinuation, let attr = content.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle,
           let first = attr.mutableCopy() as? NSMutableParagraphStyle {
            first.firstLineHeadIndent = 0
            content.addAttribute(.paragraphStyle, value: first, range: (page.text as NSString).paragraphRange(for: NSRange(location: 0, length: 0)))
        }
        let span = NSRange(location: page.start, length: full.length)
        for entry in annotations {
            let shared = NSIntersectionRange(span, NSRange(location: entry.location, length: entry.length))
            guard shared.length > 0 else { continue }
            let region = NSRange(location: shared.location - page.start, length: shared.length)
            content.addAttribute(.backgroundColor, value: UIColor(annotationColors[entry.color]).withAlphaComponent(0.43), range: region)
            if !entry.note.isEmpty { content.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: region) }
        }
        if let selection {
            let range = NSIntersectionRange(selection, span)
            if range.length > 0 {
                content.addAttribute(.backgroundColor, value: UIColor.systemBlue.withAlphaComponent(dark ? 0.52 : 0.28),
                                     range: NSRange(location: range.location - page.start, length: range.length))
            }
        }
        view.attributedText = content
    }

    final class Controller: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var parent: PageSurface
        init(_ parent: PageSurface) { self.parent = parent }
        @objc func tap(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view as? UITextView, view.selectedRange.length == 0 else { return }
            let point = gesture.location(in: view)
            if let position = view.closestPosition(to: point) {
                let global = parent.page.start + view.offset(from: view.beginningOfDocument, to: position)
                if let existing = parent.annotations.first(where: { global >= $0.location && global < $0.location + $0.length }) {
                    parent.annotate(existing, true)
                    return
                }
            }
            parent.onTap(point.x / max(1, view.bounds.width))
        }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }

        func textView(_ textView: UITextView, editMenuForTextIn range: NSRange,
                      suggestedActions: [UIMenuElement]) -> UIMenu? {
            guard range.length > 0, NSMaxRange(range) <= textView.attributedText.length else { return nil }
            let note = Annotation(location: parent.page.start + range.location, length: range.length,
                                  excerpt: (parent.page.text as NSString).substring(with: range))
            let actions = [UIAction(title: "Highlight", image: UIImage(systemName: "highlighter")) { [weak self, weak textView] _ in
                textView?.selectedRange = NSRange(location: 0, length: 0)
                self?.parent.annotate(note, false)
            }, UIAction(title: "Add Note", image: UIImage(systemName: "note.text.badge.plus")) { [weak self, weak textView] _ in
                textView?.selectedRange = NSRange(location: 0, length: 0)
                self?.parent.annotate(note, true)
            }]
            return UIMenu(children: actions + suggestedActions)
        }
    }
}
