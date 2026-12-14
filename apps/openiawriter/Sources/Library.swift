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
    private(set) var exampleLibrary = false
    var images: WriterImageFolder? { disk.map { WriterImageFolder(disk: $0) } }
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
            exampleLibrary = sample != nil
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
        guard let item = library.file(id), item.deleted == nil else { return }
        guard edit({ $0.opened(id) }) else { return }
        path.append(.document(id))
    }

    func create(_ name: String = "Untitled", text: String = "", parent: UUID? = nil) {
        var id: UUID?
        if edit({ id = $0.add(name, text: text, in: parent) }), let id { open(id) }
    }

}

struct LibraryPane: View {
    @EnvironmentObject private var store: WriterStore
    var location: WriterPage
    @State private var settings = false
    @State private var importing = false
    @State private var input = ""
    @State private var query = ""
    @State private var deleteCandidate: Manuscript?
    @State private var removeCandidate: WriterFolder?
    @State private var rename: Manuscript?
    @State private var moving: Manuscript?
    @State private var folderEditor: WriterFolder?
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

    private var matchingFolders: [WriterFolder] {
        book.folders.filter { folder in
            let matches = query.isEmpty || folder.name.localizedCaseInsensitiveContains(query)
            if case .folder(let id) = location { return matches && folder.parent == id }
            return location == .library && !query.isEmpty && matches
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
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
                ForEach(matchingFolders) { folder in folderRow(folder) }
                ForEach(documents) { item in fileRow(item) }
                if documents.isEmpty && matchingFolders.isEmpty {
                    ContentUnavailableView {
                        Label(query.isEmpty ? "No Documents" : "No Results", systemImage: "doc.text")
                    } description: {
                        Text(query.isEmpty ? "Create a document to start writing." : "Try another title or phrase.")
                    } actions: {
                        if !query.isEmpty {
                            Button("Clear Search") { query = "" }
                                .accessibilityIdentifier("writer.clearSearch")
                        }
                    }.listRowSeparator(.hidden)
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
                        Button("New Folder", systemImage: "folder.badge.plus") { folderEditor = WriterFolder(name: "", parent: parent) }
                            .accessibilityIdentifier("writer.newFolder")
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
        .sheet(item: $moving) { file in WriterFileMover(file: file) }
        .sheet(item: $folderEditor) { folder in
            WriterFolderEditor(folder: folder, creating: book.folder(folder.id) == nil)
        }
        .alert("Rename", isPresented: Binding(
            get: { rename != nil }, set: { if !$0 { rename = nil } }
        ), presenting: rename) { file in
            TextField("Name", text: $input)
            Button("Save") {
                var changed = file
                changed.name = input
                store.edit { $0.put(changed) }
            }.disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        } message: { file in
            let finalName = book.uniqueName(input, in: file.parent, except: file.id)
            Text("Save as “\(finalName)”")
        }
        .alert("Move to Recently Deleted?", isPresented: Binding(
            get: { deleteCandidate != nil }, set: { if !$0 { deleteCandidate = nil } }
        ), presenting: deleteCandidate) { file in
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { trash(file) }
        } message: { file in
            Text("You can recover “\(file.name)” from Recently Deleted.")
        }
        .alert("Remove Folder?", isPresented: Binding(
            get: { removeCandidate != nil }, set: { if !$0 { removeCandidate = nil } }
        ), presenting: removeCandidate) { folder in
            Button("Cancel", role: .cancel) {}
            Button("Remove Folder", role: .destructive) { store.edit { $0.dissolveFolder(folder.id) } }
        } message: { folder in
            Text("Documents and folders inside “\(folder.name)” will move up one level.")
        }
        .alert("Remove all deleted documents permanently?", isPresented: $confirmEmpty) {
            Button("Cancel", role: .cancel) {}
            Button("Delete Permanently", role: .destructive) {
                store.edit { book in
                    let ids = Set(book.files.filter { $0.deleted != nil }.map(\.id))
                    book.recent.removeAll { ids.contains($0) }
                    book.files.removeAll { ids.contains($0.id) }
                }
            }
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
                Button("Rename") { folderEditor = folder }
                Button(folder.pinned ? "Unpin" : "Pin") {
                    store.edit { book in
                        if let i = book.folders.firstIndex(where: { $0.id == folder.id }) { book.folders[i].pinned.toggle() }
                    }
                }
                Button("Remove Folder, Keep Files", role: .destructive) { removeCandidate = folder }
            }
    }

    private func fileRow(_ file: Manuscript) -> some View {
        Button {
            if location == .trash { restore(file) } else { store.open(file.id) }
        } label: {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: file.starred ? "star.fill" : "doc.text").font(.system(size: 18, weight: .light))
                    .foregroundStyle(file.starred ? Color.orange : Color.secondary).frame(width: 21)
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(book.options.extensions ? file.name : file.stem).font(.callout).lineLimit(1).layoutPriority(1)
                        Spacer()
                        Text(file.modified, format: .dateTime.month(.twoDigits).day().year(.twoDigits))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if book.options.excerpts && !file.text.isEmpty {
                        Text(file.synopsis).font(.subheadline).foregroundStyle(.secondary).lineLimit(2).lineSpacing(1)
                    }
                }
            }.padding(.vertical, 2).contentShape(Rectangle())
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
                Button("Delete", role: .destructive) { deleteCandidate = file }
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if location == .trash { Button("Recover") { restore(file) }.tint(.green) }
            else {
                Button("Delete", systemImage: "trash", role: .destructive) { deleteCandidate = file }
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
}
