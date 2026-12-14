import SwiftUI
import UniformTypeIdentifiers

struct GraphSheet: View {
    @EnvironmentObject private var store: GraphStore
    let panel: GraphPanel
    @State private var date = Date()
    @State private var query = ""
    @State private var byTitle = false
    @State private var taskFilter = OutlineTaskState.open
    @State private var exporting = false
    @State private var export: GraphExport?
    @State private var importing = false
    @State private var replacing = false
    @State private var result = ""
    @FocusState private var input: Bool
    private var graph: NoteGraph { store.graph }
    private var key: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var title: String {
        switch panel {
        case .search: "Find or Create Page"
        case .sidebar: graph.name
        case .calendar: "Daily Notes"
        case .allPages: "All Pages"
        case .settings: "Settings"
        case .map: "Graph Overview"
        case .tasks: "Tasks"
        case .help: "Help"
        case .trash: "Trash"
        case .reference: "Block Reference"
        case .target: "Move to Page"
        case .link: "Page Reference"
        case .blockLink: "Block Reference"
        case .dateLink: "Date Picker"
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                switch panel {
                case .sidebar: sidebar
                case .calendar, .dateLink: calendar
                case .search, .allPages, .link, .target, .blockLink: search
                case .tasks: tasks
                case .trash: trash
                case .settings: settings
                case .help: help
                case .map: GraphMap()
                case .reference(let uid): reference(uid)
                }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if case .sidebar = panel {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Settings", systemImage: "gearshape") { store.panel = .settings }
                            .accessibilityIdentifier("sidebar.settings")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { store.panel = nil }.accessibilityIdentifier("roam.close")
                }
            }
        }
        .sheet(isPresented: $importing) { GraphImportSheet() }
        .confirmationDialog("Replace the previous local backup?", isPresented: $replacing, titleVisibility: .visible) {
            Button("Replace Backup", role: .destructive) { backup() }
        }
        .fileExporter(isPresented: $exporting, document: export, contentType: .json,
                      defaultFilename: graph.name + ".json") { result in
            if case .failure(let error) = result { store.error = error.localizedDescription }
        }
    }

    private var sidebar: some View {
        List {
            Button("Daily Notes", systemImage: "calendar") { store.daily(Date()) }
            Button("Graph Overview", systemImage: "point.3.connected.trianglepath.dotted") { store.panel = .map }
                .accessibilityIdentifier("sidebar.map")
            Button("All Pages", systemImage: "doc.on.doc") { store.panel = .allPages }
                .accessibilityIdentifier("sidebar.pages")
            Button("Tasks", systemImage: "checklist") { store.panel = .tasks }.accessibilityIdentifier("sidebar.tasks")
            if !graph.available.filter(\.pinned).isEmpty {
                Section("Shortcuts") {
                    ForEach(graph.available.filter(\.pinned)) { item in pageButton(item) }
                }
            }
            Section("Recent") {
                ForEach(graph.recent.prefix(10), id: \.self) { id in
                    if let item = graph.page(id), item.trashed == nil { pageButton(item) }
                }
            }
            Section {
                Button("Trash", systemImage: "trash") { store.panel = .trash }
                Button("QuickCapture", systemImage: "plus.circle") { store.panel = nil; store.tab = .capture }
            }
        }.listStyle(.insetGrouped)
    }

    private var calendar: some View {
        ScrollView {
            VStack(spacing: 10) {
                DatePicker("Date", selection: $date, displayedComponents: .date).datePickerStyle(.graphical)
                Button(RoamDate.title(date)) { selectDate(date) }
                    .buttonStyle(.borderedProminent).accessibilityIdentifier("calendar.open")
                HStack(spacing: 25) {
                    ForEach([-1, 0, 1], id: \.self) { offset in
                        Button(offset == -1 ? "Yesterday" : offset == 0 ? "Today" : "Tomorrow") {
                            selectDate(Calendar.current.date(byAdding: .day, value: offset, to: Date()) ?? Date())
                        }.accessibilityIdentifier("calendar.\(offset)")
                    }
                }.padding(.vertical)
                Divider()
                HStack {
                    Button {
                        selectDate(DailyStepper.previous.date(from: date))
                    } label: { Label("Previous day", systemImage: "chevron.left") }
                    .accessibilityIdentifier("calendar.previous")
                    Spacer()
                    Button {
                        selectDate(DailyStepper.next.date(from: date))
                    } label: {
                        HStack { Text("Next day"); Image(systemName: "chevron.right") }
                    }.accessibilityIdentifier("calendar.next")
                }.buttonStyle(.bordered).padding(.vertical, 5)
                HStack {
                    Button("Last day of previous month") {
                        selectDate(DailyStepper.lastOfPreviousMonth.date(from: date))
                    }.accessibilityIdentifier("calendar.lastOfPrevious")
                    Spacer()
                    Button("First day of next month") {
                        selectDate(DailyStepper.firstOfNextMonth.date(from: date))
                    }.accessibilityIdentifier("calendar.firstOfNext")
                }.font(.footnote).multilineTextAlignment(.center)
                Spacer()
            }.padding()
        }.onAppear { date = store.page.daily ?? Date() }
    }

    private func selectDate(_ selected: Date) {
        if case .dateLink(let id) = panel {
            store.insert("[[\(RoamDate.title(selected))]]", into: id)
        } else { store.daily(selected) }
    }

    private var pages: [OutlinePage] {
        graph.available.filter { key.isEmpty || $0.title.localizedCaseInsensitiveContains(key) }.sorted { a, b in
            if byTitle { return a.title.localizedStandardCompare(b.title) == .orderedAscending }
            return a.modified > b.modified
        }
    }

    private var search: some View {
        List {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(RoamPalette.icon)
                TextField(title, text: $query).focused($input).autocorrectionDisabled()
                    .accessibilityIdentifier("roam.query").onSubmit { submit() }
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                        .accessibilityLabel("Clear Search")
                }
            }
            if case .allPages = panel {
                Picker("Sort", selection: $byTitle) {
                    Text("Last Edited").tag(false)
                    Text("Title").tag(true)
                }.pickerStyle(.segmented)
            }
            if case .blockLink(let id) = panel {
                if let uid = store.copiedUID, let hit = graph.resolve(uid), hit.id != id {
                    Section("Copied reference") {
                        Button { store.insert(hit.block.reference, into: id) } label: { result(hit) }
                            .accessibilityIdentifier("insert.copied")
                    }
                }
                Section("Blocks") {
                    ForEach(graph.search { $0.id != id && !$0.text.isEmpty && (key.isEmpty || $0.text.localizedCaseInsensitiveContains(key)) }.prefix(100)) { hit in
                        Button { store.insert(hit.block.reference, into: id) } label: { result(hit) }
                            .accessibilityIdentifier("insert." + hit.block.body)
                    }
                }
            } else {
                if !key.isEmpty && graph.page(named: key) == nil {
                    Button("Create “\(key)”", systemImage: "plus") { submit() }
                        .accessibilityIdentifier("roam.createPage")
                }
                Section("Pages") {
                    ForEach(pages) { item in pageButton(item) }
                }
                if case .search = panel, !key.isEmpty {
                    Section("Blocks") {
                        ForEach(graph.search { $0.text.localizedCaseInsensitiveContains(key) }.prefix(100)) { hit in
                            Button { store.navigate(hit.page, block: hit.id) } label: { result(hit) }
                                .accessibilityIdentifier("result." + hit.block.body)
                        }
                    }
                }
            }
        }
        .listStyle(.plain)
        .onAppear {
            switch panel {
            case .search, .link, .blockLink, .target: input = true
            default: break
            }
        }
    }

    private func submit() {
        guard !key.isEmpty else { return }
        if case .blockLink = panel { return }
        if case .link(let id) = panel { store.insert("[[\(key)]]", into: id); return }
        if case .target(let id) = panel {
            let source = store.pageID
            let value = key
            store.modify { graph in
                let destination = graph.ensure(value)
                graph.relocate(id, from: source, to: destination)
            }
            store.panel = nil
        } else { store.open(key) }
    }

    private func pageButton(_ item: OutlinePage) -> some View {
        Button {
            switch panel {
            case .link(let id): store.insert("[[\(item.title)]]", into: id)
            case .target(let id):
                let source = store.pageID
                store.modify { $0.relocate(id, from: source, to: item.id) }
                store.panel = nil
            default: store.navigate(item.id)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.daily == nil ? "doc.text" : "calendar").foregroundStyle(RoamPalette.icon)
                Text(item.title).foregroundStyle(RoamPalette.ink).lineLimit(2)
                Spacer()
                if item.pinned { Image(systemName: "star.fill").foregroundStyle(.orange) }
            }.contentShape(Rectangle())
        }
        .accessibilityIdentifier("page." + item.title)
        .contextMenu {
            Button(item.pinned ? "Remove Shortcut" : "Add to Shortcuts", systemImage: "star") {
                store.modify { $0.update(item.id) { $0.pinned.toggle() } }
            }
        }
    }

    private func result(_ hit: RoamHit) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(hit.title).font(.caption.weight(.medium)).foregroundStyle(RoamPalette.link)
            Text(hit.block.body).lineLimit(3).foregroundStyle(RoamPalette.ink)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var tasks: some View {
        List {
            Picker("Status", selection: $taskFilter) {
                ForEach(OutlineTaskState.allCases, id: \.self) { status in
                    Text(status.rawValue).tag(status)
                }
            }.pickerStyle(.segmented)
            let hits = graph.search { $0.task == taskFilter }
            if hits.isEmpty { Text("No matching tasks").foregroundStyle(.secondary) }
            ForEach(hits) { hit in
                HStack {
                    Button {
                        store.modify { _ = $0.changeTask(hit.id, on: hit.page, to: taskFilter.next) }
                    } label: {
                        Image(systemName: taskFilter.icon)
                            .frame(width: 30, height: 38).contentShape(Rectangle())
                    }
                    .accessibilityLabel("\(taskFilter.next.action) \(hit.block.body)")
                    .accessibilityIdentifier("task.toggle." + hit.block.body)
                    Button { store.navigate(hit.page, block: hit.id) } label: { result(hit) }
                    Menu {
                        ForEach(OutlineTaskState.allCases.filter { $0 != taskFilter }, id: \.self) { state in
                            Button(state.action, systemImage: state.icon) {
                                store.modify { _ = $0.changeTask(hit.id, on: hit.page, to: state) }
                            }.accessibilityIdentifier("task.set." + state.rawValue)
                        }
                    } label: {
                        Image(systemName: "ellipsis").frame(width: 32, height: 38).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Task options")
                    .accessibilityIdentifier("task.more." + hit.block.body)
                }.buttonStyle(.plain)
            }
        }.listStyle(.plain)
    }

    private var trash: some View {
        List {
            let items = graph.pages.filter { $0.trashed != nil }
            if items.isEmpty { ContentUnavailableView("Trash is Empty", systemImage: "trash") }
            ForEach(items) { item in
                HStack {
                    Text(item.title)
                    Spacer()
                    Button("Restore") {
                        store.modify { graph in
                            let collision = graph.page(named: item.title) != nil
                            graph.update(item.id) { page in
                                page.trashed = nil
                                if collision { page.title += " (Restored)" }
                            }
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func reference(_ uid: String) -> some View {
        if let hit = graph.resolve(uid) {
            List {
                result(hit)
                Button("Jump to Block", systemImage: "arrow.turn.up.right") { store.navigate(hit.page, block: hit.id) }
                    .accessibilityIdentifier("reference.jump")
                Button("Copy Reference", systemImage: "link") { store.copyReference(hit.block); store.panel = nil }
                    .accessibilityIdentifier("reference.copy")
                Button("Edit Block", systemImage: "pencil") {
                    store.navigate(hit.page, block: hit.id)
                    store.enter(hit.id)
                    store.selection(for: hit.id).wrappedValue = TextSelection(insertionPoint: hit.block.text.endIndex)
                }
                .accessibilityLabel("Edit referenced block")
                .accessibilityIdentifier("reference.edit")
            }
        } else {
            ContentUnavailableView {
                Label("Block Unavailable", systemImage: "questionmark.square")
            } description: {
                Text("The source has been removed. Its reference still points to the original block.")
            } actions: {
                if store.recoverable(uid) != nil {
                    Button("Restore Deleted Block") { store.restore(uid) }
                        .buttonStyle(.borderedProminent).accessibilityIdentifier("reference.restore")
                }
            }
        }
    }

    private func backup() {
        do {
            try store.backup()
            result = "Local backup saved"
        } catch { result = error.localizedDescription }
    }

    private var settings: some View {
        Form {
            Section {
                LabeledContent("Graph", value: graph.name)
                Button("Export Graph as JSON", systemImage: "square.and.arrow.up") {
                    do {
                        export = try GraphExport(graph)
                        exporting = true
                    } catch { store.error = error.localizedDescription }
                }
                Button("Import JSON as New Graph", systemImage: "square.and.arrow.down") { importing = true }
                    .accessibilityIdentifier("settings.import")
                Button("Save Local Backup", systemImage: "archivebox") {
                    if store.hasBackup { replacing = true } else { backup() }
                }.accessibilityIdentifier("settings.backup")
                if store.hasBackup {
                    Button("Restore Backup as New Graph", systemImage: "arrow.counterclockwise") {
                        do { try store.restoreGraph() } catch { result = error.localizedDescription }
                    }.accessibilityIdentifier("settings.restore")
                }
                if !result.isEmpty { Text(result).font(.subheadline).foregroundStyle(.secondary) }
            } header: { Text("Storage") } footer: {
                Text("This graph is stored on your iPhone. Exports contain all pages, drafts, and deleted pages.")
            }
            Section("Contents") {
                LabeledContent("Pages", value: "\(graph.available.count)")
                LabeledContent("Blocks", value: "\(graph.available.reduce(0) { $0 + $1.blocks.count })")
            }
            Section("Display") {
                Picker("Appearance", selection: store.setting(\.appearance)) {
                    ForEach(["System", "Light", "Dark"], id: \.self) { option in Text(option).tag(option) }
                }
                Toggle("Show Page Brackets", isOn: store.setting(\.brackets))
                Stepper("Font Size  \(Int(store.library.fontSize))", value: store.setting(\.fontSize), in: 12...25)
            }
        }
    }

    private var help: some View {
        List {
            Section("Blocks") {
                Text("Tap a block to edit. Press Return to start another block. Indent a block to make it a child of the one above.")
                Text("Tap the bullet to fold a branch. Touch and hold for more actions, or drag a bullet onto another block to reorder.")
            }
            Section("References") {
                Text("Type [[ and the name of a page. Choose a match or create a new page. Hashtags such as #books also link to pages.")
                Text("Insert a block reference from the (( )) control. Its text updates whenever the original changes.")
            }
            Section("Commands") {
                Text("Type / to add a task, heading, page link, date or time. Use the calendar to open a daily note.")
                Text("Open QuickCapture to send a timestamped outline to any local page.")
            }
        }
    }
}

private struct GraphExport: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(_ graph: NoteGraph) throws {
        data = try GraphTransfer.data(for: graph)
    }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
