import SwiftUI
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

struct ExportArtwork: View {
    let art: Artwork
    @State private var image: UIImage?
    @State private var format = ExportFormat.png
    @State private var document: FlatDocument?
    @State private var exporting = false
    @State private var error: String?
    @State private var copied = false
    @Environment(\.dismiss) private var dismiss

    private func prepare() {
        guard let image else { return }
        let data: Data?
        switch format {
        case .png: data = image.pngData()
        case .jpeg:
            let flat = PaintRenderer.image(art.size) { ctx in
                ctx.setFillColor(UIColor.white.cgColor)
                ctx.fill(art.bounds)
                image.draw(in:art.bounds)
            }
            data = flat.jpegData(compressionQuality:0.94)
        case .pdf:
            let page = art.bounds.applying(CGAffineTransform(scaleX:72/CGFloat(art.dpi),y:72/CGFloat(art.dpi)))
            data = UIGraphicsPDFRenderer(bounds:page).pdfData { context in
                context.beginPage()
                image.draw(in:page)
            }
        }
        guard let data else { error = "Couldn’t encode this artwork."; return }
        document = FlatDocument(data)
        exporting = true
    }

    var body: some View {
        NavigationStack {
            VStack(spacing:18) {
                if let image {
                    Image(uiImage:image).resizable().scaledToFit()
                        .shadow(color:.black.opacity(0.4),radius:12,y:5)
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        .accessibilityLabel(art.name)
                } else { ProgressView().frame(maxWidth:.infinity,maxHeight:.infinity) }
                VStack(spacing:4) {
                    Text(art.name).font(.headline)
                    Text("\(art.dimensions)   •   \(art.dpi) DPI").font(.subheadline).foregroundStyle(.secondary)
                }
                Picker("Format",selection:$format) {
                    ForEach(ExportFormat.allCases,id:\.self) { value in Text(value.rawValue).tag(value) }
                }.pickerStyle(.segmented)
                Button(action:prepare) {
                    Label("Save \(format.rawValue) to Files",systemImage:"square.and.arrow.up")
                        .frame(maxWidth:.infinity).padding(.vertical,5)
                }
                .buttonStyle(.borderedProminent).disabled(image == nil).accessibilityIdentifier("export-files")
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
            .task { image = PaintRenderer.composite(art) }
            .fileExporter(isPresented:$exporting,document:document,contentType:format.type,defaultFilename:art.name) { result in
                switch result {
                case .success: dismiss()
                case .failure(let failure): error = failure.localizedDescription
                }
            }
        }
    }
}
