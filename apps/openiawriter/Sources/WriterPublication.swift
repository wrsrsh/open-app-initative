import CoreText
import PDFKit
import UIKit

/// Render onto PDF coordinates and attach every visible fragment of each
/// hyperlink. A link can cross both a line break and a page boundary.
@MainActor
final class WriterPublication {
    let bytes: Data
    let document: PDFDocument
    let destinations: [URL]
    let imageCount: Int?

    init(bytes: Data, imageCount: Int? = nil) throws {
        guard let document = PDFDocument(data: bytes), !document.isLocked, document.pageCount > 0 else {
            throw WriterExchange.Issue.notPDF
        }
        self.bytes = bytes
        self.imageCount = imageCount
        self.document = document
        var links: [URL] = []
        for index in 0..<document.pageCount {
            guard let page = document.page(at: index) else { throw WriterExchange.Issue.notPDF }
            for annotation in page.annotations where !annotation.bounds.isEmpty {
                if let url = (annotation.action as? PDFActionURL)?.url ?? annotation.url, !links.contains(url) {
                    links.append(url)
                }
            }
        }
        destinations = links
    }

    static func make(_ file: Manuscript, template: WriterTemplate, settings: WriterPrintOptions,
                     images: WriterImageFolder? = nil) throws -> WriterPublication {
        let layout = WriterTypesetter(file: file, template: template, settings: settings, images: images)
        let data = UIGraphicsPDFRenderer(bounds: layout.paper).pdfData { context in
            layout.draw(in: context)
        }
        return try WriterPublication(bytes: data, imageCount: layout.imageCount)
    }
}

@MainActor
private final class WriterTypesetter {
    let file: Manuscript
    let template: WriterTemplate
    let settings: WriterPrintOptions
    let paper: CGRect
    private let margin: CGFloat
    private var baseline: CGFloat = 0
    private var page = 0
    private var headings = HeadingNumbers()
    private let images: WriterImageFolder?
    private(set) var imageCount = 0

    init(file: Manuscript, template: WriterTemplate, settings: WriterPrintOptions, images: WriterImageFolder?) {
        self.images = images
        self.file = file
        self.template = template
        self.settings = settings
        paper = CGRect(x: 0, y: 0, width: settings.paper.width, height: settings.paper.height)
        margin = settings.paper == .a5 ? 43 : 62
    }

    func draw(in context: UIGraphicsPDFRendererContext) {
        let blocks = Markdown.blocks(file.text)
        if settings.titlePage {
            context.beginPage()
            let title = blocks.first(where: { $0.kind == .title(1) })?.visibleText ?? file.stem
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            let attributes: [NSAttributedString.Key: Any] = [
                .font: font(size: 29, bold: true), .foregroundColor: UIColor.black, .paragraphStyle: style
            ]
            let box = CGRect(x: margin, y: paper.height * 0.34, width: paper.width - margin * 2, height: paper.height * 0.5)
            (title as NSString).draw(in: box, withAttributes: attributes)
        }
        nextPage(context)
        for block in blocks {
            if block.kind == .separator {
                if baseline < margin + 30 { nextPage(context) }
                context.cgContext.setFillColor(UIColor.lightGray.cgColor)
                let line = CGRect(x: margin, y: paper.height - baseline + 8, width: paper.width - margin * 2, height: 0.5)
                context.cgContext.fill(line)
                baseline -= 24
                continue
            }
            draw(block, in: context)
        }
    }

    private func nextPage(_ context: UIGraphicsPDFRendererContext) {
        page += 1
        context.beginPage()
        let attributes: [NSAttributedString.Key: Any] = [.font: font(size: 9), .foregroundColor: UIColor.gray]
        if settings.header {
            let style = NSMutableParagraphStyle()
            style.lineBreakMode = .byTruncatingTail
            let area = CGRect(x: margin, y: margin * 0.42, width: paper.width - margin * 2, height: 14)
            var header = attributes
            header[.paragraphStyle] = style
            (file.stem as NSString).draw(in: area, withAttributes: header)
        }
        if settings.pageNumbers {
            let label = "\(page)" as NSString
            let size = label.size(withAttributes: attributes)
            let point = CGPoint(x: paper.midX - size.width / 2, y: paper.height - margin * 0.62)
            label.draw(at: point, withAttributes: attributes)
        }
        baseline = paper.height - margin
    }

    private func placeImage(_ block: MarkdownBlock, in context: UIGraphicsPDFRendererContext) -> String? {
        guard block.kind == .paragraph, let reference = WriterImageReference(line: block.value),
              let image = WriterImageLoader.read(reference, from: images, pixels: 2_400),
              image.size.width > 0, image.size.height > 0 else { return nil }
        let available = paper.width - 2 * margin
        let scale = min(available / image.size.width, paper.height * 0.52 / image.size.height)
        let width = image.size.width * scale
        let height = image.size.height * scale
        let room = height + (reference.caption.isEmpty ? 14 : 42)
        if baseline - margin < room { nextPage(context) }
        image.draw(in: CGRect(x: paper.midX - width / 2, y: paper.height - baseline,
                              width: width, height: height))
        baseline -= height + (reference.caption.isEmpty ? 14 : 7)
        imageCount += 1
        return reference.caption
    }

    private func draw(_ block: MarkdownBlock, in context: UIGraphicsPDFRendererContext) {
        let caption = placeImage(block, in: context)
        if caption?.isEmpty == true { return }
        var size: CGFloat = caption == nil ? 13 : 11
        var indent: CGFloat = 0
        var spacing: CGFloat = 9
        var prefix = ""
        var heading = false
        switch block.kind {
        case .title(let level):
            heading = true
            size = level == 1 ? 25 : level == 2 ? 19 : 15
            if settings.numberHeadings { prefix = headings.next(level: level) + "   " }
            if baseline < paper.height - margin { baseline -= 10 }
        case .quote: indent = 19
        case .code: size = 11; indent = 9; spacing = 1
        case .task(let checked): prefix = checked ? "☑  " : "☐  "; spacing = 3
        case .bullet: prefix = "•  "; spacing = 3
        case .ordered(let marker): prefix = marker; spacing = 3
        case .paragraph, .separator: break
        }
        let output = NSMutableAttributedString(string: "")
        var links: [(NSRange, URL)] = []
        let runs: [WriterRun]
        if let caption { runs = [WriterRun(text: caption, italic: true)] }
        else { runs = (prefix.isEmpty ? [] : [WriterRun(text: prefix)]) + block.printRuns }
        for run in runs {
            let face = font(size: run.code ? min(size, 11.5) : size, bold: heading || run.bold,
                            italic: block.kind == .quote || run.italic, code: run.code)
            var attributes: [NSAttributedString.Key: Any] = [.font: face, .foregroundColor: UIColor.black]
            if run.struck { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if let url = run.destination {
                attributes[.foregroundColor] = UIColor(red: 0.05, green: 0.32, blue: 0.56, alpha: 1)
                attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
                links.append((NSRange(location: output.length, length: run.text.utf16.count), url))
            }
            output.append(NSAttributedString(string: run.text, attributes: attributes))
        }

        let width = paper.width - (margin + indent) * 2
        let lines = wrap(output, width: width)
        if lines.isEmpty { baseline -= size; return }
        let lineHeight = size * (template == .manuscript ? 1.7 : 1.38)
        let needed = heading ? lineHeight * CGFloat(lines.count) + 43 : lineHeight * CGFloat(min(lines.count, 2))
        if baseline - margin < needed && baseline < paper.height - margin { nextPage(context) }
        for (index, line) in lines.enumerated() {
            var ascent: CGFloat = 0
            var descent: CGFloat = 0
            _ = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
            let height = max(lineHeight, ascent + descent + 2)
            let minimum = lines.count - index == 2 && index > 0 ? height * 2 : height
            if baseline - minimum < margin { nextPage(context) }
            let centered = caption != nil || (heading && settings.centerHeadings)
            let offset = centered ? CGFloat(CTLineGetPenOffsetForFlush(line, 0.5, Double(width))) : 0
            let point = CGPoint(x: margin + indent + offset, y: baseline - ascent)
            let graphics = context.cgContext
            graphics.saveGState()
            graphics.translateBy(x: 0, y: paper.height)
            graphics.scaleBy(x: 1, y: -1)
            graphics.textMatrix = .identity
            graphics.textPosition = point
            CTLineDraw(line, graphics)
            graphics.restoreGState()

            let range = CTLineGetStringRange(line)
            let span = NSRange(location: range.location, length: range.length)
            for (target, url) in links {
                let visible = NSIntersectionRange(span, target)
                guard visible.length > 0 else { continue }
                let start = CTLineGetOffsetForStringIndex(line, visible.location, nil)
                let end = CTLineGetOffsetForStringIndex(line, NSMaxRange(visible), nil)
                let area = CGRect(x: point.x + min(start, end), y: point.y - descent,
                                  width: abs(end - start), height: ascent + descent)
                if !area.isEmpty { context.setURL(url, for: area) }
            }
            baseline -= height
        }
        baseline -= spacing
    }

    private func wrap(_ text: NSAttributedString, width: CGFloat) -> [CTLine] {
        let typesetter = CTTypesetterCreateWithAttributedString(text)
        var lines: [CTLine] = []
        var start = 0
        while start < text.length {
            var count = CTTypesetterSuggestLineBreak(typesetter, start, Double(width))
            if count < 1 { count = CTTypesetterSuggestClusterBreak(typesetter, start, Double(width)) }
            if count < 1 { count = (text.string as NSString).rangeOfComposedCharacterSequence(at: start).length }
            lines.append(CTTypesetterCreateLine(typesetter, CFRange(location: start, length: count)))
            start += count
        }
        return lines
    }

    private func font(size: CGFloat, bold: Bool = false, italic: Bool = false, code: Bool = false) -> UIFont {
        let base: UIFont
        if code || template == .manuscript {
            base = .monospacedSystemFont(ofSize: size, weight: bold ? .bold : .regular)
        } else if template == .classic, let serif = UIFont(name: "Georgia", size: size) {
            base = serif
        } else {
            base = .systemFont(ofSize: size, weight: bold ? .bold : .regular)
        }
        var traits = base.fontDescriptor.symbolicTraits
        if bold { traits.insert(.traitBold) }
        if italic { traits.insert(.traitItalic) }
        guard let descriptor = base.fontDescriptor.withSymbolicTraits(traits) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }
}
