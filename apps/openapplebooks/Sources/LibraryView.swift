import SwiftUI

struct LibraryView: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var selecting = false
    @State private var selected = Set<String>()
    @State private var deleting = false
    @State private var choosing = false
    @State private var importing = false
    @State private var working = false
    @State private var collections = false
    @State private var selectedShelf: Shelf?
    @State private var selectedCollection: UUID?

    private var starters: [Book] {
        shelf.visibleBooks(["pride", "gatsby", "garden"]).filter { $0.url != nil && !shelf.owns($0) }
    }

    private var books: [Book] {
        let data = shelf.data
        var books = shelf.library + shelf.visibleBooks(data.samples)
        switch data.sort {
        case .recent:
            let order = data.recent + books.map(\.id)
            books.sort { (order.firstIndex(of: $0.id) ?? Int.max) < (order.firstIndex(of: $1.id) ?? Int.max) }
        case .author: books.sort { $0.author.localizedStandardCompare($1.author) == .orderedAscending }
        case .title: books.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        case .manual: break
        }
        return books
    }

    var body: some View {
        @Bindable var shelf = shelf
        ScrollView {
            Color.clear.frame(height: 14)
            if books.isEmpty {
                VStack(spacing: 12) {
                    Text("Library is Empty").bookHeading()
                    Text("Visit the store to add books and audiobooks to your library.")
                        .multilineTextAlignment(.center).frame(maxWidth: 260)
                    if !starters.isEmpty {
                        Button("Add Starter Books") {
                            let choices = starters
                            for book in choices.reversed() { shelf.acquire(book) }
                        }.buttonStyle(.borderedProminent)
                            .accessibilityIdentifier("library.starters")
                            .accessibilityHint(starters.map(\.title).joined(separator: ", "))
                            .padding(.top, 20)
                    }
                    Button("Import File") { importing = true }
                }.foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.top, 95)
            } else {
                inventory
                Text(summary).font(.footnote).foregroundStyle(.secondary)
                    .padding(.vertical, 22).accessibilityIdentifier("library.summary")
            }
        }
        .contentMargins(.horizontal, 26, for: .scrollContent)
        .navigationTitle("Library").toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(selecting ? .hidden : .automatic, for: .tabBar)
        .navigationDestination(item: $selectedShelf) { section in ShelfView(section: section) }
        .navigationDestination(item: $selectedCollection) { id in ShelfView(customID: id) }
        .sheet(isPresented: $collections) {
            NavigationStack {
                CollectionsView(onSelect: { group in
                    collections = false
                    selectedShelf = group
                }, onCustom: { collection in
                    collections = false
                    selectedCollection = collection
                })
                .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if selecting {
                    Button("Done", systemImage: "checkmark") { finish() }
                        .fontWeight(.semibold).accessibilityIdentifier("library.done")
                } else {
                    Button("Collections", systemImage: "text.alignleft") { collections = true }
                        .accessibilityIdentifier("books.collections")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                if selecting {
                    Button(selected.count == books.count ? "Deselect All" : "Select All") {
                        selected = selected.count == books.count ? [] : Set(books.map(\.id))
                    }
                } else {
                    Menu {
                        Button("Select", systemImage: "checkmark.circle") { selecting = true }.disabled(books.isEmpty)
                            .accessibilityIdentifier("library.select")
                        Button("Import File", systemImage: "plus") { importing = true }.accessibilityIdentifier("library.import")
                        Divider()
                        Picker("Layout", selection: $shelf.data.list) {
                            Label("Grid", systemImage: "square.grid.2x2").tag(false)
                            Label("List", systemImage: "list.bullet").tag(true)
                        }
                        Section("Sort by") {
                            Picker("Sort by", selection: $shelf.data.sort) {
                                ForEach(BookSort.allCases, id: \.self) { Text($0.rawValue) }
                            }
                        }
                        Toggle("Group Series", systemImage: "square.stack.3d.up", isOn: Binding(
                            get: { shelf.data.groupSeries == true },
                            set: { shelf.data.groupSeries = $0 }
                        )).accessibilityIdentifier("library.group")
                        DownloadPolicyMenu()
                    } label: { Image(systemName: "ellipsis") }
                    .accessibilityLabel("Library Options").accessibilityIdentifier("books.options")
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if selecting {
                HStack {
                    Button("Delete", systemImage: "trash", role: .destructive) { deleting = true }
                        .labelStyle(.iconOnly).accessibilityIdentifier("library.delete")
                    Spacer()
                    Button("Add to…", systemImage: "text.badge.plus") { choosing = true }
                        .accessibilityIdentifier("library.add")
                    Spacer()
                    ShareLink(item: books.filter { selected.contains($0.id) }.map(\.credit).joined(separator: "\n"))
                        .labelStyle(.iconOnly)
                }.padding().glassEffect().padding(.horizontal).disabled(selected.isEmpty)
            }
        }
        .overlay { if working { ProgressView("Importing…").padding(24).background(.regularMaterial, in: .rect(cornerRadius: 18)) } }
        .confirmationDialog(selected.count == 1 ? "Delete this item from this device?" : "Delete \(selected.count) items from this device?",
                            isPresented: $deleting, titleVisibility: .visible) {
            if books.contains(where: { selected.contains($0.id) && shelf.hasCopy($0) }) {
                Button("Remove Reading Copies") {
                    for book in shelf.books(Array(selected)) where shelf.hasCopy(book) { shelf.offload(book) }
                    finish()
                }.accessibilityIdentifier("library.offload")
            }
            Button("Delete from Library", role: .destructive) {
                for book in shelf.books(Array(selected)) { shelf.remove(book) }
                finish()
            }.accessibilityIdentifier("library.confirmDelete")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Deleting from Library also removes this device’s reading history, highlights and notes for the selection.")
        }
        .sheet(isPresented: $choosing, onDismiss: finish) {
            CollectionChooser(book: nil, batch: shelf.books(Array(selected)))
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: PublicationImporter.types) { result in
            guard case .success(let url) = result else {
                if case .failure(let error) = result { shelf.alert = error.localizedDescription }
                return
            }
            working = true
            Task {
                defer { working = false }
                do {
                    let book = try await Task.detached(priority: .userInitiated) { try PublicationImporter.copy(url) }.value
                    shelf.data.imports.insert(book, at: 0)
                    shelf.acquire(book)
                } catch { shelf.alert = error.localizedDescription }
            }
        }
    }

    private var entries: [LibraryItem] { LibraryItem.items(books, in: shelf) }
    private var summary: String {
        let grouped = entries.contains { $0.grouped }
        let singles = entries.count - (grouped ? 1 : 0)
        let count = "\(singles) \(singles == 1 ? "book" : "books")"
        if grouped { return singles == 0 ? "1 series" : count + ", 1 series" }
        return "\(books.count) \(books.count == 1 ? "Item" : "Items")"
    }

    @ViewBuilder private var inventory: some View {
        let titles = entries
        if shelf.data.list {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(titles) { item in
                    LibraryLine(item: item, selecting: selecting, active: item.members.isSubset(of: selected)) {
                        toggle(item)
                    }
                    Divider()
                }
            }
        } else if shelf.data.sort == .author {
            LazyVStack(alignment: .leading, spacing: 15) {
                ForEach(Array(Set(titles.map(\.author))).sorted(), id: \.self) { author in
                    Text(author.uppercased()).font(.caption.bold()).tracking(1.2)
                        .foregroundStyle(.secondary).padding(.leading, 6).padding(.top, 16)
                        .accessibilityAddTraits(.isHeader)
                    jacketGrid(titles.filter { $0.author == author })
                }
            }
        } else {
            jacketGrid(titles)
        }
    }

    private func jacketGrid(_ group: [LibraryItem]) -> some View {
        LazyVGrid(columns: [.init(.flexible(), alignment: .bottom), .init(.flexible(), alignment: .bottom)],
                  alignment: .center, spacing: 21) {
            ForEach(group) { item in
                LibraryJacket(item: item, selecting: selecting, active: item.members.isSubset(of: selected)) {
                    toggle(item)
                }
            }
        }
    }

    private func toggle(_ item: LibraryItem) {
        let ids = item.members
        if ids.isSubset(of: selected) { selected.subtract(ids) }
        else { selected.formUnion(ids) }
    }
    private func finish() { selecting = false; selected = [] }
}

struct CollectionsView: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var renameID: UUID?
    @State private var naming = false
    @State private var name = ""
    @FocusState private var focused: Bool
    var onSelect: ((Shelf) -> Void)?
    var onCustom: ((UUID) -> Void)?
    @State private var deleting: CollectionItem?
    private var canSave: Bool { shelf.validCollectionName(name, except: renameID) }
    var body: some View {
        List {
            Section {
                ForEach(Shelf.allCases) { group in
                    if let onSelect {
                        Button { onSelect(group) } label: { row(group: group, chevron: true) }
                            .accessibilityIdentifier("collection.\(group.id)")
                    } else { NavigationLink(value: Destination.shelf(group)) { row(group: group, chevron: false) } }
                }
            }
            Section {
                ForEach(shelf.data.collections) { item in
                    Group {
                        if let onCustom {
                            Button { onCustom(item.id) } label: {
                                HStack {
                                    Label(item.name, systemImage: "text.alignleft")
                                    Spacer()
                                    Text("\(item.members.count)").foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                                }
                            }
                            .accessibilityIdentifier("custom.\(item.name)")
                        } else { NavigationLink(item.name, value: Destination.collection(item.id)) }
                    }
                    .swipeActions {
                        Button("Delete", role: .destructive) { deleting = item }
                        Button("Rename") { name = item.name; renameID = item.id; naming = true }.tint(.blue)
                    }
                }
                .onMove { indices, offset in shelf.data.collections.move(fromOffsets: indices, toOffset: offset) }
                if naming {
                    HStack {
                        Image(systemName: "text.alignleft").foregroundStyle(.secondary)
                        TextField("Collection Name", text: $name)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .focused($focused).submitLabel(.done).onSubmit { saveName() }
                            .accessibilityIdentifier("books.collectionName")
                            .onAppear { focused = true }
                        Button("Cancel", systemImage: "xmark.circle.fill") { naming = false }
                            .labelStyle(.iconOnly).foregroundStyle(.secondary).buttonStyle(.borderless)
                    }
                    if !canSave && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text("This collection name is already in use.").font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    Button("New Collection…", systemImage: "plus") { name = ""; renameID = nil; naming = true }
                        .accessibilityIdentifier("books.newCollection")
                }
            }
        }
        .listStyle(.insetGrouped).navigationTitle("Collections").navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Delete Collection?", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { item in
            Button("Delete", role: .destructive) { shelf.data.collections.removeAll { $0.id == item.id } }
        } message: { item in Text("The books in “\(item.name)” will stay in your library.") }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if naming {
                    Button("Save", systemImage: "checkmark") { saveName() }.disabled(!canSave)
                        .accessibilityIdentifier("books.collectionSave")
                } else { EditButton() }
            }
        }
    }

    private func saveName() {
        guard canSave else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = shelf.data.collections.firstIndex(where: { $0.id == renameID }) {
            shelf.data.collections[index].name = trimmed
        } else { shelf.data.collections.append(CollectionItem(name: trimmed)) }
        naming = false
        focused = false
    }

    private func row(group: Shelf, chevron: Bool) -> some View {
        HStack {
            Label(group.rawValue, systemImage: group.icon)
            Spacer()
            let count = shelf.items(in: group).count
            if count > 0 { Text("\(count)").foregroundStyle(.secondary) }
            if chevron { Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary) }
        }.frame(minHeight: 28).contentShape(Rectangle())
    }
}

extension Bookshelf {
    func validCollectionName(_ input: String, except: UUID? = nil) -> Bool {
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        return !name.isEmpty && !data.collections.contains { $0.id != except && $0.name.localizedCaseInsensitiveCompare(name) == .orderedSame }
    }
}

struct CollectionChooser: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book?
    var batch: [Book] = []
    @State private var naming = false
    @State private var name = ""
    private var ids: [String] { book.map { [$0.id] } ?? batch.map(\.id) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Shelf.allCases.filter { $0 != .notes }) { group in
                        let available = group == .want || group == .finished
                        let items = shelf.items(in: group)
                        let contained = Set(ids).isSubset(of: Set(items.map(\.id)))
                        Button {
                            for selected in shelf.books(ids) {
                                if group == .want, shelf.data.want.contains(selected.id) == contained { shelf.toggleWant(selected) }
                                if group == .finished, (shelf.state(selected).completed != nil) == contained { shelf.toggleFinished(selected) }
                            }
                            dismiss()
                        } label: {
                            HStack {
                                Label(group.rawValue, systemImage: group.icon)
                                Spacer()
                                if contained && available { Image(systemName: "checkmark").foregroundStyle(.blue) }
                                else { Text(String(items.count)).foregroundStyle(.secondary) }
                            }
                        }.disabled(!available)
                    }
                }
                Section {
                ForEach(shelf.data.collections) { item in
                    let contained = Set(ids).isSubset(of: item.members)
                    Button {
                        guard let index = shelf.data.collections.firstIndex(where: { $0.id == item.id }) else { return }
                        if contained { shelf.data.collections[index].members.removeAll { ids.contains($0) } }
                        else { shelf.data.collections[index].members += ids.filter { !item.members.contains($0) } }
                        let subject = ids.count == 1 ? "This book was" : "These \(ids.count) books were"
                        shelf.notification = ShelfNotice(title: contained ? "Removed" : "Added", symbol: "checklist.checked",
                                                         detail: "\(subject) \(contained ? "removed from" : "added to") \(item.name).")
                        dismiss()
                    } label: {
                        HStack {
                            Label(item.name, systemImage: "text.alignleft")
                            Spacer()
                            if contained { Image(systemName: "checkmark").foregroundStyle(.blue) }
                        }
                    }.accessibilityIdentifier("choose.\(item.name)")
                }
                    Button("New Collection…", systemImage: "plus") { naming = true }
                }
            }
            .navigationTitle("Add to Collection").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert("New Collection", isPresented: $naming) {
                TextField("Name", text: $name)
                Button("Cancel", role: .cancel) {}
                Button("Save") {
                    shelf.data.collections.append(CollectionItem(name: name.trimmingCharacters(in: .whitespacesAndNewlines), members: ids))
                    name = ""
                }.disabled(!shelf.validCollectionName(name))
            }
        }.presentationDetents([.large])
    }
}

struct ShelfView: View {
    @Environment(Bookshelf.self) private var shelf
    var section: Shelf?
    var customID: UUID?
    @State private var adding = false
    private var collection: CollectionItem? { shelf.data.collections.first { $0.id == customID } }
    private var books: [Book] {
        if let section { return shelf.items(in: section) }
        return shelf.visibleBooks(collection?.members ?? [])
    }
    var body: some View {
        List {
            ForEach(books) { book in
                if section == .notes {
                    Section(book.title) {
                        ForEach(shelf.state(book).annotations) { entry in
                            Button { shelf.open(book, anchor: entry.location) } label: {
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(entry.excerpt).font(.system(.body, design: .serif)).background(annotationColors[entry.color].opacity(0.35))
                                    if !entry.note.isEmpty { Text(entry.note).foregroundStyle(.secondary) }
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                } else {
                    BookRow(book: book, openOnTap: shelf.owns(book) || shelf.isSample(book))
                        .swipeActions {
                            if let id = collection?.id {
                                Button("Remove", role: .destructive) {
                                    guard let index = shelf.data.collections.firstIndex(where: { $0.id == id }) else { return }
                                    shelf.data.collections[index].members.removeAll { $0 == book.id }
                                }
                            } else if section == .want {
                                Button("Remove", role: .destructive) { shelf.toggleWant(book) }
                            }
                        }
                }
            }.onMove(perform: (customID != nil || section == .want) ? moveBooks : nil)
        }
        .listStyle(.plain)
        .navigationTitle(section?.rawValue ?? collection?.name ?? "Collection")
        .overlay {
            if books.isEmpty {
                ContentUnavailableView("No Items", systemImage: section?.icon ?? "rectangle.stack",
                                       description: Text(customID == nil ? "Books that match this collection appear here." : "Tap Add to choose from your library."))
            }
        }
        .toolbar {
            if customID != nil { Button("Add") { adding = true } }
            if customID != nil || section == .want { EditButton() }
        }
        .sheet(isPresented: $adding) {
            NavigationStack {
                List(shelf.library) { book in
                    let included = collection?.members.contains(book.id) == true
                    Button {
                        guard let index = shelf.data.collections.firstIndex(where: { $0.id == customID }) else { return }
                        if included { shelf.data.collections[index].members.removeAll { $0 == book.id } }
                        else { shelf.data.collections[index].members.append(book.id) }
                    } label: {
                        HStack {
                            Cover(book: book, width: 36)
                            Text(book.title)
                            Spacer()
                            if included { Image(systemName: "checkmark").foregroundStyle(.blue) }
                        }
                    }
                }.navigationTitle("Choose Books")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { adding = false } } }
            }
        }
    }
    private func moveBooks(_ offsets: IndexSet, _ destination: Int) {
        var order = books.map(\.id)
        order.move(fromOffsets: offsets, toOffset: destination)
        let visible = Set(order)
        let original = section == .want ? shelf.data.want : collection?.members ?? []
        var next = order.makeIterator()
        let result = original.map { id in visible.contains(id) ? next.next() ?? id : id }
        if section == .want { shelf.data.want = result }
        else if let index = shelf.data.collections.firstIndex(where: { $0.id == customID }) {
            shelf.data.collections[index].members = result
        }
    }
}
