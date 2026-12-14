import SwiftUI
import PhotosUI
import PDFKit
import ImageIO

@main
struct OpenMuse: App {
    @State private var library = MuseLibrary()
    @Environment(\.scenePhase) private var scene

    var body: some Scene {
        WindowGroup {
            MuseHome(library:library)
                .preferredColorScheme(library.workspace.dark ? .dark : .light)
                .tint(.museAccent(library.workspace.dark))
                .onAppear { library.receive() }
                .onChange(of:scene) { _, value in if value == .active { library.receive() } }
        }
    }
}

struct MuseHome: View {
    @Bindable var library: MuseLibrary
    @State private var photo: PhotosPickerItem?

    var body: some View {
        Group {
            switch library.page {
            case .outbox: MuseOutbox(library:library)
            case .board: BoardDesk(library:library)
            }
        }
        .sheet(item:$library.sheet) { route in
            Group {
                switch route {
                case .capture: MuseCaptureMenu(library:library)
                case .text(let id): CardComposer(library:library,id:id)
                case .title(let id): BoardTitleEditor(library:library,id:id)
                case .reader(let id): CardReader(library:library,id:id)
                case .comment(let id): MuseComments(library:library,id:id)
                case .search: MuseCatalog(library:library,mode:.search)
                case .shelf: MuseCatalog(library:library,mode:.shelf)
                case .inbox: MuseCatalog(library:library,mode:.inbox)
                case .links: MuseCatalog(library:library,mode:.links)
                case .transfer(let id): MuseCatalog(library:library,mode:.transfer(id))
                case .settings: MuseSettings(library:library)
                case .export: BoardExport(library:library)
                case .scan(let mode): MuseScanner(library:library,mode:mode)
                case .record(let transcribe): VoiceMemo(library:library,transcribe:transcribe)
                }
            }
            .tint(.museAccent(library.workspace.dark))
        }
        .alert("OpenMuse",isPresented:Binding(get:{library.notice != nil},set:{if !$0 { library.notice = nil }})) {
            Button("OK") { library.notice = nil }
        } message: { Text(library.notice ?? "") }
        .photosPicker(isPresented:$library.wantsPhoto,selection:$photo,matching:.images)
        .onChange(of:photo) { _, item in
            guard let item else { return }
            Task {
                defer { photo = nil }
                do {
                    if let bytes = try await item.loadTransferable(type:Data.self) {
                        let type = item.supportedContentTypes.first?.identifier ?? UTType.image.identifier
                        library.accept(MuseDelivery(kind:.image,name:"Photo",type:type,bytes:bytes))
                    }
                } catch { library.notice = error.localizedDescription }
            }
        }
        .fileImporter(isPresented:$library.wantsFile,allowedContentTypes:[.item]) { result in
            if case .success(let url) = result { library.acceptFile(url) }
        }
    }
}

private struct MuseOutbox: View {
    @Bindable var library: MuseLibrary
    @FocusState private var focused: Bool
    private var dark: Bool { library.workspace.dark }

    var body: some View {
        VStack(spacing:0) {
            ZStack {
                Text("Outbox").font(.headline)
                HStack {
                    Button { library.page = .board } label: {
                        Image(systemName:"rectangle.3.group").frame(width:44,height:44)
                    }.accessibilityLabel("Boards").accessibilityIdentifier("muse-boards")
                    Spacer()
                    Button { library.sheet = .settings } label: {
                        Image(systemName:"gearshape").frame(width:44,height:44)
                    }.accessibilityLabel("Settings").accessibilityIdentifier("muse-settings")
                }.font(.title3.weight(.medium))
            }.padding(.horizontal,8)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing:16) {
                        ForEach(library.workspace.outbox,id:\.self) { id in
                            if let item = library.workspace.cards[id] {
                                row(item).id(id)
                            }
                        }
                    }.frame(maxWidth:510).padding(.leading,19).padding(.trailing,9).padding(.vertical,9)
                    if library.workspace.outbox.isEmpty {
                        ContentUnavailableView("Outbox",systemImage:"tray",description:Text("Capture a thought to keep in your Inbox."))
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of:library.workspace.outbox) { _, ids in
                    if let latest = ids.last { withAnimation { proxy.scrollTo(latest,anchor:.bottom) } }
                }
            }
            if library.composing { composer }
            else { captureBar }
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Color.museCanvas(dark).ignoresSafeArea())
    }

    private func row(_ item: MuseCard) -> some View {
        HStack(alignment:.center,spacing:11) {
            VStack(alignment:.leading,spacing:7) {
                if [.fieldPaper,.pdf,.file].contains(item.kind) {
                    Text(item.title).font(.subheadline.weight(.medium)).lineLimit(1)
                }
                Button { library.openCard(item.id) } label: {
                    if item.kind == .fieldPaper {
                        HStack(spacing:7) {
                            FieldPaper()
                            MeasurementPlate()
                        }
                        .padding(13).background(.white)
                    } else {
                        MuseCardFace(library:library,card:item)
                            .frame(minHeight:item.kind == .link ? 73 : nil)
                    }
                }
                .buttonStyle(.plain)
                .frame(maxWidth:.infinity,alignment:.leading)
                .clipShape(RoundedRectangle(cornerRadius:4))
                .shadow(color:.black.opacity(0.065),radius:4,y:2)
                .accessibilityIdentifier("outbox-"+item.title)
                .accessibilityLabel(item.title)
                .contextMenu {
                    Button("Open",systemImage:"arrow.up.right.square") { library.openCard(item.id) }
                    Button("Place on board",systemImage:"rectangle.on.rectangle") { library.link(item.id,to:library.boardID,fromInbox:true) }
                    Button("Remove from Outbox",systemImage:"trash",role:.destructive) {
                        library.edit { $0.outbox.removeAll { $0 == item.id }; $0.discardUnreferenced() }
                    }
                }
            }
            Image(systemName:"checkmark").font(.system(size:17,weight:.medium))
                .foregroundStyle(Color.museAccent(dark))
                .frame(width:29)
                .accessibilityLabel("Saved")
        }
    }

    private var captureBar: some View {
        HStack(spacing:12) {
            Button { library.composing = true } label: {
                HStack {
                    Image(systemName:"textformat")
                    Text("Capture a thought").font(.body)
                    Spacer()
                }
                .padding(.horizontal,17).frame(height:49)
                .glassEffect(.regular,in:Capsule())
            }.accessibilityIdentifier("outbox-thought")
            Button { library.sheet = .capture } label: {
                Image(systemName:"plus").font(.title2.weight(.medium))
                    .frame(width:50,height:50).glassEffect(.regular,in:Circle())
            }.accessibilityLabel("Quick send").accessibilityIdentifier("outbox-add")
        }.padding(.horizontal,15).padding(.vertical,9)
    }

    private var composer: some View {
        VStack(spacing:10) {
            HStack(alignment:.top) {
                TextField("A thought to keep",text:$library.draft,axis:.vertical)
                    .lineLimit(3...7).font(.body).focused($focused)
                    .accessibilityIdentifier("outbox-draft")
                Button { library.composing = false } label: {
                    Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary).font(.title3)
                }.accessibilityLabel("Close composer")
            }
            Button { library.submitText(library.draft) } label: {
                Text("Send to OpenMuse").bold().frame(maxWidth:.infinity).frame(height:50)
                    .overlay(RoundedRectangle(cornerRadius:4).stroke(Color.museAccent(dark),lineWidth:1.8))
            }
            .disabled(library.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("outbox-send")
        }
        .padding(18).background((dark ? Color(white:0.16) : .white).ignoresSafeArea(edges:.bottom))
        .onAppear { focused = true }
    }
}

struct MuseCardFace: View {
    let library: MuseLibrary
    let card: MuseCard
    var miniature = false
    private var dark: Bool { library.workspace.dark }

    var body: some View {
        Group {
            switch card.kind {
            case .plate: FinchPlate()
            case .measurements: MeasurementPlate()
            case .fieldPaper: FieldPaper()
            case .text:
                Text(card.text)
                    .font(.system(size:17)).lineSpacing(2)
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                    .padding(13)
                    .background(Color.museCard(dark,card.tone))
            case .board:
                if !miniature, let board = library.workspace.boards[card.id] {
                    BoardSnapshot(library:library,board:board,miniature:true)
                        .background(Color.museCard(dark,.paper))
                } else { info("rectangle.3.group",caption:"Board") }
            case .link: info("link",caption:URL(string:card.text)?.host ?? card.text)
            case .audio: info("waveform",caption:card.text.isEmpty ? "Voice memo" : card.text)
            case .file: info("doc",caption:card.type.flatMap { UTType($0)?.localizedDescription } ?? "File")
            case .image, .pdf:
                if let preview = thumbnail {
                    Image(uiImage:preview).resizable().scaledToFit()
                } else { info("doc.text",caption:"Preview unavailable") }
            }
        }
    }

    private var thumbnail: UIImage? {
        guard let asset = card.asset else { return nil }
        let url = library.archive.file(for:asset)
        if card.kind == .pdf {
            return PDFDocument(url:url)?.page(at:card.page ?? 0)?.thumbnail(of:CGSize(width:590,height:720),for:.cropBox)
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL,nil) else { return nil }
        let options: [CFString:Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                                      kCGImageSourceCreateThumbnailWithTransform:true,
                                      kCGImageSourceThumbnailMaxPixelSize:920]
        return CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary).map { UIImage(cgImage:$0) }
    }

    private func info(_ icon: String, caption: String) -> some View {
        HStack(alignment:.top,spacing:10) {
            Image(systemName:icon).font(.subheadline).foregroundStyle(Color.museAccent(dark)).padding(.top,3)
            VStack(alignment:.leading,spacing:6) {
                Text(card.title).font(.subheadline.weight(.medium)).lineLimit(2)
                Text(caption).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength:0)
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
        .padding(12).background(Color.museCard(dark,card.tone))
    }
}
