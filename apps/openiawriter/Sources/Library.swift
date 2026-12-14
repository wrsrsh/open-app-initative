import SwiftUI
import UniformTypeIdentifiers

@main
struct OpenIAWriterApp: App {
    @StateObject private var store = WriterStore()

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $store.path) {
                LibraryPane(location: .library)
                    .navigationDestination(for: WriterPage.self) { page in
                        switch page {
                        case .exports: FilesLocation()
                        case .document(let id):
                            if let item = store.library.file(id) {
                                DraftEditor(draft: item).id(id)
                            } else { ContentUnavailableView("Document Unavailable", systemImage: "doc") }
                        default: LibraryPane(location: page).id(page)
                        }
                    }
            }
            .tint(Color(red: 0.01, green: 0.67, blue: 0.83))
            .environmentObject(store)
            .preferredColorScheme(store.colorScheme)
            .alert("Writer", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(store.error ?? "") }
        }
    }
}

enum WriterPage: Hashable {
    case library, exports, folder(UUID?), recent, favorites, all, trash, tag(String), document(UUID)
}

@MainActor
final class WriterStore: ObservableObject {
    @Published private(set) var library = WriterLibrary()
    @Published var path: [WriterPage] = []
    @Published var error: String?
    private var disk: WriterDisk?
    private(set) var exchange: WriterExchange?
    var colorScheme: ColorScheme? {
        switch library.options.appearance {
        case "Dark": .dark
        case "Light": .light
        default: nil
        }
    }

    init() {
        let args = ProcessInfo.processInfo.arguments
        let sample = args.firstIndex(of: "--sample-library").flatMap { index in
            args.indices.contains(index + 1) ? UUID(uuidString: args[index + 1]) : nil
        }
        do {
            let disk = try WriterDisk.library(sample)
            library = try disk.open(sample: sample != nil)
            self.disk = disk
            do { exchange = try WriterExchange.make(disk: disk, sample: sample != nil) }
            catch { self.error = "Unable to open the Exports folder. " + error.localizedDescription }
        } catch { self.error = "The original library was preserved. " + error.localizedDescription }
    }

    @discardableResult
    func edit(_ change: (inout WriterLibrary) -> Void) -> Bool {
        guard let disk else { error = "No writable library is available."; return false }
        var value = library
        change(&value)
        guard value != library else { return true }
        do {
            try disk.save(value)
            library = value
            return true
        } catch {
            self.error = "Your latest changes could not be saved. " + error.localizedDescription
            return false
        }
    }

    func setting<T>(_ key: WritableKeyPath<WriterOptions, T>) -> Binding<T> {
        Binding(get: { self.library.options[keyPath: key] }, set: { value in self.edit { $0.options[keyPath: key] = value } })
    }

    func open(_ id: UUID) {
        guard library.file(id)?.deleted == nil else { return }
        edit { $0.opened(id) }
        path.append(.document(id))
    }

    func create(_ name: String = "Untitled", text: String = "", parent: UUID? = nil) {
        var id: UUID?
        if edit({ id = $0.add(name, text: text, in: parent) }), let id { open(id) }
    }

    func follow(_ target: String, from file: Manuscript) {
        if let match = library.linked(target, from: file.parent) {
            if match.id != file.id { open(match.id) }
        } else { create(target, parent: file.parent) }
    }
}

struct LibraryPane: View {
    @EnvironmentObject private var store: WriterStore
    var location: WriterPage
    @State private var settings = false
    @State private var importing = false
    @State private var input = ""
    @State private var query = ""
    @State private var createFolder = false
    @State private var rename: Manuscript?
    @State private var moving: Manuscript?
    @State private var folderToRename: WriterFolder?
    @State private var confirmEmpty = false

    private var book: WriterLibrary { store.library }
    private var parent: UUID? {
        if case .folder(let id) = location { return id }
        return nil
    }

    private var title: String {
        switch location {
        case .library: "Library"
        case .exports: "Files"
        case .folder(let id): id.flatMap { book.folder($0)?.name } ?? "On My iPhone"
        case .favorites: "Favorites"
        case .recent: "Recents"
        case .all: "All Documents"
        case .tag(let tag): "#" + tag
        case .trash: "Recently Deleted"
        case .document: "Document"
        }
    }

    private var documents: [Manuscript] {
        var values = book.files.filter { ($0.deleted != nil) == (location == .trash) && $0.matches(query) }
        switch location {
        case .folder(let id): values = values.filter { $0.parent == id }
        case .favorites: values = values.filter(\.starred)
        case .tag(let tag): values = values.filter { Markdown.tags($0.text).contains(tag) }
        case .recent: return book.recent.compactMap { id in values.first { $0.id == id } }
        default: break
        }
        return book.sorted(values)
    }

    var body: some View {
        List {
            if location == .library && query.isEmpty {
                library
            } else {
                if case .folder = location {
                    ForEach(book.folders.filter { $0.parent == parent && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query)) }) { folder in
                        folderRow(folder)
                    }
                }
                ForEach(documents) { item in fileRow(item) }
                if documents.isEmpty && !book.folders.contains(where: { $0.parent == parent && location == .folder(parent) }) {
                    ContentUnavailableView(query.isEmpty ? "No Documents" : "No Results", systemImage: "doc.text")
                        .listRowSeparator(.hidden)
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: "Quick Search")
        .toolbar {
            if location == .library {
                ToolbarItem(placement: .topBarLeading) {
                    Button { settings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings").accessibilityIdentifier("writer.settings")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if location != .trash {
                        Button("New Folder", systemImage: "folder.badge.plus") { input = ""; createFolder = true }
                        Button("Import Text", systemImage: "square.and.arrow.down") { importing = true }
                        Picker("Sort By", selection: store.setting(\.sort)) {
                            ForEach(WriterSort.allCases, id: \.self) { order in Text(order.rawValue).tag(order) }
                        }
                        Toggle("Ascending", isOn: store.setting(\.ascending))
                        Toggle("Show Excerpts", isOn: store.setting(\.excerpts))
                    } else {
                        Button("Empty Recently Deleted", role: .destructive) { confirmEmpty = true }
                    }
                } label: { Image(systemName: "ellipsis") }
                    .accessibilityLabel("Library Options").accessibilityIdentifier("writer.libraryOptions")
            }
            if location != .trash {
                ToolbarItem(placement: .bottomBar) {
                    Button {
                        store.create(text: initialText, parent: parent)
                    } label: { Image(systemName: "square.and.pencil") }
                        .accessibilityLabel("New Document").accessibilityIdentifier("writer.new")
                        .keyboardShortcut("n", modifiers: .command)
                }
            }
        }
        .sheet(isPresented: $settings) { WriterSettings() }
        .sheet(item: $moving) { file in
            NavigationStack {
                List {
                    Button("On My iPhone") { move(file, to: nil) }
                    ForEach(book.folders) { folder in
                        Button(folder.name, systemImage: "folder") { move(file, to: folder.id) }
                    }
                }.navigationTitle("Move To").navigationBarTitleDisplayMode(.inline)
                    .toolbar { Button("Cancel") { moving = nil } }
            }.presentationDetents([.medium, .large])
        }
        .alert("New Folder", isPresented: $createFolder) {
            TextField("Name", text: $input)
            Button("Create") {
                let value = WriterFolder(name: input, parent: parent)
                if store.edit({ $0.folders.append(value) }) { store.path.append(.folder(value.id)) }
            }.disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .alert("Rename", isPresented: Binding(get: { rename != nil || folderToRename != nil },
                                               set: { if !$0 { rename = nil; folderToRename = nil } })) {
            TextField("Name", text: $input)
            Button("Save") {
                if var item = rename {
                    item.name = input
                    store.edit { $0.put(item) }
                } else if let folderToRename {
                    store.edit { book in
                        if let i = book.folders.firstIndex(where: { $0.id == folderToRename.id }) { book.folders[i].name = input }
                    }
                }
            }.disabled(input.trimmingCharacters(in: .whitespaces).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Remove all deleted documents permanently?", isPresented: $confirmEmpty) {
            Button("Delete Permanently", role: .destructive) { store.edit { $0.files.removeAll { $0.deleted != nil } } }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText, UTType(filenameExtension: "md") ?? .text]) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let copy = try WriterExchange.read(url)
                store.create(copy.name, text: copy.text, parent: parent)
            } catch CocoaError.userCancelled {}
            catch { store.error = error.localizedDescription }
        }
    }

    private var initialText: String {
        if case .tag(let tag) = location { return "#\(tag)\n\n" }
        return ""
    }

    @ViewBuilder private var library: some View {
        Section {
            link(.recent, "Recents", "clock")
            link(.favorites, "Favorites", "star")
            link(.all, "All Documents", "doc.on.doc")
        }
        Section("Locations") {
            link(.folder(nil), "On My iPhone", "iphone")
            if store.exchange != nil { link(.exports, "Files", "folder") }
            ForEach(book.folders.filter { $0.parent == nil || $0.pinned }) { folder in folderRow(folder) }
        }
        let tags = Set(book.files.filter { $0.deleted == nil }.flatMap { Markdown.tags($0.text) })
        if !tags.isEmpty {
            Section("Tags") {
                ForEach(tags.sorted(), id: \.self) { tag in link(.tag(tag), tag, "number") }
            }
        }
        Section {
            link(.trash, "Recently Deleted", "trash")
            if book.files.isEmpty {
                Button("Add Example Documents") {
                    store.edit { book in
                        let options = book.options
                        let old = book.folders
                        book = .examples()
                        book.options = options
                        book.folders += old
                    }
                }
            }
        }
    }

    private func link(_ page: WriterPage, _ label: String, _ glyph: String) -> some View {
        Button { store.path.append(page) } label: {
            HStack(spacing: 13) {
                Image(systemName: glyph).foregroundStyle(Color.accentColor).frame(width: 23)
                Text(label).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
            }.frame(minHeight: 33).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("writer.list." + label)
    }

    private func folderRow(_ folder: WriterFolder) -> some View {
        link(.folder(folder.id), folder.name, folder.pinned ? "pin" : "folder")
            .contextMenu {
                Button("Rename") { input = folder.name; folderToRename = folder }
                Button(folder.pinned ? "Unpin" : "Pin") {
                    store.edit { book in
                        if let i = book.folders.firstIndex(where: { $0.id == folder.id }) { book.folders[i].pinned.toggle() }
                    }
                }
                Button("Remove Folder, Keep Files", role: .destructive) { store.edit { $0.removeFolder(folder.id) } }
            }
    }

    private func fileRow(_ file: Manuscript) -> some View {
        Button {
            if location == .trash { restore(file) } else { store.open(file.id) }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: file.starred ? "star.fill" : "doc.text").font(.system(size: 18, weight: .light))
                    .foregroundStyle(file.starred ? Color.orange : Color.secondary).frame(width: 21)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(book.options.extensions ? file.name : file.stem).lineLimit(1)
                        Spacer()
                        Text(file.modified, format: .dateTime.month(.twoDigits).day().year(.twoDigits))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if book.options.excerpts && !file.text.isEmpty {
                        Text(file.synopsis).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                    }
                }
            }.padding(.vertical, 5).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("writer.file." + file.name)
        .contextMenu {
            if location == .trash {
                Button("Recover") { restore(file) }
            } else {
                Button("Rename") { input = file.name; rename = file }
                Button("Move") { moving = file }
                Button("Duplicate") { store.create(file.name, text: file.text, parent: file.parent) }
                Button(file.starred ? "Remove Favorite" : "Favorite") { star(file) }
                Button("Delete", role: .destructive) { trash(file) }
            }
        }
        .swipeActions(edge: .trailing) {
            if location == .trash { Button("Recover") { restore(file) }.tint(.green) }
            else {
                Button("Delete", systemImage: "trash", role: .destructive) { trash(file) }
                Button("Move", systemImage: "folder") { moving = file }.tint(.blue)
            }
        }
        .swipeActions(edge: .leading) {
            if location != .trash { Button("Favorite", systemImage: "star") { star(file) }.tint(.orange) }
        }
    }

    private func star(_ file: Manuscript) {
        var item = file; item.starred.toggle(); store.edit { $0.put(item) }
    }
    private func trash(_ file: Manuscript) {
        var item = file; item.deleted = Date(); store.edit { $0.put(item) }
    }
    private func restore(_ file: Manuscript) {
        var item = file; item.deleted = nil; store.edit { $0.put(item) }
    }
    private func move(_ file: Manuscript, to id: UUID?) {
        var item = file; item.parent = id
        store.edit { $0.put(item) }
        moving = nil
    }
}
