import SwiftUI

@main
struct OpenRoamApp: App {
    @StateObject private var store = GraphStore()

    var body: some Scene {
        WindowGroup {
            RoamRoot()
                .environmentObject(store)
                .tint(RoamPalette.link)
                .preferredColorScheme(store.appearance)
                .alert("OpenRoam", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: { Text(store.error ?? "") }
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                    if store.page.daily != nil { store.daily(Date()) }
                }
        }
    }
}

enum RoamPalette {
    static let link = Color(red: 0.04, green: 0.48, blue: 0.75)
    static let muted = Color(red: 0.48, green: 0.57, blue: 0.63)
    static let icon = Color(red: 0.30, green: 0.40, blue: 0.48)
    static let faint = Color(red: 0.73, green: 0.79, blue: 0.83)
    static let line = Color(uiColor: .separator).opacity(0.53)
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let canvas = Color(uiColor: .systemBackground)
    static let ink = Color(uiColor: UIColor { trait in
        trait.userInterfaceStyle == .dark ? .white : UIColor(red: 0.13, green: 0.18, blue: 0.21, alpha: 1)
    })
}

enum GraphTab { case graphs, notes, capture }

enum GraphPanel: Identifiable {
    case search, sidebar, calendar, allPages, help, settings, map, trash, tasks
    case target(UUID), reference(String), link(UUID), blockLink(UUID), dateLink(UUID)
    var id: String {
        switch self {
        case .search: "search"
        case .sidebar: "sidebar"
        case .calendar: "calendar"
        case .allPages: "pages"
        case .help: "help"
        case .settings: "settings"
        case .map: "map"
        case .trash: "trash"
        case .tasks: "tasks"
        case .target(let id): "target" + id.uuidString
        case .reference(let uid): "reference" + uid
        case .link(let id): "link" + id.uuidString
        case .blockLink(let id): "block" + id.uuidString
        case .dateLink(let id): "date" + id.uuidString
        }
    }
}

@MainActor
final class GraphStore: ObservableObject {
    @Published private(set) var library = RoamLibrary(graph: NoteGraph(name: "My Notes"))
    @Published private(set) var pageID = UUID()
    @Published private(set) var trail: [UUID] = []
    @Published var tab = GraphTab.notes
    @Published var panel: GraphPanel?
    @Published var error: String?
    @Published var zoom: UUID?
    @Published var editing: UUID? {
        didSet { if oldValue != editing { editorSelection = nil } }
    }
    @Published private var editorSelection: TextSelection?
    @Published var highlight: UUID?
    @Published private var undoStack: [GraphHistoryFrame] = []
    @Published private var redoStack: [GraphHistoryFrame] = []
    private var disk: RoamDisk?
    private var coalescing: UUID?
    @Published private(set) var copiedUID: String?
    private var deletedBranches: [RemovedBranch] = []
    var graph: NoteGraph { library.graph }
    var page: OutlinePage { graph.page(pageID) ?? OutlinePage(id: pageID, title: RoamDate.title(Date())) }
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }
    var appearance: ColorScheme? {
        switch library.appearance {
        case "Light": .light
        case "Dark": .dark
        default: nil
        }
    }

    init() {
        let args = ProcessInfo.processInfo.arguments
        let id = args.firstIndex(of: "--sample-library").flatMap { index in
            args.indices.contains(index + 1) ? UUID(uuidString: args[index + 1]) : nil
        }
        do {
            let disk = try RoamDisk.library(id)
            library = try disk.open(sample: id != nil)
            self.disk = disk
            daily(Date())
        } catch { self.error = "The original library was preserved. " + error.localizedDescription }
    }

    @discardableResult
    func commit(_ operation: (inout RoamLibrary) -> Void) -> Bool {
        guard let disk else { error = "The library cannot be opened."; return false }
        var copy = library
        operation(&copy)
        guard copy != library else { return true }
        do {
            try disk.save(copy)
            library = copy
            return true
        } catch { self.error = "Couldn’t save your changes. " + error.localizedDescription; return false }
    }

    @discardableResult
    func modify(coalesce id: UUID? = nil, _ operation: (inout NoteGraph) -> Void) -> Bool {
        let previous = graph
        guard commit({ $0.mutate(nil, operation) }) else { return false }
        if previous != graph {
            if id == nil || coalescing != id {
                undoStack.append(GraphHistoryFrame(restoring: previous, replacing: graph))
                if undoStack.count > 60 { undoStack.removeFirst() }
            }
            coalescing = id
            redoStack.removeAll()
        }
        return true
    }

    func undo() {
        guard let old = undoStack.last else { return }
        let now = graph
        let restored = old.applying(to: now)
        if commit({ $0.mutate { $0 = restored } }) {
            coalescing = nil
            undoStack.removeLast()
            redoStack.append(GraphHistoryFrame(restoring: now, replacing: restored))
            editing = nil
            if graph.page(pageID) == nil { daily(Date()) }
        }
    }

    func redo() {
        guard let next = redoStack.last else { return }
        let now = graph
        let restored = next.applying(to: now)
        if commit({ $0.mutate { $0 = restored } }) {
            coalescing = nil
            redoStack.removeLast()
            undoStack.append(GraphHistoryFrame(restoring: now, replacing: restored))
            editing = nil
            if graph.page(pageID) == nil || page.trashed != nil { daily(Date()) }
        }
    }

    func createGraph(_ name: String) {
        var created: UUID?
        guard commit({ created = $0.create(name) }) else { return }
        guard let created else { error = "Choose a unique graph name."; return }
        select(created)
    }

    func select(_ id: UUID) {
        guard library.graphs.contains(where: { $0.id == id }) else { return }
        if commit({ $0.current = id }) {
            pageID = UUID()
            editing = nil; zoom = nil; trail = []; undoStack = []; redoStack = []; coalescing = nil
            copiedUID = nil; deletedBranches = []
            daily(Date())
        }
    }

    var hasBackup: Bool {
        guard let disk else { return false }
        return FileManager.default.fileExists(atPath: disk.backupURL.path)
    }

    func backup() throws {
        guard let disk else { throw CocoaError(.fileWriteUnknown) }
        try disk.backup(graph)
    }

    func backupReview() throws -> GraphImportReview {
        guard let disk else { throw CocoaError(.fileReadUnknown) }
        return try library.reviewCopy(Data(contentsOf: disk.backupURL))
    }

    func restoreGraph() throws {
        try restoreGraph(backupReview())
    }

    func restoreGraph(_ review: GraphImportReview) throws {
        var copy = library
        let id = copy.importCopy(review)
        guard commit({ $0 = copy }) else {
            throw CocoaError(.fileWriteUnknown)
        }
        panel = nil
        select(id)
    }

    func daily(_ date: Date) { open(RoamDate.title(date), date: date) }

    func open(_ title: String, date: Date? = nil) {
        var id: UUID?
        guard commit({ $0.mutate { id = $0.ensure(title, date: date) } }), let id else { return }
        navigate(id)
    }

    func navigate(_ id: UUID, block: UUID? = nil, addToTrail: Bool = true) {
        guard let page = graph.page(id), page.trashed == nil else { return }
        finishEditing()
        if addToTrail && id != pageID && graph.page(pageID)?.trashed == nil && graph.page(pageID) != nil {
            trail.append(pageID)
        }
        commit { $0.mutate { $0.visit(id) } }
        panel = nil
        zoom = nil
        pageID = id
        tab = .notes
        highlight = block
        if let block, let i = page.index(block) {
            commit { book in
                book.mutate { graph in
                    graph.update(id) { page in
                        for j in (0..<i) where page.blocks[j].folded && page.branch(j).contains(i) {
                            page.blocks[j].folded = false
                        }
                    }
                }
            }
        }
    }

    func focusBranch(_ id: UUID?) {
        guard id == nil || id.flatMap(page.index) != nil else { return }
        finishEditing()
        let origin = zoom
        if let id {
            let path = page.ancestors(of: id) + page.blocks.filter { $0.id == id }
            if path.contains(where: \.folded) { editPage { $0.reveal(id) } }
        }
        zoom = id
        highlight = nil
        if let origin, page.visible(root: id).contains(where: { $0.id == origin }) { highlight = origin }
    }

    func copyReference(_ item: OutlineBlock) {
        copiedUID = item.uid
        UIPasteboard.general.string = item.reference
    }

    func mergePrevious(_ id: UUID) {
        finishEditing()
        var selected: UUID?
        if modify({ selected = $0.mergePrevious(id, on: pageID) }), let selected {
            if zoom == id { zoom = selected }
            highlight = selected
        }
    }

    func recoverable(_ uid: String) -> RemovedBranch? {
        deletedBranches.last { branch in branch.rows.contains { $0.uid == uid } && graph.canRestore(branch) }
    }

    func restore(_ uid: String) {
        guard let item = recoverable(uid) else { return }
        var restored = false
        if modify({ $0.update(item.page) { restored = $0.restore(item) } }), restored {
            deletedBranches.removeAll { $0.rows.first?.id == item.rows.first?.id }
        } else { error = "The original page could not be restored." }
    }

    func back() {
        if let zoom {
            focusBranch(page.ancestors(of: zoom).last?.id)
            return
        }
        while let id = trail.popLast() {
            if let page = graph.page(id), page.trashed == nil { navigate(id, addToTrail: false); return }
        }
    }

    func editPage(_ change: (inout OutlinePage) -> Void) {
        modify { $0.update(pageID, change) }
    }

    func editBlock(_ id: UUID, _ change: (inout OutlineBlock) -> Void) {
        editPage { current in
            if let i = current.index(id) { change(&current.blocks[i]) }
        }
    }

    func enter(_ id: UUID) {
        if editing != id { finishEditing() }
        highlight = nil
        editing = id
    }

    func finishEditing() {
        guard editing != nil else { return }
        coalescing = nil
        editing = nil
        let current = pageID
        commit { $0.mutate { $0.indexLinks(on: current) } }
    }

    func selection(for id: UUID) -> Binding<TextSelection?> {
        Binding(get: { self.editing == id ? self.editorSelection : nil }, set: { value in
            // A reference picker temporarily resigns first responder.
            if self.editing == id, let value { self.editorSelection = value }
        })
    }

    func selectedText(in block: OutlineBlock) -> OutlineSelection {
        if editing == block.id, case let .selection(range)? = editorSelection?.indices {
            return OutlineSelection(block.text, range: range)
        }
        return OutlineSelection(block.text)
    }

    func moveByWord(_ block: OutlineBlock, forward: Bool) {
        guard editing == block.id else { return }
        let text = block.text
        let bounds = selectedText(in: block).bounds
        var cursor = forward ? bounds.upperBound : bounds.lowerBound
        if forward {
            while cursor < text.endIndex && !text[cursor].isWhitespace { text.formIndex(after: &cursor) }
            while cursor < text.endIndex && text[cursor].isWhitespace { text.formIndex(after: &cursor) }
        } else {
            while cursor > text.startIndex && text[text.index(before: cursor)].isWhitespace {
                text.formIndex(before: &cursor)
            }
            while cursor > text.startIndex && !text[text.index(before: cursor)].isWhitespace {
                text.formIndex(before: &cursor)
            }
        }
        editorSelection = TextSelection(insertionPoint: cursor)
    }

    func split(_ block: OutlineBlock, text: String? = nil) {
        guard editing == block.id else { return }
        let content = text ?? selectedText(in: block).split
        var next: UUID?
        if modify({ graph in
            graph.update(pageID) { page in
                next = page.splitBlock(block.id, text: content, child: zoom == block.id)
            }
            graph.indexLinks(on: pageID)
        }), let next {
            editing = next
            if text == nil, let index = page.index(next) {
                editorSelection = TextSelection(insertionPoint: page.blocks[index].text.startIndex)
            }
        }
    }

    func moveSibling(_ id: UUID, down: Bool) {
        guard id != zoom else { return }
        var moved = false
        if modify({ graph in
            graph.update(pageID) { moved = $0.moveSibling(id, down: down) }
        }), moved { highlight = id }
    }

    func setText(_ text: String, for id: UUID) {
        modify(coalesce: id) { graph in
            graph.update(pageID) { page in
                if let i = page.index(id) { page.blocks[i].text = text }
            }
        }
    }

    func add(after parent: UUID? = nil, child: Bool = false) {
        finishEditing()
        var id: UUID?
        editPage { page in id = page.append("", after: parent, child: child) }
        editing = id
    }

    func remove(_ block: UUID) {
        finishEditing()
        guard let removed = page.removedBranch(block) else { return }
        if zoom == block { zoom = removed.parent }
        if modify({ $0.update(pageID) { _ = $0.take(block) } }) {
            deletedBranches.append(removed)
            if deletedBranches.count > 25 { deletedBranches.removeFirst() }
            highlight = nil
        }
    }

    func togglePin() { editPage { $0.pinned.toggle() } }

    func removePage() {
        finishEditing()
        editPage { $0.trashed = Date() }
        daily(Date())
    }

    func insert(_ value: String, into id: UUID, prefix: String = "") {
        guard let i = page.index(id) else { return }
        let selection = selectedText(in: page.blocks[i])
        guard let updated = selection.inserting(value, replacing: prefix) else { return }
        setText(updated.text, for: id)
        panel = nil
        editing = id
        editorSelection = TextSelection(insertionPoint: updated.caret)
    }

    func setting<T>(_ key: WritableKeyPath<RoamLibrary, T>) -> Binding<T> {
        Binding(get: { self.library[keyPath: key] }, set: { value in self.commit { $0[keyPath: key] = value } })
    }
}

/// Draw the same small graph in the switcher and the graph tab.
struct GraphEmblem: View {
    var body: some View {
        Canvas { context, bounds in
            let side = min(bounds.width, bounds.height)
            let points: [(CGFloat, CGFloat)] = [(0.13, 0.40), (0.45, 0.07), (0.87, 0.35), (0.73, 0.84),
                     (0.22, 0.80), (0.54, 0.53)]
            let p = points.map { CGPoint(x: $0.0 * side, y: $0.1 * side) }
            var links = Path()
            for (first, last) in [(0, 1), (0, 4), (1, 5), (2, 5), (2, 3), (3, 5), (4, 5), (0, 5)] {
                links.move(to: p[first])
                links.addLine(to: p[last])
            }
            context.stroke(links, with: .foreground, lineWidth: side * 0.055)
            context.stroke(Path(ellipseIn: CGRect(x: side * 0.04, y: side * 0.04,
                                                  width: side * 0.92, height: side * 0.92)),
                           with: .foreground, lineWidth: side * 0.075)
            for center in p {
                let radius = side * 0.067
                context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                                    width: 2 * radius, height: 2 * radius)), with: .foreground)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

struct RoamRoot: View {
    @EnvironmentObject private var store: GraphStore
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch store.tab {
                case .graphs: GraphList()
                case .notes: DailyPage().id(store.pageID)
                case .capture: QuickCapture()
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 0) {
                tab(.graphs, "Graph List", "rectangle.split.2x1", "graphs")
                tab(.notes, store.graph.name, "network", "notes")
                tab(.capture, "QuickCapture", "plus.circle", "capture")
            }
            .padding(.top, 10).padding(.bottom, 6)
            .background(Color(uiColor: .secondarySystemBackground).opacity(0.65))
            .overlay(alignment: .top) { Divider() }
        }
        .foregroundStyle(RoamPalette.ink)
        .sheet(item: $store.panel) { GraphSheet(panel: $0) }
        .onChange(of: phase) { _, state in if state != .active { store.finishEditing() } }
    }

    private func tab(_ value: GraphTab, _ name: String, _ glyph: String, _ key: String) -> some View {
        Button {
            store.finishEditing()
            if value == .notes && store.tab == .notes { store.daily(Date()) }
            store.tab = value
        } label: {
            VStack(spacing: 4) {
                if value == .notes {
                    GraphEmblem().frame(width: 25, height: 25)
                } else {
                    Image(systemName: glyph).font(.system(size: 24, weight: .medium))
                        .frame(width: 25, height: 25)
                }
                Text(name).font(.system(size: 12)).lineLimit(1).minimumScaleFactor(0.72)
            }.foregroundStyle(store.tab == value ? RoamPalette.link : Color.secondary)
                .frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("roam." + key)
    }
}
