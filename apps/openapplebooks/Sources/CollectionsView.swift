import SwiftUI

struct CollectionsView: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var renameID: UUID?
    @State private var naming = false
    @State private var editing = false
    @State private var name = ""
    @FocusState private var focused: Bool
    var onSelect: ((Shelf) -> Void)?
    var onCustom: ((UUID) -> Void)?
    @State private var deleting: CollectionItem?
    @State private var revealed: UUID?
    private var canSave: Bool { shelf.validCollectionName(name, except: renameID) }
    private var hidden: Set<String> { shelf.data.hiddenShelves ?? [] }

    var body: some View {
        List {
            Section {
                ForEach(Shelf.allCases.filter { !hidden.contains($0.id) }) { group in
                    if editing {
                        HStack(spacing: 12) {
                            minus("Hide \(group.rawValue)", id: "hide.\(group.id)") {
                                shelf.data.hiddenShelves = hidden.union([group.id])
                            }
                            row(group: group, chevron: false)
                        }
                    } else if let onSelect {
                        Button { onSelect(group) } label: { row(group: group, chevron: true) }
                            .accessibilityIdentifier("collection.\(group.id)")
                    } else {
                        NavigationLink(value: Destination.shelf(group)) { row(group: group, chevron: false) }
                    }
                }
            }.disabled(naming)
            Section {
                ForEach(shelf.data.collections) { item in
                    if editing { editingRow(item) }
                    else { collection(item) }
                }
                .onMove { indices, offset in
                    revealed = nil
                    shelf.data.collections.move(fromOffsets: indices, toOffset: offset)
                }
                if naming { nameEntry }
                else if !editing {
                    Button("New Collection…", systemImage: "plus") { name = ""; renameID = nil; naming = true }
                        .accessibilityIdentifier("books.newCollection")
                }
            }
            if editing && !hidden.isEmpty {
                Section("Hidden Collections") {
                    ForEach(Shelf.allCases.filter { hidden.contains($0.id) }) { group in
                        Button("Show \(group.rawValue)", systemImage: "plus.circle.fill") {
                            shelf.data.hiddenShelves = hidden.subtracting([group.id])
                        }.buttonStyle(.borderless).accessibilityIdentifier("restore.\(group.id)")
                    }
                }
            }
        }
        .environment(\.editMode, .constant(editing ? .active : .inactive))
        .listStyle(.insetGrouped).navigationTitle("Collections").navigationBarTitleDisplayMode(.inline)
        .alert("Delete Collection?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), presenting: deleting) { item in
            Button("Cancel", role: .cancel) { revealed = nil }
            Button("Delete", role: .destructive) {
                shelf.data.collections.removeAll { $0.id == item.id }
                revealed = nil
            }
        } message: { item in
            Text("If you delete “\(item.name)”, the books in it will stay in Library.")
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if naming {
                    Button("Save", systemImage: "checkmark") { saveName() }.disabled(!canSave)
                        .accessibilityIdentifier("books.collectionSave")
                } else if editing {
                    Button("Done", systemImage: "checkmark") { editing = false; revealed = nil }
                        .accessibilityIdentifier("collections.done")
                } else {
                    Button("Edit") { editing = true }.accessibilityIdentifier("collections.edit")
                    if onSelect != nil { CloseButton() }
                }
            }
        }
    }

    private func minus(_ label: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "minus.circle.fill").font(.title3).foregroundStyle(.red)
                .frame(width: 32, height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.borderless).accessibilityLabel(label).accessibilityIdentifier(id)
    }

    private func editingRow(_ item: CollectionItem) -> some View {
        HStack(spacing: 10) {
            minus("Remove \(item.name)", id: "collections.remove.\(item.name)") {
                withAnimation(.snappy(duration: 0.18)) {
                    revealed = revealed == item.id ? nil : item.id
                }
            }
            Label(item.name, systemImage: "text.alignleft").lineLimit(1)
            Spacer(minLength: 0)
            if revealed == item.id {
                Button("Delete", role: .destructive) { deleting = item }
                    .buttonStyle(.borderedProminent).tint(.red)
                    .accessibilityIdentifier("collections.delete.\(item.name)")
                    .transition(.move(edge: .trailing))
            }
        }
    }

    private func collection(_ item: CollectionItem) -> some View {
        Group {
            if let onCustom {
                Button { onCustom(item.id) } label: {
                    HStack {
                        Label(item.name, systemImage: "text.alignleft")
                        Spacer()
                        Text("\(item.members.count)").foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                    }
                }.accessibilityIdentifier("custom.\(item.name)")
            } else { NavigationLink(item.name, value: Destination.collection(item.id)) }
        }
        .disabled(naming)
        .swipeActions(allowsFullSwipe: false) {
            Button("Delete", role: .destructive) { deleting = item }
            Button("Rename") { name = item.name; renameID = item.id; naming = true }.tint(.blue)
        }
    }

    @ViewBuilder private var nameEntry: some View {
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
                .accessibilityIdentifier("collections.cancel")
        }
        if !canSave && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text("This collection name is already in use.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func saveName() {
        guard canSave else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let index = shelf.data.collections.firstIndex(where: { $0.id == renameID }) {
            shelf.data.collections[index].name = trimmed
        } else { shelf.data.collections.insert(CollectionItem(name: trimmed), at: 0) }
        naming = false
        focused = false
    }

    private func row(group: Shelf, chevron: Bool) -> some View {
        HStack {
            Label(group.rawValue, systemImage: group.icon)
            Spacer()
            if !editing {
                let count = shelf.items(in: group).count
                if count > 0 { Text("\(count)").foregroundStyle(.secondary) }
                if chevron { Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary) }
            }
        }.frame(minHeight: 28).contentShape(Rectangle())
    }
}
