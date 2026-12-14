import SwiftUI

/// A snapshot has no dependency on the open page or its drawing history.
struct BrushNameEditor: View {
    let library: SwatchBook
    var editing: BrushPreset?
    let save: (String) -> Void
    @State private var name = ""
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    private var clean: String { BrushPreset.clean(name) }
    private var ready: Bool { library.availableBrushName(clean, excluding: editing?.id) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("Brush name", text: $name)
                            .focused($focused)
                            .accessibilityIdentifier("saved-brush-name")
                            .onSubmit(commit)
                        if !name.isEmpty {
                            Button { name = ""; focused = true } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain).accessibilityLabel("Clear name")
                            .accessibilityIdentifier("saved-brush-clear")
                        }
                    }
                } footer: {
                    if clean.count > 48 {
                        Text("Use up to 48 characters.").foregroundStyle(.red)
                    } else if !clean.isEmpty && !ready {
                        Text("That name is already in My brushes.").foregroundStyle(.red)
                    } else if editing == nil {
                        Text("Save a copy of your current tip and settings. Later changes leave the copy intact.")
                    }
                }
            }
            .navigationTitle(editing == nil ? "Save brush" : "Rename brush")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("saved-brush-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: commit).disabled(!ready)
                        .accessibilityIdentifier("saved-brush-commit")
                }
            }
            .onAppear {
                name = editing?.name ?? ""
                focused = true
            }
        }
        .preferredColorScheme(.dark)
        .presentationDetents([.height(254)])
    }

    private func commit() {
        guard ready else { return }
        save(clean)
        dismiss()
    }
}

struct SavedBrushList: View {
    @Bindable var session: CanvasSession
    @State private var renaming: BrushPreset?
    @State private var deleting: BrushPreset?

    var body: some View {
        if session.tools.brushes.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "paintbrush.pointed").font(.title)
                Text("My brushes").font(.headline)
                Text("Open Studio, adjust a tip and choose Save as brush.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center).padding(16)
            .frame(maxWidth: .infinity, minHeight: 205)
        } else {
            LazyVStack(spacing: 7) {
                ForEach(session.tools.brushes) { item in row(item) }
            }
            .sheet(item: $renaming) { preset in
                BrushNameEditor(library: session.tools, editing: preset) { title in
                    if session.tools.renameBrush(preset.id, to: title) { session.save() }
                }
            }
            .alert("Delete saved brush?", isPresented: Binding(
                get: { deleting != nil }, set: { if !$0 { deleting = nil } }
            ), presenting: deleting) { item in
                Button("Delete", role: .destructive) {
                    session.tools.removeBrush(item.id)
                    session.save()
                }
                Button("Cancel", role: .cancel) {}
            } message: { item in
                Text("Removing “\(item.name)” leaves the current tip and all artwork intact.")
            }
        }
    }

    private func row(_ item: BrushPreset) -> some View {
        let selected = item.matches(session.tools)
        return HStack(spacing: 5) {
            Button {
                session.tools = item.applied(to: session.tools)
                session.save()
                session.panel = nil
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name).font(.footnote.bold()).lineLimit(2)
                    Text(item.tip.nib.rawValue).font(.caption2).opacity(0.76)
                    Image(uiImage: thumbnail(item)).resizable().scaledToFit()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 10).padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("saved-brush-" + item.name)
            .accessibilityLabel(item.name)
            .accessibilityValue(item.tip.nib.rawValue)
            .accessibilityAddTraits(selected ? .isSelected : [])
            Menu {
                Button("Rename", systemImage: "pencil") { renaming = item }
                Button("Delete", systemImage: "trash", role: .destructive) { deleting = item }
            } label: {
                Image(systemName: "ellipsis").frame(width: 35, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Options for " + item.name)
            .accessibilityIdentifier("saved-brush-options-" + item.name)
        }
        .foregroundStyle(.white)
        .padding(.trailing, 4)
        .background(selected ? Color.blue : Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 9))
    }

    private func thumbnail(_ item: BrushPreset) -> UIImage {
        let tools = item.applied(to: SwatchBook())
        return PaintRenderer.image(CGSize(width: 310, height: 50), scale: 2) { context in
            PaintRenderer.draw(BrushIllustration.stroke(tools, pressureRamp: true), in: context)
        }
    }
}
