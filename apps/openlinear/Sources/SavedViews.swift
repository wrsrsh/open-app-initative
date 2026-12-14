import SwiftUI

struct SavedViewRow: View {
    @EnvironmentObject private var desk: LinearDesk
    let view: SavedIssueView
    var menu = false
    @State private var editing = false
    @State private var deleting = false

    var body: some View {
        Button { desk.show(.view(view.id)) } label: {
            HStack(spacing: 12) {
                Image(systemName: view.board ? "rectangle.split.3x1" : "line.3.horizontal.decrease.circle")
                    .foregroundStyle(LinearColor.violet).frame(width: 23)
                Text(view.title).lineLimit(2).multilineTextAlignment(.leading)
                Spacer()
                Text(String(desk.workspace.visible(view.scope, filter: view.filter).count))
                    .font(.subheadline).foregroundStyle(.secondary)
                if view.pinned && !menu { Image(systemName: "pin.fill").font(.caption).foregroundStyle(.secondary) }
            }.frame(minHeight: 32).contentShape(Rectangle())
        }.buttonStyle(.plain)
        .accessibilityIdentifier((menu ? "jump.saved." : "view.saved.") + view.title)
        .contextMenu {
            Button(view.pinned ? "Unpin" : "Pin to menu", systemImage: "pin") {
                var copy = view
                copy.pinned.toggle()
                desk.change { $0.saveView(copy) }
            }
            Button("Edit view", systemImage: "pencil") { editing = true }
            Button("Delete view", systemImage: "trash", role: .destructive) { deleting = true }
        }
        .sheet(isPresented: $editing) { SaveViewPanel(draft: view) }
        .confirmationDialog("Delete this view?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete view", role: .destructive) { desk.change { $0.removeView(view.id) } }
        } message: { Text("Your issues and projects will stay in this workspace.") }
    }
}

struct SaveViewPanel: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    @State var draft: SavedIssueView
    @State private var duplicate = false
    @FocusState private var naming: Bool
    private var existing: Bool { desk.workspace.savedViews.contains { $0.id == draft.id } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("View name", text: $draft.title).focused($naming).autocorrectionDisabled()
                        .accessibilityIdentifier("saved.name").onSubmit { naming = false }
                    Toggle("Pin to workspace menu", isOn: $draft.pinned).accessibilityIdentifier("saved.pin")
                } footer: {
                    if duplicate { Text("A view already uses this name.").foregroundStyle(.red) }
                    else { Text("Saved views follow the filters as issues change.") }
                }
                Section("Display") {
                    Picker("Layout", selection: $draft.board) {
                        Text("List").tag(false)
                        Text("Board").tag(true)
                    }.pickerStyle(.segmented)
                    if !draft.board { Toggle("Group by status", isOn: $draft.grouped) }
                }
                Section("Filters") {
                    LabeledContent("Matching issues", value: "\(desk.workspace.visible(draft.scope, filter: draft.filter).count)")
                    if let project = desk.workspace.project(draft.filter.project) { LabeledContent("Project", value: project.title) }
                    if !draft.filter.states.isEmpty {
                        LabeledContent("Status", value: draft.filter.states.map(\.rawValue).sorted().joined(separator: ", "))
                    }
                    if let person = desk.workspace.member(draft.filter.assignee) { LabeledContent("Assignee", value: person.name) }
                    if !draft.filter.query.isEmpty { LabeledContent("Search", value: draft.filter.query) }
                }
            }
            .navigationTitle(existing ? "Edit view" : "Save view").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var accepted = false
                        if desk.change({ accepted = $0.saveView(draft) }) {
                            if accepted { dismiss() } else { duplicate = true }
                        }
                    }.disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("saved.create")
                }
            }
        }
    }
}
