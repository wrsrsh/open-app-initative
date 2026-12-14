import SwiftUI
import AVFoundation
import VisionKit
import UniformTypeIdentifiers
import CoreLocation

private enum CaptureTool: String, CaseIterable {
    case text = "Text", camera = "Camera", roll = "Photo Roll", file = "File"
    case document = "Scan Doc", code = "Code", audio = "Audio Recording", speech = "Transcribe"
    case paste = "Paste", scan = "Scan Text", location = "Location"
    var icon: String {
        switch self {
        case .text: "textformat"
        case .camera: "camera"
        case .roll: "photo.fill"
        case .file: "doc.badge.plus"
        case .document: "doc.viewfinder"
        case .code: "qrcode"
        case .audio: "waveform"
        case .speech: "text.bubble"
        case .paste: "doc.on.clipboard.fill"
        case .scan: "text.viewfinder"
        case .location: "location"
        }
    }
}

struct MuseCaptureMenu: View {
    let library: MuseLibrary
    @State private var locator = NoteLocator()
    @State private var warning: String?
    @AppStorage(ProcessInfo.processInfo.arguments.contains("-checkpoints") ? "MuseCaptureOrder-Test" : "MuseCaptureOrder") private var order = ""
    @State private var hover: CaptureTool?
    private var tools: [CaptureTool] {
        let sorted = order.split(separator:"|").compactMap { CaptureTool(rawValue:String($0)) }
        return sorted + CaptureTool.allCases.filter { !sorted.contains($0) }
    }

    var body: some View {
        VStack(spacing:13) {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:3),spacing:6) {
                ForEach(tools,id:\.self) { tool in
                    Button { select(tool) } label: {
                        VStack(spacing:6) {
                            Image(systemName:tool.icon).font(.system(size:23,weight:.regular))
                            Text(tool.rawValue).font(.system(size:12,weight:.medium)).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth:.infinity,minHeight:65)
                        .foregroundStyle(.blue)
                        .background(.blue.opacity(hover == tool ? 0.18 : 0.055),in:RoundedRectangle(cornerRadius:7))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("capture-"+tool.rawValue)
                    .draggable(tool.rawValue)
                    .dropDestination(for:String.self) { values,_ in
                        guard let raw = values.first, let source = CaptureTool(rawValue:raw), source != tool else { return false }
                        var list = tools
                        guard let target = list.firstIndex(of:tool) else { return false }
                        list.removeAll { $0 == source }
                        list.insert(source,at:min(target,list.count))
                        order = list.map(\.rawValue).joined(separator:"|")
                        return true
                    } isTargeted: { over in hover = over ? tool : nil }
                }
            }
            if let warning { Text(warning).foregroundStyle(.red).font(.footnote) }
            else { Text("Press and hold to reorder").font(.footnote).foregroundStyle(.secondary) }
        }
        .padding(.horizontal,15).padding(.vertical,19)
        .presentationDetents([.height(378)])
        .presentationDragIndicator(.visible)
    }

    private func select(_ tool: CaptureTool) {
        switch tool {
        case .text:
            if library.page == .outbox { library.sheet = nil; library.composing = true }
            else { library.sheet = .text(nil) }
        case .camera: library.sheet = .scan(.photo)
        case .document: library.sheet = .scan(.document)
        case .code: library.sheet = .scan(.code)
        case .scan: library.sheet = .scan(.text)
        case .roll, .file:
            library.sheet = nil
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(360))
                if tool == .roll { library.wantsPhoto = true } else { library.wantsFile = true }
            }
        case .audio, .speech: library.sheet = .record(tool == .speech)
        case .paste:
            if let text = UIPasteboard.general.string, !text.isEmpty { library.submitText(text) }
            else if let bytes = UIPasteboard.general.image?.pngData() {
                library.accept(MuseDelivery(kind:.image,name:"Pasted image",type:UTType.png.identifier,bytes:bytes))
            } else { warning = "No text or image on the clipboard." }
        case .location:
            locator.request { result in
                switch result {
                case .success(let coordinate):
                    let text = String(format:"https://maps.apple.com/?ll=%.6f,%.6f",locale:Locale(identifier:"en_US_POSIX"),
                                      coordinate.latitude,coordinate.longitude)
                    library.accept(MuseDelivery(kind:.link,name:"Saved location",text:text,type:UTType.url.identifier))
                case .failure: warning = "Location is unavailable. Check Location Services in Settings."
                }
            }
        }
    }
}

@MainActor private final class NoteLocator: NSObject, @MainActor CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var pending: ((Result<CLLocationCoordinate2D,Error>) -> Void)?

    func request(_ completion: @escaping (Result<CLLocationCoordinate2D,Error>) -> Void) {
        pending = completion
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        else { locationManagerDidChangeAuthorization(manager) }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pending != nil else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways,.authorizedWhenInUse: manager.requestLocation()
        case .denied,.restricted: finish(.failure(CLError(.denied)))
        default: break
        }
    }

    func locationManager(_ manager: CLLocationManager,didUpdateLocations locations: [CLLocation]) {
        if let latest = locations.last { finish(.success(latest.coordinate)) }
        else { finish(.failure(CLError(.locationUnknown))) }
    }
    func locationManager(_ manager: CLLocationManager,didFailWithError error: Error) { finish(.failure(error)) }
    private func finish(_ value: Result<CLLocationCoordinate2D,Error>) { let callback = pending; pending = nil; callback?(value) }
}

struct MuseScanner: View {
    let library: MuseLibrary
    let mode: ScanMode
    @State private var ready = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Group {
                if let problem {
                    ContentUnavailableView("Camera unavailable",systemImage:"camera",description:Text(problem))
                } else if ready {
                    ScanController(mode:mode) { delivery in
                        if let delivery { library.accept(delivery) }
                        else { library.sheet = nil }
                    } fail: { text in problem = text }
                } else { ProgressView() }
            }
            .navigationTitle(mode == .code || mode == .text ? "Tap a highlighted result" : "Capture")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Close") { library.sheet = nil }.accessibilityIdentifier("scan-close") }
        }
        .task {
            switch mode {
            case .photo where !UIImagePickerController.isSourceTypeAvailable(.camera):
                problem = "No camera is connected to this device."
                return
            case .document where !VNDocumentCameraViewController.isSupported:
                problem = "Document scanning is unavailable on this device."
                return
            case .code, .text:
                if !DataScannerViewController.isSupported { problem = "Live scanning requires a supported camera."; return }
            default: break
            }
            guard await AVCaptureDevice.requestAccess(for:.video) else {
                problem = "Allow camera access in Settings to capture an image."
                return
            }
            if (mode == .code || mode == .text) && !DataScannerViewController.isAvailable {
                problem = "Live scanning is unavailable right now."
            } else { ready = true }
        }
    }
}

private struct ScanController: UIViewControllerRepresentable {
    let mode: ScanMode
    let finish: (MuseDelivery?) -> Void
    let fail: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIViewController {
        switch mode {
        case .photo:
            let camera = UIImagePickerController()
            camera.sourceType = .camera
            camera.delegate = context.coordinator
            return camera
        case .document:
            let camera = VNDocumentCameraViewController()
            camera.delegate = context.coordinator
            return camera
        case .text,.code:
            let target: DataScannerViewController.RecognizedDataType = mode == .text ? .text() : .barcode()
            let scanner = DataScannerViewController(recognizedDataTypes:[target],qualityLevel:.balanced,
                                                    recognizesMultipleItems:true,isHighlightingEnabled:true)
            scanner.delegate = context.coordinator
            Task { @MainActor in
                do { try scanner.startScanning() }
                catch { fail(error.localizedDescription) }
            }
            return scanner
        }
    }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
    static func dismantleUIViewController(_ controller: UIViewController, coordinator: Coordinator) {
        (controller as? DataScannerViewController)?.stopScanning()
    }

    @MainActor final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate,
                                        @MainActor VNDocumentCameraViewControllerDelegate, DataScannerViewControllerDelegate {
        let parent: ScanController
        init(_ parent: ScanController) { self.parent = parent }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.finish(nil) }
        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey:Any]) {
            guard let picture = info[.originalImage] as? UIImage, let data = picture.jpegData(compressionQuality:0.93) else {
                parent.fail("Couldn’t process that photo.")
                return
            }
            parent.finish(MuseDelivery(kind:.image,name:"Camera",type:UTType.jpeg.identifier,bytes:data))
        }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { parent.finish(nil) }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController,didFailWithError error: Error) {
            parent.fail(error.localizedDescription)
        }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController,didFinishWith scan: VNDocumentCameraScan) {
            let bounds = CGRect(x:0,y:0,width:612,height:792)
            let data = UIGraphicsPDFRenderer(bounds:bounds).pdfData { context in
                for i in 0..<scan.pageCount {
                    let page = scan.imageOfPage(at:i)
                    let s = min(bounds.width/page.size.width,bounds.height/page.size.height)
                    let w = page.size.width*s, h = page.size.height*s
                    context.beginPage()
                    page.draw(in:CGRect(x:(bounds.width-w)/2,y:(bounds.height-h)/2,width:w,height:h))
                }
            }
            parent.finish(MuseDelivery(kind:.pdf,name:"Scanned document",type:UTType.pdf.identifier,bytes:data))
        }
        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            let value: String
            switch item {
            case .text(let text): value = text.transcript
            case .barcode(let code): value = code.payloadStringValue ?? ""
            @unknown default: return
            }
            guard !value.isEmpty else { return }
            let web = value.hasPrefix("https://") || value.hasPrefix("http://")
            dataScanner.stopScanning()
            parent.finish(MuseDelivery(kind:web ? .link : .text,name:String(value.prefix(70)),text:value))
        }
        func dataScanner(_ dataScanner: DataScannerViewController,
                         becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            parent.fail(error.localizedDescription)
        }
    }
}
