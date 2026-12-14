import SwiftUI
import PDFKit
import UniformTypeIdentifiers

struct CardComposer: View {
    let library: MuseLibrary
    let id: UUID?
    @State private var value = ""
    @State private var tone = PaperTone.paper
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing:13) {
                TextEditor(text:$value)
                    .scrollContentBackground(.hidden).font(.body)
                    .focused($focused).padding(13)
                    .background(Color.museCard(library.workspace.dark,tone),in:RoundedRectangle(cornerRadius:8))
                    .accessibilityIdentifier("muse-editor")
                HStack(spacing:14) {
                    ForEach(PaperTone.allCases,id:\.self) { color in
                        Button { tone = color } label: {
                            Circle().fill(Color.museCard(library.workspace.dark,color))
                                .frame(width:36,height:36)
                                .overlay(Circle().stroke(color == tone ? Color.musePurple : .gray.opacity(0.5),
                                                         lineWidth:color == tone ? 2 : 0.7))
                        }.accessibilityLabel(color.rawValue)
                    }
                }
            }.padding(17)
            .navigationTitle(id == nil ? "New card" : "Edit card")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { library.sheet = nil } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Done") { library.submitText(value,to:id,tone:tone) }
                        .disabled(value.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("editor-done")
                }
            }
            .onAppear {
                if let id, let card = library.workspace.cards[id] { value = card.text; tone = card.tone }
                focused = true
            }
        }
    }
}

struct BoardTitleEditor: View {
    let library: MuseLibrary
    let id: UUID?
    @State private var title = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField("Board title",text:$title).focused($focused)
                    .accessibilityIdentifier("board-name").onSubmit(submit)
            }
            .navigationTitle(id == nil ? "New board" : "Rename board").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { library.sheet = nil } }
                ToolbarItem(placement:.confirmationAction) {
                    Button(id == nil ? "Create" : "Save",action:submit)
                        .disabled(title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("board-save")
                }
            }
            .onAppear {
                if let id { title = library.workspace.cards[id]?.title ?? "" }
                focused = true
            }
        }.presentationDetents([.height(211)])
    }

    private func submit() {
        let value = title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        if let id {
            library.edit { $0.cards[id]?.title = value }
            library.sheet = nil
        } else {
            let card = MuseCard(.board,value)
            library.add(card)
            library.openBoard(card.id,linked:true)
        }
    }
}

struct MuseComments: View {
    let library: MuseLibrary
    let id: UUID
    @State private var message = ""
    var body: some View {
        NavigationStack {
            List {
                Section(library.workspace.cards[id]?.title ?? "Card") {
                    let comments = library.workspace.cards[id]?.comments ?? []
                    ForEach(Array(comments.enumerated()),id:\.offset) { index,text in
                        Text(text).swipeActions {
                            Button("Delete",role:.destructive) {
                                library.edit { $0.cards[id]?.comments.remove(at:index) }
                            }
                        }
                    }
                }
                Section("Private comments") {
                    TextField("Add a comment",text:$message,axis:.vertical).lineLimit(2...6)
                    Button("Add") {
                        let text = message
                        library.edit { $0.cards[id]?.comments.append(text) }
                        message = ""
                    }.disabled(message.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
            }
            .navigationTitle("Comments").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { library.sheet = nil } }
        }
    }
}

enum CatalogMode: Equatable {
    case search, shelf, inbox, links, transfer(UUID)
    var title: String {
        switch self {
        case .search: "Search"
        case .shelf: "Workspace"
        case .inbox: "Inbox"
        case .links: "Link a card"
        case .transfer: "Choose a board"
        }
    }
}

struct MuseCatalog: View {
    let library: MuseLibrary
    let mode: CatalogMode
    @State private var query = ""
    @State private var moving = false

    private var entries: [MuseCard] {
        let data = library.workspace
        let matches = data.search(query)
        switch mode {
        case .inbox:
            let ids = Set(matches.map(\.id))
            return data.inbox.reversed().compactMap { ids.contains($0) ? data.cards[$0] : nil }
        case .shelf: return matches.filter { $0.kind == .board }
        case .transfer(let id):
            guard let spot = library.board.placements.first(where: { $0.id == id }) else { return [] }
            return matches.filter {
                $0.kind == .board && data.canPlace(spot.card,on:$0.id) && (!moving || $0.id != library.boardID)
            }
        case .links: return matches.filter { data.canPlace($0.id,on:library.boardID) }
        case .search: return matches
        }
    }

    var body: some View {
        let locations = mode == .search ? CardLocations(library.workspace, preferred: library.boardID) : nil
        NavigationStack {
            List {
                if mode == .shelf {
                    Section {
                        Button {
                            library.sheet = nil
                            library.page = .outbox
                        } label: { Label("Outbox",systemImage:"tray.and.arrow.up") }
                        Button { library.sheet = .inbox } label: {
                            Label("Inbox",systemImage:"tray").badge(library.workspace.inbox.count)
                        }
                        Button { library.sheet = .links } label: { Label("Link an existing card",systemImage:"link") }
                        Button { library.sheet = .settings } label: { Label("Settings",systemImage:"gearshape") }
                    }
                }
                if case .transfer = mode {
                    Picker("Action",selection:$moving) {
                        Text("Create link").tag(false)
                        Text("Move").tag(true)
                    }.pickerStyle(.segmented)
                }
                Section {
                    ForEach(entries) { card in
                        row(card, locations: card.kind == .board ? [] : (locations?[card.id] ?? []))
                    }
                } header: { if mode == .shelf { Text("Boards") } }
                if entries.isEmpty {
                    ContentUnavailableView(mode == .inbox ? "Inbox is empty" : "No matching cards",
                                           systemImage:mode == .inbox ? "tray" : "magnifyingglass")
                }
            }
            .searchable(text:$query,placement:.navigationBarDrawer(displayMode:.always),prompt:"Find a card or board")
            .navigationTitle(mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("Done") { library.sheet = nil }.accessibilityIdentifier("catalog-done")
                }
            }
        }
    }

    private func row(_ card: MuseCard, locations: [CardLocation]) -> some View {
        HStack(spacing: 6) {
            Button {
                if let location = locations.first {
                    library.reveal(location, card: card.id, open: true)
                } else { choose(card) }
            } label: {
                HStack(spacing: 12) {
                    preview(card)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(card.title).font(.body.weight(.medium)).lineLimit(2).foregroundStyle(.primary)
                        if let place = locations.first {
                            Text(place.path).font(.caption).lineLimit(2)
                                .foregroundStyle(Color.museAccent(library.workspace.dark))
                        }
                        Text(subtitle(card)).font(.caption)
                            .lineLimit(locations.isEmpty ? 2 : 1).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 2)
                    if mode == .inbox || mode == .links { Image(systemName: "plus.circle") }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("result-" + card.title)
            if !locations.isEmpty {
                Menu {
                    Section("Show on board") {
                        ForEach(locations) { place in
                            Button(place.path) {
                                library.reveal(place, card: card.id, open: false)
                            }
                        }
                    }
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: "scope").font(.title3)
                        if locations.count > 1 {
                            Text(verbatim: "\(locations.count)").font(.caption2.monospacedDigit())
                        }
                    }
                    .frame(width: 38, height: 48).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Show on board")
                .accessibilityValue(locations.count == 1 ? "1 location" : "\(locations.count) locations")
                .accessibilityIdentifier("locations-" + card.title)
            }
        }
        .swipeActions {
            if mode == .inbox {
                Button("Remove", role: .destructive) {
                    library.edit { data in
                        data.inbox.removeAll { $0 == card.id }
                        data.discardUnreferenced()
                    }
                }
            }
        }
    }

    private func subtitle(_ card: MuseCard) -> String {
        if card.kind == .board { return "\(library.workspace.boards[card.id]?.placements.count ?? 0) cards" }
        if mode == .inbox { return "Add to \(library.displayTitle)" }
        return card.text.isEmpty ? card.kind.rawValue.capitalized : card.text
    }

    @ViewBuilder private func preview(_ card: MuseCard) -> some View {
        if [.image,.plate,.pdf,.board,.fieldPaper,.measurements].contains(card.kind) {
            MuseCardFace(library:library,card:card).frame(width:78,height:59)
                .background(.quaternary,in:RoundedRectangle(cornerRadius:6)).clipped()
        } else {
            Image(systemName:card.kind == .link ? "link" : card.kind == .audio ? "waveform" : "doc.text")
                .font(.title3).frame(width:78,height:55)
                .background(Color.museCard(library.workspace.dark,card.tone),in:RoundedRectangle(cornerRadius:6))
        }
    }

    private func choose(_ card: MuseCard) {
        switch mode {
        case .search,.shelf: library.openCard(card.id)
        case .inbox: library.link(card.id,to:library.boardID,fromInbox:true)
        case .links: library.link(card.id,to:library.boardID)
        case .transfer(let id):
            if let spot = library.board.placements.first(where:{ $0.id == id }) {
                library.link(spot.card,to:card.id,moveSpot:moving ? id : nil)
            }
        }
    }
}

struct MuseSettings: View {
    let library: MuseLibrary
    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Toggle("Dark workspace",isOn:option(\.dark)).accessibilityIdentifier("muse-dark")
                    Toggle("Show grid",isOn:option(\.drawGrid)).accessibilityIdentifier("muse-grid")
                    Toggle("Snap cards to grid",isOn:option(\.snap))
                }
                Section("On this device") {
                    LabeledContent("Boards",value:"\(library.workspace.boards.count)")
                    LabeledContent("Cards",value:"\(library.workspace.cards.count)")
                    LabeledContent("Inbox",value:"\(library.workspace.inbox.count)")
                }
                Section("Working on boards") {
                    Text("Drag a card to move it. Its menu lets you resize, move, link or remove it. Linked cards share one editing history.")
                    Text("Pinch to zoom. A strong pinch inward returns to the parent board. Double-tap empty space for a text card.")
                    Text("A single tap on the background hides the controls. Tap again to bring them back.")
                }
                .font(.subheadline)
            }
            .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.confirmationAction) {
                    Button("Done") { library.sheet = nil }.accessibilityIdentifier("settings-done")
                }
            }
        }
    }

    private func option(_ path: WritableKeyPath<MuseWorkspace,Bool>) -> Binding<Bool> {
        Binding(get:{library.workspace[keyPath:path]},set:{ value in library.edit { $0[keyPath:path] = value } })
    }
}

struct CardReader: View {
    let library: MuseLibrary
    let id: UUID
    @State private var zoom: CGFloat = 1
    @State private var page: Int
    @State private var pageCount = -1
    @State private var excerpt = ""
    @State private var failure: String?
    @State private var sharedFile: URL?

    init(library: MuseLibrary, id: UUID) {
        self.library = library
        self.id = id
        _page = State(initialValue: library.workspace.cards[id]?.page ?? 0)
    }

    var body: some View {
        NavigationStack {
            if let card = library.workspace.cards[id] {
                VStack(spacing:11) {
                    switch card.kind {
                    case .pdf:
                        if let asset = card.asset {
                            PDFReader(url: library.archive.file(for: asset),
                                      current: $page, count: $pageCount, excerpt: $excerpt)
                                .accessibilityIdentifier("reader-paper")
                            if pageCount > 0 {
                                paperControls(card)
                            } else if pageCount == 0 {
                                Label("This PDF could not be opened.", systemImage: "doc.badge.ellipsis")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            } else { ProgressView() }
                        }
                    case .fieldPaper:
                        FieldReader(library: library, card: card)
                    case .audio:
                        ScrollView {
                            VStack(spacing: 24) {
                                Image(systemName: "waveform")
                                    .font(.system(size: 70, weight: .light))
                                    .foregroundStyle(Color.museAccent(library.workspace.dark))
                                    .padding(.top, 48)
                                if let asset = card.asset {
                                    MemoPlayer(url: library.archive.file(for: asset))
                                }
                                if !card.text.isEmpty {
                                    Text(card.text).textSelection(.enabled).lineSpacing(5)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .accessibilityIdentifier("reader-caption")
                                }
                            }
                            .frame(maxWidth: 460).padding(24)
                        }
                    case .link:
                        Spacer()
                        MuseCardFace(library:library,card:card).frame(maxHeight:139).padding()
                        Text(card.text).textSelection(.enabled).font(.footnote).padding(.horizontal)
                            .accessibilityLabel(card.text).accessibilityIdentifier("reader-url")
                        if let url = URL(string:card.text), ["http","https"].contains(url.scheme ?? "") {
                            Link("Open in browser",destination:url).buttonStyle(.borderedProminent)
                        }
                        Spacer()
                    case .file:
                        Spacer()
                        Label(card.title,systemImage:"doc").padding()
                        Spacer()
                    default:
                        GeometryReader { geo in
                            ScrollView([.horizontal,.vertical]) {
                                Group {
                                    if card.kind == .image, let data = library.bytes(card), let pic = UIImage(data:data) {
                                        Image(uiImage:pic).resizable().scaledToFit()
                                    } else { MuseCardFace(library:library,card:card) }
                                }
                                .frame(width:geo.size.width*zoom,height:geo.size.height*zoom)
                                .onTapGesture(count:2) { withAnimation { zoom = zoom == 1 ? 2.1 : 1 } }
                            }
                            .simultaneousGesture(MagnifyGesture().onEnded { value in zoom = min(6,max(1,zoom*value.magnification)) })
                        }
                    }
                    if card.kind == .image, !card.text.isEmpty {
                        Text(card.text).font(.callout).lineLimit(4).textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal)
                            .accessibilityIdentifier("reader-caption")
                    }
                    if let failure { Text(failure).font(.footnote).foregroundStyle(.red) }
                    if let file = sharedFile { ShareLink(item:file).padding(.bottom,10) }
                }
                .navigationTitle(card.title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) {
                        Button("Done") { library.sheet = nil }.accessibilityIdentifier("reader-done")
                    }
                    ToolbarItem(placement:.primaryAction) {
                        Menu {
                            Button("Link to this board",systemImage:"link") { library.link(id,to:library.boardID) }
                            Button("Comments",systemImage:"text.bubble") { library.sheet = .comment(id) }
                        } label: { Image(systemName:"ellipsis.circle") }.accessibilityLabel("Card actions")
                    }
                }
                .task {
                    if let file = card.asset {
                        let suffix = card.type.flatMap { UTType($0)?.preferredFilenameExtension } ?? "data"
                        let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+"."+suffix)
                        do { try FileManager.default.copyItem(at:library.archive.file(for:file),to:output); sharedFile = output }
                        catch { failure = error.localizedDescription }
                    }
                }
                .onDisappear {
                    if let sharedFile { try? FileManager.default.removeItem(at:sharedFile) }
                }
            }
        }
    }

    private func paperControls(_ card: MuseCard) -> some View {
        HStack(spacing: 6) {
            Button {
                excerpt = ""
                page = max(0, page - 1)
            } label: {
                Image(systemName: "chevron.left").frame(width: 38, height: 44).contentShape(Rectangle())
            }
            .disabled(page == 0).accessibilityLabel("Previous page").accessibilityIdentifier("reader-previous")
            Text(verbatim: "\(page + 1) of \(pageCount)").font(.callout.monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.74).accessibilityIdentifier("reader-page")
            Button {
                excerpt = ""
                page = min(pageCount - 1, page + 1)
            } label: {
                Image(systemName: "chevron.right").frame(width: 38, height: 44).contentShape(Rectangle())
            }
            .disabled(page + 1 >= pageCount).accessibilityLabel("Next page").accessibilityIdentifier("reader-next")
            Spacer(minLength: 4)
            Button(excerpt.isEmpty ? "Keep this page" : "Keep selection") {
                keepExcerpt(of: card)
            }
            .buttonStyle(.borderedProminent).accessibilityIdentifier("reader-keep")
        }
        .padding(.horizontal, 16)
    }

    private func keepExcerpt(of card: MuseCard) {
        guard var excerptCard = library.workspace.excerpt(of: card.id, page: page, count: pageCount,
                                                          text: excerpt) else {
            failure = "This page couldn’t be kept. Try reopening the document."
            return
        }
        if library.page == .outbox { excerptCard.capturedAt = Date() }
        library.add(excerptCard)
    }
}

private struct PDFReader: UIViewRepresentable {
    var url: URL
    @Binding var current: Int
    @Binding var count: Int
    @Binding var excerpt: String

    @MainActor final class Coordinator: NSObject {
        var parent: PDFReader
        init(_ parent: PDFReader) { self.parent = parent }
        @objc func changed(_ event: Notification) {
            guard let view = event.object as? PDFView, let doc = view.document, let page = view.currentPage else { return }
            let index = doc.index(for: page)
            guard index >= 0, index < doc.pageCount else { return }
            if parent.current != index { parent.current = index }
            let selection = view.currentSelection?.string ?? ""
            if parent.excerpt != selection { parent.excerpt = selection }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.displayMode = .singlePage
        view.document = PDFDocument(url: url)
        view.autoScales = true
        let pages = view.document?.pageCount ?? 0
        let start = min(max(0, current), max(0, pages - 1))
        if pages > 0, let page = view.document?.page(at: start) { view.go(to: page) }
        Task { @MainActor in
            count = pages
            current = start
        }
        for name in [Notification.Name.PDFViewPageChanged,Notification.Name.PDFViewSelectionChanged] {
            NotificationCenter.default.addObserver(context.coordinator,selector:#selector(Coordinator.changed(_:)),name:name,object:view)
        }
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        context.coordinator.parent = self
        guard let doc = view.document, current >= 0, current < doc.pageCount,
              let target = doc.page(at: current), target !== view.currentPage else { return }
        view.go(to: target)
    }

    static func dismantleUIView(_ uiView: PDFView, coordinator: Coordinator) {
        NotificationCenter.default.removeObserver(coordinator)
    }
}
