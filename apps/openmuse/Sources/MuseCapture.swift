import SwiftUI
import AVFoundation
import VisionKit
import UniformTypeIdentifiers
import CoreLocation
import Speech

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

struct VoiceMemo: View {
    let library: MuseLibrary
    let transcribe: Bool
    @State private var visible = false
    @State private var recorder: AVAudioRecorder?
    @State private var file = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString+".m4a")
    @State private var recognition: SFSpeechRecognitionTask?
    @State private var started: Date?
    @State private var pending = false
    @State private var error: String?
    @State private var transcript = ""
    @State private var recorded = false
    @State private var level = 0.0
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            VStack(spacing:21) {
                if let started {
                    Text(started,style:.timer).font(.system(size:41,weight:.light,design:.monospaced))
                    ProgressView(value:level).padding(.horizontal,22)
                } else {
                    Image(systemName:transcribe ? "text.bubble" : "waveform")
                        .font(.system(size:62)).foregroundStyle(Color.museAccent(library.workspace.dark))
                }
                Text(transcribe ? "Transcription runs on this device." : "Audio stays in your workspace.")
                    .font(.subheadline).foregroundStyle(.secondary)
                if !transcript.isEmpty { TextEditor(text:$transcript).frame(minHeight:90,maxHeight:170) }
                if let error { Text(error).font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center) }
                if pending { ProgressView() }
                else if started != nil {
                    Button("Stop",systemImage:"stop.fill") { stop() }.buttonStyle(.borderedProminent).tint(.red)
                } else if recorded {
                    Button("Keep voice memo") { accept() }.buttonStyle(.borderedProminent)
                    if !transcript.isEmpty { Button("Keep text only") { library.submitText(transcript) } }
                    Button("Record again") { Task { await record() } }
                } else {
                    Button("Record",systemImage:"mic.fill") { Task { await record() } }
                        .buttonStyle(.borderedProminent).accessibilityIdentifier("memo-record")
                }
            }.padding(24)
            .navigationTitle(transcribe ? "Transcribe" : "Audio recording").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("Cancel") { library.sheet = nil }.accessibilityIdentifier("memo-cancel")
                }
            }
        }
        .presentationDetents([.medium,.large])
        .interactiveDismissDisabled(started != nil)
        .onAppear { visible = true }
        .onDisappear { visible = false; cleanup() }
        .onChange(of:phase) { _,next in if next == .background && started != nil { stop() } }
        .task(id:started) {
            guard started != nil else { return }
            while let recorder, !Task.isCancelled {
                do { try await Task.sleep(for:.milliseconds(90)) } catch { return }
                if !recorder.isRecording { stop(); return }
                recorder.updateMeters()
                level = min(1,max(0,(Double(recorder.averagePower(forChannel:0))+55)/55))
            }
        }
    }

    @MainActor private func record() async {
        pending = true
        defer { pending = false }
        error = nil
        transcript = ""
        guard await AVAudioApplication.requestRecordPermission() else {
            error = "Allow microphone access in Settings before recording."
            return
        }
        guard visible, !Task.isCancelled else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord,mode:.default,options:[.defaultToSpeaker])
            try session.setActive(true)
            let settings: [String:Any] = [AVFormatIDKey:kAudioFormatMPEG4AAC,AVSampleRateKey:44100,
                                          AVNumberOfChannelsKey:1,AVEncoderBitRateKey:96000]
            let recorder = try AVAudioRecorder(url:file,settings:settings)
            recorder.isMeteringEnabled = true
            guard recorder.record(forDuration:600) else { throw CocoaError(.fileWriteUnknown) }
            self.recorder = recorder
            recorded = false
            started = Date()
        } catch {
            self.error = error.localizedDescription
            try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
        }
    }

    private func stop() {
        guard started != nil else { return }
        recorder?.stop()
        recorder = nil
        started = nil
        recorded = true
        try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
        if transcribe { Task { await recognize() } }
    }

    @MainActor private func recognize() async {
        guard let speech = SFSpeechRecognizer(), speech.supportsOnDeviceRecognition, speech.isAvailable else {
            error = "This device can’t transcribe the selected language offline. You can still keep the recording."
            return
        }
        pending = true
        let access = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { value in continuation.resume(returning:value) }
        }
        guard visible, !Task.isCancelled else { return }
        guard access == .authorized else { error = "Speech access wasn’t granted."; pending = false; return }
        let request = SFSpeechURLRecognitionRequest(url:file)
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = false
        recognition = speech.recognitionTask(with:request) { result,failure in
            Task { @MainActor in
                if let result { transcript = result.bestTranscription.formattedString }
                if let failure { error = failure.localizedDescription }
                if failure != nil || result?.isFinal == true { pending = false }
            }
        }
    }

    private func accept() {
        do {
            let bytes = try Data(contentsOf:file)
            library.accept(MuseDelivery(kind:.audio,name:"Voice memo",text:transcript,type:UTType.mpeg4Audio.identifier,bytes:bytes))
        } catch { self.error = error.localizedDescription }
    }

    private func cleanup() {
        if recorder != nil {
            recorder?.stop()
            try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
        }
        recognition?.cancel()
        try? FileManager.default.removeItem(at:file)
    }
}
