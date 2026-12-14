import SwiftUI
import UniformTypeIdentifiers
import PhotosUI
import PDFKit
import Vision
import ImageIO

enum AttachmentReader {
    static func importFile(_ url: URL) throws -> ChatAttachment {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let resource = try url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
        if let count = resource.fileSize, count > ChatAttachment.maximumBytes { throw ChatError.size }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let bytes = try handle.read(upToCount: ChatAttachment.maximumBytes + 1) else { throw ChatError.missing }
        guard bytes.count <= ChatAttachment.maximumBytes else { throw ChatError.size }
        let name = url.lastPathComponent
        if resource.contentType?.conforms(to: .image) == true { return try image(bytes, name: name) }
        if resource.contentType?.conforms(to: .pdf) == true || url.pathExtension.lowercased() == "pdf" {
            guard let document = PDFDocument(data: bytes), !document.isLocked else { throw ChatError.format }
            var output = ""
            for i in 0..<document.pageCount {
                if let text = document.page(at: i)?.string { output += text + "\n" }
                guard output.utf8.count <= ChatAttachment.maximumBytes else { throw ChatError.size }
            }
            guard !output.trimmed.isEmpty else { throw ChatError.format }
            return ChatAttachment(name: name, body: output, size: bytes.count)
        }
        return try .text(bytes, name: name)
    }

    static func image(_ bytes: Data, name: String) throws -> ChatAttachment {
        guard bytes.count <= ChatAttachment.maximumBytes else { throw ChatError.size }
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { throw ChatError.format }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                         kCGImageSourceCreateThumbnailWithTransform: true,
                                         kCGImageSourceThumbnailMaxPixelSize: 1800]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { throw ChatError.format }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        guard !text.isEmpty else { throw ChatError.format }
        let small = UIImage(cgImage: image).preparingThumbnail(of: CGSize(width: 240, height: 240))
        return ChatAttachment(name: name, body: text, size: bytes.count, thumbnail: small?.jpegData(compressionQuality: 0.75))
    }
}

struct AttachmentChip: View {
    @EnvironmentObject private var desk: ChatDesk
    let item: ChatAttachment
    let removable: Bool

    var body: some View {
        HStack(spacing: 9) {
            Button { desk.panel = .file(item) } label: {
                HStack(spacing: 8) {
                    if let data = item.thumbnail, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill().frame(width: 40, height: 40).clipped()
                    } else {
                        Image(systemName: "doc.text").font(.title3).foregroundStyle(Clay.coral)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.name).font(.subheadline.weight(.medium)).lineLimit(1).truncationMode(.middle)
                        Text(ByteCountFormatter.string(fromByteCount: Int64(item.size), countStyle: .file))
                            .font(.caption).foregroundStyle(Clay.quiet)
                    }
                }
            }.accessibilityIdentifier("file." + item.name)
            if removable {
                Button {
                    desk.edit { $0.draft.files.removeAll { $0.id == item.id } }
                } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Clay.quiet).frame(width: 27, height: 34) }
                    .accessibilityIdentifier("remove." + item.name).accessibilityLabel("Remove " + item.name)
            }
        }.padding(11).background(Clay.card, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.primary.opacity(0.11)))
    }
}

struct AttachmentPanel: View {
    @EnvironmentObject private var desk: ChatDesk
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var photo: PhotosPickerItem?
    @State private var reading = false
    @State private var failure: String?
    private var types: [UTType] {
        [.plainText, .text, .commaSeparatedText, .json, .pdf, .image, UTType(filenameExtension: "md") ?? .plainText]
    }

    var body: some View {
        NavigationStack {
            List {
                if reading { ProgressView("Reading on this device…") }
                Section {
                    Button("Choose a file", systemImage: "folder") { picking = true }.accessibilityIdentifier("files.choose")
                    PhotosPicker(selection: $photo, matching: .images) { Label("Read text from a photo", systemImage: "photo") }
                    Button("Tools", systemImage: "slider.horizontal.3") { desk.panel = .tools }.accessibilityIdentifier("files.tools")
                } footer: {
                    Text("Up to four files, 2 MB each. Only extracted text and a small preview are saved for photos.")
                }
                if desk.book.name == "Demo workspace" || desk.sample {
                    Section("Example documents") {
                        ForEach([ChatAttachment.fieldNotes, .readingList]) { item in
                            Button(item.name, systemImage: "doc.text") { add(item) }.accessibilityIdentifier("sample." + item.name)
                        }
                        Button("Large sample · 3 MB", systemImage: "doc") {
                            do { add(try .text(Data(repeating: 65, count: 3 * 1024 * 1024), name: "Large file.txt")) }
                            catch { failure = error.localizedDescription }
                        }.accessibilityIdentifier("sample.large")
                    }
                }
            }.disabled(reading).navigationTitle("Add to chat").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Cancel") { dismiss() }.accessibilityIdentifier("files.cancel").disabled(reading) }
                .alert("Couldn’t attach file", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: { Text(failure ?? "") }
                .fileImporter(isPresented: $picking, allowedContentTypes: types) { result in
                    Task { @MainActor in
                        reading = true
                        defer { reading = false }
                        do {
                            let url = try result.get()
                            let file = try await Task.detached { try AttachmentReader.importFile(url) }.value
                            add(file)
                        } catch CocoaError.userCancelled {}
                        catch { failure = error.localizedDescription }
                    }
                }
                .task(id: photo) {
                    guard let photo else { return }
                    reading = true
                    defer { reading = false }
                    do {
                        guard let bytes = try await photo.loadTransferable(type: Data.self) else { throw ChatError.missing }
                        let file = try await Task.detached { try AttachmentReader.image(bytes, name: "Photo") }.value
                        try Task.checkCancellation()
                        add(file)
                    } catch is CancellationError {}
                    catch { failure = error.localizedDescription }
                }
        }.interactiveDismissDisabled(reading).presentationDetents([.height(510), .large])
    }

    private func add(_ item: ChatAttachment) {
        do { try desk.attach(item); dismiss() }
        catch { failure = error.localizedDescription }
    }
}

struct FilePreview: View {
    @Environment(\.dismiss) private var dismiss
    let file: ChatAttachment
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let data = file.thumbnail, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 210)
                    }
                    Text(verbatim: file.body).textSelection(.enabled).font(.system(size: 17, design: .serif))
                        .lineSpacing(6).frame(maxWidth: .infinity, alignment: .leading).accessibilityIdentifier("file.text")
                }.padding(20)
            }.navigationTitle(file.name).navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Close") { dismiss() }.accessibilityIdentifier("file.close") }
        }
    }
}
