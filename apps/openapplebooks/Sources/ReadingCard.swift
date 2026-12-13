import SwiftUI
import CoreImage.CIFilterBuiltins
import VisionKit
import AVFoundation

/// Only a small, exact set of public catalog identifiers can be shared. Scanning never opens URLs.
enum ReadingCard {
    static func code(_ book: Book) -> String? {
        guard book.imported == nil, Book.catalog.contains(book), book.kind == .ebook else { return nil }
        return "BOOK-" + book.id.uppercased()
    }

    static func resolve(_ text: String) -> Book? {
        guard text.utf8.count <= 48 else { return nil }
        let key = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return Book.catalog.first { code($0) == key }
    }

    static func image(_ book: Book) -> UIImage? {
        guard let id = code(book) else { return nil }
        let qr = CIFilter.qrCodeGenerator()
        qr.message = Data(id.utf8)
        qr.correctionLevel = "M"
        guard let source = qr.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)) else { return nil }
        let white = CIImage(color: .white).cropped(to: source.extent.insetBy(dx: -40, dy: -40))
        guard let out = CIContext().createCGImage(source.composited(over: white), from: white.extent) else { return nil }
        return UIImage(cgImage: out)
    }
}

private struct BookCamera: UIViewControllerRepresentable {
    let read: (String) -> Void
    let failed: () -> Void

    class Handler: NSObject, DataScannerViewControllerDelegate {
        let parent: BookCamera
        init(_ parent: BookCamera) { self.parent = parent }
        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            for item in addedItems {
                if case .barcode(let value) = item, let code = value.payloadStringValue {
                    parent.read(code)
                    if ReadingCard.resolve(code) != nil { dataScanner.stopScanning(); break }
                }
            }
        }
        func dataScanner(_ dataScanner: DataScannerViewController,
                         becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            parent.failed()
        }
    }

    func makeCoordinator() -> Handler { Handler(self) }
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let camera = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
            qualityLevel: .balanced, recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true, isGuidanceEnabled: true, isHighlightingEnabled: true)
        camera.delegate = context.coordinator
        Task { @MainActor in
            do { try camera.startScanning() }
            catch { failed() }
        }
        return camera
    }
    func updateUIViewController(_ uiViewController: DataScannerViewController, context: Context) {}
    static func dismantleUIViewController(_ camera: DataScannerViewController, coordinator: Handler) {
        camera.stopScanning()
        camera.delegate = nil
    }
}

struct ReadingCardScreen: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var code = ""
    @State private var manual = false
    @State private var scanning = false
    @State private var denied = false
    @State private var samplePrompt = false
    @State private var candidate: Book?
    @State private var error: String?
    @State private var shared: Book?
    @State private var requesting = false

    private var example: Book { Book.catalog.first { $0.id == "pride" }! }

    var body: some View {
        NavigationStack {
            Group {
                if let candidate {
                    confirmation(candidate)
                } else if scanning {
                    scanner
                } else {
                    welcome
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }.accessibilityIdentifier("card.close")
                }
            }
        }
        .alert("Try the example scanner?", isPresented: $samplePrompt) {
            Button("Use Example") { scanning = true }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The test library uses a book card instead of a camera feed.") }
        .sheet(item: $shared) { title in
            NavigationStack {
                VStack(spacing: 12) {
                    if let image = ReadingCard.image(title), let value = ReadingCard.code(title) {
                        Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
                            .frame(maxWidth: 260).accessibilityLabel("QR code for " + title.title)
                        Text(title.title).font(.system(.title2, design: .serif, weight: .bold))
                        Text(value).monospaced().textSelection(.enabled)
                        ShareLink(item: value, subject: Text(title.title)) {
                            Label("Share Book Code", systemImage: "square.and.arrow.up")
                        }.buttonStyle(.bordered)
                    }
                }.multilineTextAlignment(.center).padding()
                    .toolbar { ToolbarItem(placement: .confirmationAction) { CloseButton() } }
            }
        }
        .onChange(of: phase) { _, value in if value == .background { scanning = false } }
    }

    private var welcome: some View {
        ScrollView {
            VStack(spacing: 17) {
                HStack(spacing: -20) {
                    ForEach(Array(Book.catalog.prefix(3).enumerated()), id: \.offset) { i, book in
                        Cover(book: book, width: 88)
                            .rotationEffect(.degrees(Double(i - 1) * 11))
                            .offset(y: i == 1 ? -10 : 0)
                    }
                }.padding(.vertical, 34)
                Text("Open a book card").font(.system(.title, design: .serif, weight: .bold))
                Text("Use a code from another OpenAppleBooks reader to find a free edition. Only codes beginning with BOOK- are accepted.")
                    .foregroundStyle(.secondary)
                if manual {
                    TextField("BOOK-PRIDE", text: $code).textInputAutocapitalization(.characters)
                        .autocorrectionDisabled().textFieldStyle(.roundedBorder)
                        .submitLabel(.search).onSubmit { resolve(code) }
                        .accessibilityIdentifier("card.code")
                        .onChange(of: code) { _, value in
                            if value.count > 48 { code = String(value.prefix(48)) }
                        }
                    primary("Find Book", key: "card.lookup") { resolve(code) }
                        .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } else {
                    primary("Use Camera", key: "card.camera") { request() }.disabled(requesting)
                    Button("Enter Code Manually") { manual = true; error = nil }
                        .accessibilityIdentifier("card.manual")
                }
                if let error { Text(error).font(.callout).foregroundStyle(.red).accessibilityIdentifier("card.error") }
                if denied {
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
                Menu("Create a Book Card") {
                    ForEach(shelf.ebooks) { book in
                        Button(book.title) { shared = book }
                    }
                }.accessibilityIdentifier("card.share")
            }.multilineTextAlignment(.center).padding(.horizontal, 34).padding(.bottom)
        }
    }

    private var scanner: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()
            if Bookshelf.isStudying {
                VStack(spacing: 22) {
                    if let image = ReadingCard.image(example) {
                        Image(uiImage: image).interpolation(.none).resizable().scaledToFit()
                            .frame(maxWidth: 218).accessibilityLabel("Example reading card")
                    }
                    Button("Read Example Card") {
                        if let value = ReadingCard.code(example) { resolve(value) }
                    }.buttonStyle(.borderedProminent).tint(.white).foregroundStyle(.black)
                        .accessibilityIdentifier("card.example")
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                BookCamera(read: resolve, failed: unavailable).ignoresSafeArea()
            } else {
                ProgressView().onAppear { unavailable() }
            }
            VStack(spacing: 12) {
                if let error { Text(error).font(.caption) }
                Button("Enter Code Manually") { scanning = false; manual = true; error = nil }
                    .padding().accessibilityIdentifier("card.type")
            }.frame(maxWidth: .infinity).background(.regularMaterial)
        }
    }

    private func confirmation(_ book: Book) -> some View {
        VStack(spacing: 18) {
            Cover(book: book, width: 165)
            Text(book.title).font(.system(.title, design: .serif, weight: .bold))
            Text(book.author).foregroundStyle(.secondary)
            primary(shelf.owns(book) ? "In Your Library" : "Add to Library", key: "card.add") {
                shelf.acquire(book)
                dismiss()
            }.disabled(shelf.owns(book))
            Button("Look Up Another Book") {
                candidate = nil; manual = false; scanning = false; code = ""; error = nil
            }
        }.multilineTextAlignment(.center).padding(28)
    }

    private func primary(_ name: String, key: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name).font(.headline).foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity, minHeight: 50).background(Color.primary, in: Capsule())
        }.buttonStyle(.plain).accessibilityIdentifier(key)
    }

    private func resolve(_ raw: String) {
        guard let book = ReadingCard.resolve(raw) else {
            error = "That code doesn’t match a free edition in this catalog."
            return
        }
        scanning = false
        code = ""
        error = nil
        candidate = book
    }

    private func unavailable() {
        error = "The scanner isn’t available. You can enter the book code below."
        manual = true
        scanning = false
    }

    private func request() {
        error = nil
        if Bookshelf.isStudying { samplePrompt = true; return }
        guard DataScannerViewController.isSupported else { unavailable(); return }
        requesting = true
        Task {
            let ok = await AVCaptureDevice.requestAccess(for: .video)
            requesting = false
            denied = !ok
            guard ok && DataScannerViewController.isAvailable else { unavailable(); return }
            scanning = true
        }
    }
}
