import SwiftUI

struct ReadingList: View {
    @Environment(Bookshelf.self) private var shelf
    let customID: UUID?
    @State private var selecting = false
    @State private var selected = Set<String>()
    @State private var moving: String?
    @State private var adding = false
    @State private var removing = false
    @State private var choosing = false
    @State private var detail: Book?

    private var collection: CollectionItem? { shelf.data.collections.first { $0.id == customID } }
    private var title: String { customID == nil ? Shelf.want.rawValue : collection?.name ?? "Collection" }
    private var members: [String] { customID == nil ? shelf.data.want : collection?.members ?? [] }
    private var books: [Book] { shelf.visibleBooks(members) }
    private var selectedBooks: [Book] { books.filter { selected.contains($0.id) } }

    var body: some View {
        List {
            ForEach(books) { book in
                if selecting {
                    editRow(book)
                        .listRowInsets(EdgeInsets(top: 6, leading: 15, bottom: 6, trailing: 15))
                        .listRowSeparator(.hidden).listRowBackground(Color.clear)
                } else {
                    CollectionTitle(book: book) { detail = book }
                        .listRowInsets(EdgeInsets(top: 18, leading: 29, bottom: 18, trailing: 25))
                        .listRowSeparator(.hidden)
                        .swipeActions(allowsFullSwipe: false) {
                            Button("Remove", role: .destructive) { remove([book.id]) }
                        }
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle(title)
        .navigationDestination(item: $detail) { selected in BookDetail(book: selected) }
        .toolbar(selecting ? .hidden : .automatic, for: .tabBar)
        .toolbar { controls }
        .safeAreaInset(edge: .bottom) {
            if selecting { selectionActions }
        }
        .overlay(alignment: .top) {
            if books.isEmpty {
                VStack(spacing: 12) {
                    Text("No Books").font(.system(.title2, design: .serif, weight: .bold))
                    Text(customID == nil
                         ? "Choose Want to Read from the menu of any book or audiobook in the store."
                         : "Add books from your library to start this collection.")
                    Button("Add Books") { adding = true }.buttonStyle(.bordered)
                        .accessibilityIdentifier("shelf.add")
                }
                .multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.top, 82)
                .padding(.horizontal, 34)
            }
        }
        .sheet(isPresented: $adding) { chooseBooks }
        .sheet(isPresented: $choosing, onDismiss: stopEditing) {
            CollectionChooser(book: nil, batch: selectedBooks)
        }
        .alert("Remove from \(title)?", isPresented: $removing) {
            Button("Cancel", role: .cancel) {}
            Button("Remove", role: .destructive) { remove(selected); stopEditing() }
        } message: {
            Text("This changes only this reading list. Your Library will stay intact.")
        }
    }

    @ToolbarContentBuilder private var controls: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if selecting {
                Button(selected.count == books.count ? "Deselect All" : "Select All") {
                    selected = selected.count == books.count ? [] : Set(books.map(\.id))
                }.accessibilityIdentifier("shelf.all")
                Button("Done", systemImage: "checkmark") { stopEditing() }.accessibilityIdentifier("shelf.done")
            } else {
                Menu {
                    Button("Select", systemImage: "checkmark.circle") { selecting = true }
                        .disabled(books.isEmpty).accessibilityIdentifier("shelf.select")
                    Button("Add Books", systemImage: "plus") { adding = true }
                        .accessibilityIdentifier("shelf.include")
                    Divider()
                    DownloadPolicyMenu()
                } label: { Image(systemName: "ellipsis") }
                .accessibilityLabel("Collection Options").accessibilityIdentifier("shelf.options")
            }
        }
    }

    private var selectionActions: some View {
        HStack {
            Button("Remove", systemImage: "trash") { removing = true }.labelStyle(.iconOnly)
                .accessibilityIdentifier("shelf.remove")
            Spacer()
            Button("Add to…", systemImage: "text.badge.plus") { choosing = true }
                .accessibilityIdentifier("shelf.addTo")
            Spacer()
            ShareLink(item: selectedBooks.map(\.credit).joined(separator: "\n"))
                .labelStyle(.iconOnly)
        }
        .padding(18).glassEffect().padding(.horizontal).disabled(selected.isEmpty)
    }

    private var chooseBooks: some View {
        let available = shelf.library + shelf.visibleBooks(shelf.data.samples)
        return NavigationStack {
            List(available) { book in
                let included = members.contains(book.id)
                Button {
                    if included { remove([book.id]) }
                    else { setMembers(members + [book.id]) }
                } label: {
                    HStack(spacing: 12) {
                        Cover(book: book, width: 39)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(book.title).font(.headline)
                            Text(book.author).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: included ? "checkmark.circle.fill" : "circle")
                    }.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(book.credit).accessibilityAddTraits(included ? .isSelected : [])
                .accessibilityIdentifier("include.\(book.id)")
            }
            .overlay {
                if available.isEmpty {
                    ContentUnavailableView("Library is Empty", systemImage: "books.vertical",
                                           description: Text("Add a book from the store first."))
                }
            }
            .navigationTitle("Choose Books").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { adding = false }.accessibilityIdentifier("include.done")
                }
            }
        }
    }

    private func editRow(_ book: Book) -> some View {
        let lifted = moving == book.id
        let active = selected.contains(book.id)
        let row = books.firstIndex(of: book) ?? 0
        return HStack(spacing: 10) {
            Button {
                if !selected.insert(book.id).inserted { selected.remove(book.id) }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: active ? "checkmark.circle.fill" : "circle").font(.title3)
                        .foregroundStyle(active ? Color.primary : Color.secondary.opacity(0.55))
                    Cover(book: book, width: 62).opacity(lifted || active ? 1 : 0.48)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.title).font(.subheadline.bold()).lineLimit(3)
                        Text(book.author).font(.footnote).foregroundStyle(.secondary)
                        Text(book.genre).font(.caption2).foregroundStyle(.secondary)
                    }.multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }
            .accessibilityIdentifier("shelf.item.\(book.id)")
            .accessibilityAddTraits(active ? .isSelected : [])
            if lifted {
                VStack(spacing: 0) {
                    moveButton(book, to: row - 1, up: true)
                    moveButton(book, to: row + 1, up: false)
                }
            }
            Button {
                withAnimation(.snappy(duration: 0.18)) { moving = lifted ? nil : book.id }
            } label: {
                Image(systemName: lifted ? "checkmark.circle.fill" : "line.3.horizontal")
                    .font(.title3).foregroundStyle(.secondary)
                    .frame(width: 42, height: 66).contentShape(Rectangle())
            }
            .accessibilityIdentifier("shelf.grip.\(book.id)")
            .accessibilityLabel(lifted ? "Finish moving \(book.title)" : "Reorder \(book.title)")
            .accessibilityHint("Drag to another title, or tap for move controls.")
            .draggable(book.id) {
                HStack { Cover(book: book, width: 46); Text(book.title).font(.headline) }
                    .padding().background(Color(.systemBackground), in: .rect(cornerRadius: 12))
            }
        }
        .buttonStyle(.plain).padding(.vertical, 9).padding(.horizontal, 6)
        .background(Color(.systemBackground), in: .rect(cornerRadius: 12))
        .shadow(color: .black.opacity(lifted ? 0.18 : 0), radius: 13, y: 6)
        .scaleEffect(lifted ? 1.035 : 1)
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { ids, _ in
            guard let dropped = ids.first, dropped != book.id, books.contains(where: { $0.id == dropped }) else { return false }
            reorder(dropped, to: row)
            moving = nil
            return true
        }
    }

    private func moveButton(_ book: Book, to row: Int, up: Bool) -> some View {
        Button { reorder(book.id, to: row) } label: {
            Image(systemName: up ? "chevron.up" : "chevron.down")
                .frame(width: 38, height: 42).contentShape(Rectangle())
        }
        .disabled(!books.indices.contains(row))
        .accessibilityLabel(up ? "Move up" : "Move down")
        .accessibilityIdentifier((up ? "shelf.up." : "shelf.down.") + book.id)
    }

    private func stopEditing() {
        selecting = false
        moving = nil
        selected.removeAll()
    }

    private func setMembers(_ ids: [String]) {
        if customID == nil { shelf.data.want = ids }
        else if let index = shelf.data.collections.firstIndex(where: { $0.id == customID }) {
            shelf.data.collections[index].members = ids
        }
    }

    private func remove(_ ids: Set<String>) {
        setMembers(members.filter { !ids.contains($0) })
    }

    private func reorder(_ id: String, to index: Int) {
        let next = CollectionOrder.moving(id, to: index, visible: books.map(\.id), all: members)
        withAnimation(.snappy(duration: 0.22)) { setMembers(next) }
    }
}

private struct CollectionTitle: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    let detail: () -> Void
    var body: some View {
        let rating = shelf.state(book).rating
        let opens = shelf.owns(book) || shelf.isSample(book)
        HStack(alignment: .top, spacing: 18) {
            Button {
                if opens { shelf.open(book) } else { detail() }
            } label: {
                Cover(book: book, width: 119)
            }
            .accessibilityLabel(book.credit)
            .accessibilityIdentifier("row.\(book.id)")
            VStack(alignment: .leading, spacing: 4) {
                Button(action: detail) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.title).font(.headline).lineLimit(3)
                        Text(book.author).foregroundStyle(.secondary).font(.subheadline)
                        if rating > 0 {
                            Text(String(repeating: "★", count: rating)).font(.caption)
                        }
                        Text(book.summary).font(.footnote).foregroundStyle(.secondary).lineLimit(3)
                    }
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                }
                .accessibilityIdentifier("shelf.details.\(book.id)")
                Spacer(minLength: 2)
                HStack {
                    Button {
                        if shelf.owns(book) { shelf.open(book) } else { shelf.acquire(book) }
                    } label: {
                        Text(shelf.owns(book) ? book.button.uppercased() : "GET")
                            .font(.caption.bold()).padding(.horizontal, 19).padding(.vertical, 6)
                            .overlay(Capsule().stroke(.primary, lineWidth: 1))
                            .frame(minHeight: 40).contentShape(Rectangle())
                    }.accessibilityIdentifier("shelf.action.\(book.id)")
                    MoreButton(book: book)
                }
            }
            .frame(minHeight: book.kind == .audio ? 124 : 176)
        }.buttonStyle(.plain)
    }
}
