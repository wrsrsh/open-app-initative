import SwiftUI

struct WriterFolderEditor: View {
    @EnvironmentObject private var store: WriterStore
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var folder: WriterFolder
    private let creating: Bool

    init(folder: WriterFolder, creating: Bool) {
        _folder = State(initialValue: folder)
        self.creating = creating
    }

    private var clean: String { folder.name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var suggestion: String? {
        store.library.proposedFolderName(clean, parent: folder.parent, excluding: folder.id)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $folder.name).focused($focused)
                        .textInputAutocapitalization(.words).autocorrectionDisabled()
                        .accessibilityIdentifier("writer.folderName")
                        .onSubmit { if clean == suggestion { save() } }
                    if !clean.isEmpty {
                        if let suggestion, suggestion != clean {
                            Label("This name is already in use.", systemImage: "exclamationmark.circle")
                                .foregroundStyle(.secondary).font(.subheadline)
                            Button("Use “\(suggestion)”") { folder.name = suggestion }
                                .accessibilityIdentifier("writer.suggestFolder")
                        } else if suggestion == nil {
                            Text("Choose a name without slashes, colons or line breaks.").foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text((["On My iPhone"] + store.library.folderPath(folder.parent)).joined(separator: " / "))
                }
            }
            .navigationTitle(creating ? "New Folder" : "Rename Folder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(creating ? "Create" : "Save") { save() }
                        .disabled(clean.isEmpty || clean != suggestion)
                        .accessibilityIdentifier("writer.saveFolder")
                }
            }
            .onAppear { focused = true }
        }.presentationDetents([.medium, .large])
    }

    private func save() {
        var accepted = false
        guard store.edit({ accepted = $0.saveFolder(folder) }), accepted else { return }
        dismiss()
        if creating { store.path.append(.folder(folder.id)) }
    }
}

struct WriterFileMover: View {
    @EnvironmentObject private var store: WriterStore
    @Environment(\.dismiss) private var dismiss
    let file: Manuscript
    @State private var pending: DocumentMove?
    @State private var notice: String?

    private var folders: [WriterFolder] {
        store.library.folders.sorted { path($0).localizedStandardCompare(path($1)) == .orderedAscending }
    }
    private func path(_ item: WriterFolder) -> String { store.library.folderPath(item.id).joined(separator: " / ") }

    var body: some View {
        NavigationStack {
            List {
                if let notice { Text(notice).foregroundStyle(.secondary) }
                Section(file.name) {
                    destination(nil, title: "On My iPhone")
                    ForEach(folders) { folder in destination(folder.id, title: path(folder)) }
                }
            }
            .navigationTitle("Move To").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .alert("A document already has this name", isPresented: Binding(
                get: { pending != nil }, set: { if !$0 { pending = nil } }
            ), presenting: pending) { plan in
                Button("Cancel", role: .cancel) {}
                Button("Move and Rename") { move(plan) }
            } message: { plan in
                Text("Keep both documents by moving this one as “\(plan.finalName)”.")
            }
        }.presentationDetents([.medium, .large])
    }

    private func destination(_ id: UUID?, title: String) -> some View {
        Button {
            guard let plan = store.library.plannedMove(file.id, to: id) else { return }
            if plan.needsRename { pending = plan } else { move(plan) }
        } label: {
            HStack {
                Label(title, systemImage: id == nil ? "iphone" : "folder")
                Spacer()
                if id == file.parent { Image(systemName: "checkmark") }
            }.contentShape(Rectangle())
        }.disabled(id == file.parent).accessibilityIdentifier("writer.move." + title)
    }

    private func move(_ plan: DocumentMove) {
        var accepted = false
        guard store.edit({ accepted = $0.moveDocument(plan) }) else { return }
        if accepted { dismiss() }
        else { notice = "The destination has changed. Choose the folder again." }
    }
}
