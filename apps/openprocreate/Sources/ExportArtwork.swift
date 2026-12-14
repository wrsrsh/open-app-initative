import SwiftUI
import PDFKit
import UniformTypeIdentifiers

private enum ExportFormat: String, CaseIterable {
    case png = "PNG"
    case jpeg = "JPEG"
    case pdf = "PDF"
    var type: UTType {
        switch self {
        case .png: .png
        case .jpeg: .jpeg
        case .pdf: .pdf
        }
    }
}

private struct FlatDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.png,.jpeg,.pdf] }
    var bytes: Data

    init(_ bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else { throw CocoaError(.fileReadUnknown) }
        bytes = contents
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents:bytes)
    }
}

/// Preview the encoded bytes that will be handed to Files. Reject a partial
/// encode, changed dimensions or an unreadable PDF before presenting a save.
private struct EncodedArtwork {
    let document: FlatDocument
    let format: ExportFormat
    let preview: UIImage
    let summary: String
    var fileSize: String {
        ByteCountFormatter.string(fromByteCount:Int64(document.bytes.count),countStyle:.file)
    }

    init?(_ image: UIImage, artwork: Artwork, format: ExportFormat) {
        self.format = format
        let art = artwork
        if format == .pdf {
            let scale = 72 / CGFloat(art.dpi)
            let bounds = art.bounds.applying(CGAffineTransform(scaleX:scale,y:scale))
            let bytes = UIGraphicsPDFRenderer(bounds:bounds).pdfData { context in
                context.beginPage()
                image.draw(in:bounds)
            }
            guard let pdf = PDFDocument(data:bytes),pdf.pageCount == 1,let page = pdf.page(at:0) else { return nil }
            let size = page.bounds(for:.mediaBox).size
            guard abs(size.width-bounds.width) < 1, abs(size.height-bounds.height) < 1 else { return nil }
            let ratio = min(1,1400/max(art.size.width,art.size.height))
            preview = page.thumbnail(of:CGSize(width:art.size.width*ratio,height:art.size.height*ratio),for:.mediaBox)
            document = FlatDocument(bytes)
            summary = "PDF · 1 page · \(art.dpi) DPI"
            return
        }

        let data: Data?
        if format == .png {
            data = image.pngData()
        } else {
            let opaque = PaintRenderer.image(art.size) { context in
                context.setFillColor(UIColor.white.cgColor)
                context.fill(art.bounds)
                image.draw(in:art.bounds)
            }
            data = opaque.jpegData(compressionQuality:0.94)
        }
        guard let bytes = data, let decoded = UIImage(data:bytes), let pixels = decoded.cgImage,
              pixels.width == art.width, pixels.height == art.height else { return nil }
        preview = decoded
        document = FlatDocument(bytes)
        let channels: String
        switch pixels.alphaInfo {
        case .premultipliedLast,.premultipliedFirst,.first,.last,.alphaOnly: channels = "RGBA"
        default: channels = "RGB"
        }
        summary = "\(format.rawValue) · \(pixels.width) × \(pixels.height) px · \(channels)"
    }
}

private struct AlphaGrid: View {
    var body: some View {
        Canvas { context,size in
            context.fill(Path(CGRect(origin:.zero,size:size)),with:.color(Color(white:0.55)))
            let step = 13.0
            var cells = Path()
            for y in 0..<Int(ceil(size.height/step)) {
                for x in 0..<Int(ceil(size.width/step)) where (x+y).isMultiple(of:2) {
                    cells.addRect(CGRect(x:Double(x)*step,y:Double(y)*step,width:step,height:step))
                }
            }
            context.fill(cells,with:.color(Color(white:0.67)))
        }
        .accessibilityHidden(true)
    }
}

struct ExportArtwork: View {
    let art: Artwork
    @State private var image: UIImage?
    @State private var format = ExportFormat.png
    @State private var encoded: EncodedArtwork?
    @State private var exporting = false
    @State private var error: String?
    @State private var copied = false
    @Environment(\.dismiss) private var dismiss

    private var ready: EncodedArtwork? { encoded?.format == format ? encoded : nil }

    private func prepare() async {
        let requested = format
        error = nil
        encoded = nil
        await Task.yield()
        guard !Task.isCancelled else { return }
        let source = image ?? PaintRenderer.composite(art)
        image = source
        let result = autoreleasepool { EncodedArtwork(source,artwork:art,format:requested) }
        guard !Task.isCancelled, requested == format else { return }
        encoded = result
        if result == nil { error = "Couldn’t prepare this file. Choose another format or try again." }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing:18) {
                if let ready {
                    Image(uiImage:ready.preview).resizable().scaledToFit()
                        .background { if format == .png && art.paper == nil { AlphaGrid() } }
                        .shadow(color:.black.opacity(0.4),radius:12,y:5)
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        .accessibilityLabel(art.name)
                } else if error == nil {
                    ProgressView("Preparing \(format.rawValue)…").frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    Button("Try again") { Task { await prepare() } }
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                }
                VStack(spacing:4) {
                    Text(art.name).font(.headline)
                    if let ready {
                        Text(ready.summary).font(.subheadline).lineLimit(1).minimumScaleFactor(0.77)
                            .accessibilityIdentifier("export-properties")
                        Text(ready.fileSize).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                Picker("Format",selection:$format) {
                    ForEach(ExportFormat.allCases,id:\.self) { value in Text(value.rawValue).tag(value) }
                }.pickerStyle(.segmented)
                Button { exporting = true } label: {
                    Label("Save \(format.rawValue) to Files",systemImage:"square.and.arrow.up")
                        .frame(maxWidth:.infinity).padding(.vertical,5)
                }
                .buttonStyle(.borderedProminent).disabled(ready == nil).accessibilityIdentifier("export-files")
                Button {
                    UIPasteboard.general.image = image
                    copied = true
                } label: { Label(copied ? "Copied" : "Copy canvas",systemImage:copied ? "checkmark" : "doc.on.doc") }
                .disabled(image == nil).accessibilityIdentifier("export-copy")
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
            }
            .padding(22)
            .navigationTitle("Share artwork").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("export-done")
                }
            }
            .task(id:format) { await prepare() }
            .fileExporter(isPresented:$exporting,document:ready?.document,contentType:format.type,defaultFilename:art.name) { result in
                switch result {
                case .success: dismiss()
                case .failure(let failure): error = failure.localizedDescription
                }
            }
        }
    }
}
