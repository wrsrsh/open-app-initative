import SwiftUI
import UniformTypeIdentifiers

/// The example is written to an ordinary temporary file and then goes through
/// exactly the same validation and durable copy as an item chosen in Files.
struct DocumentImport: View {
    let library: MuseLibrary
    @State private var browsing = false
    @State private var failure: String?
    @State private var working = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        failure = nil
                        browsing = true
                    } label: {
                        Label("Browse Files", systemImage: "folder")
                            .frame(minHeight: 38)
                    }
                    .accessibilityIdentifier("document-browse")
                } footer: {
                    Text("OpenMuse saves a private copy on this device. Each file can be up to 64 MB.")
                }
                Section("Example document") {
                    Button {
                        importExample()
                    } label: {
                        HStack(spacing: 13) {
                            FinchPlate().frame(width: 76, height: 58)
                                .clipShape(.rect(cornerRadius: 4))
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(.secondary.opacity(0.22)))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(Notebook.fileName).font(.body.weight(.medium)).foregroundStyle(.primary)
                                Text("PDF  ·  2 pages").font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if working { ProgressView() } else { Image(systemName: "plus.circle") }
                        }
                        .padding(.vertical, 3)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Import " + Notebook.fileName)
                    .accessibilityIdentifier("document-example")
                }
                if let failure {
                    Text(failure).font(.footnote).foregroundStyle(.red)
                        .accessibilityIdentifier("document-error")
                }
            }
            .disabled(working)
            .navigationTitle("Import a document")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { library.wantsFile = false }
                        .accessibilityIdentifier("document-cancel")
                }
            }
            .fileImporter(isPresented: $browsing, allowedContentTypes: [.item]) { result in
                do {
                    try library.acceptFile(result.get())
                    library.wantsFile = false
                } catch let error as CocoaError where error.code == .userCancelled {
                    return
                } catch {
                    failure = "Couldn’t open that file. " + error.localizedDescription
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func importExample() {
        guard !working else { return }
        failure = nil
        working = true
        defer { working = false }
        let directory = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: directory) }
            let file = directory.appendingPathComponent(Notebook.fileName)
            try Notebook.write(to: file)
            try library.acceptFile(file)
            library.wantsFile = false
        } catch {
            failure = "Couldn’t import the example. " + error.localizedDescription
        }
    }
}

@MainActor private enum Notebook {
    static let fileName = "Coast notebook.pdf"

    private static func printImage<V: View>(_ view: V, width: CGFloat, height: CGFloat) throws -> UIImage {
        let renderer = ImageRenderer(content: view.frame(width: width, height: height)
            .background(.white).environment(\.colorScheme, .light))
        renderer.scale = 2
        guard let sheet = renderer.uiImage else { throw CocoaError(.fileWriteUnknown) }
        return sheet
    }

    static func write(to file: URL) throws {
        let article = try printImage(FieldPaper(), width: 500, height: 645)
        let profiles = try printImage(FinchPlate(), width: 340, height: 262)
        let table = try printImage(MeasurementPlate(), width: 435, height: 307.7)
        let sheet = CGRect(x: 0, y: 0, width: 500, height: 695)
        try UIGraphicsPDFRenderer(bounds: sheet).writePDF(to: file) { context in
            func line(_ text: String, y: CGFloat, font: UIFont) {
                let style: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black]
                (text as NSString).draw(at: CGPoint(x: 30, y: y), withAttributes: style)
            }
            context.beginPage()
            article.draw(in: CGRect(x: 0, y: 0, width: 500, height: 645))
            line("01     /     Habitat notes and questions", y: 653, font: .systemFont(ofSize: 12, weight: .medium))
            context.beginPage()
            line("COASTAL SURVEY      /      RECORDING SHEET", y: 27, font: .systemFont(ofSize: 10, weight: .semibold))
            line("Bill profiles and measurements", y: 50, font: .boldSystemFont(ofSize: 24))
            profiles.draw(in: CGRect(x: 80, y: 93, width: 340, height: 262))
            table.draw(in: CGRect(x: 32, y: 345, width: 435, height: 307.7))
            line("02     /     Compare curvature, width and depth", y: 653, font: .systemFont(ofSize: 12, weight: .medium))
        }
    }
}
