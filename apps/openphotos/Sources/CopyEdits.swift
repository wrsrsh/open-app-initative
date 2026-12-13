import SwiftUI

enum EditComponent: String, CaseIterable, Identifiable {
    case adjustments = "Adjustments", filter = "Filter", crop = "Crop"
    var id: Self { self }
}

extension Adjustment {
    var availableEdits: [EditComponent] {
        var result: [EditComponent] = []
        if !values.isEmpty { result.append(.adjustments) }
        if look != .original { result.append(.filter) }
        var neutral = self
        neutral.resetCrop()
        if neutral != self { result.append(.crop) }
        return result
    }
}

// Only selected adjustments enter this process-local clipboard. Never copy markup,
// signatures, or captured metadata from one picture into a different picture.
struct CopiedEdits {
    private let sections: Set<EditComponent>
    private let source: Adjustment

    init(_ edit: Adjustment, including sections: Set<EditComponent>) {
        self.sections = sections
        var copy = edit
        copy.annotations = []
        copy.eyeCorrections = nil
        source = copy
    }

    func apply(to target: inout Adjustment) {
        if sections.contains(.crop) {
            target.turns = source.turns
            target.flipped = source.flipped
            target.angle = source.angle
            target.ratio = source.ratio
            target.cropBox = source.cropBox
            target.reverseRatio = source.reverseRatio
            target.zoom = source.zoom
            target.x = source.x
            target.y = source.y
            target.vertical = source.vertical
            target.horizontal = source.horizontal
        }
        if sections.contains(.adjustments) { target.values = source.values }
        if sections.contains(.filter) {
            target.look = source.look
            target.strength = source.strength
        }
    }
}

struct CopyEditsSheet: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var sections: Set<EditComponent>
    let edit: Adjustment

    init(edit: Adjustment) {
        self.edit = edit
        _sections = State(initialValue: Set(edit.availableEdits))
    }

    var body: some View {
        NavigationStack {
            List(edit.availableEdits) { component in
                Button {
                    if !sections.insert(component).inserted { sections.remove(component) }
                } label: {
                    HStack {
                        Text(component.rawValue)
                        Spacer()
                        if sections.contains(component) {
                            Image(systemName: "checkmark").foregroundStyle(Color.accentColor)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(sections.contains(component) ? .isSelected : [])
                .accessibilityIdentifier("copyEdits.\(component.rawValue)")
            }
            .navigationTitle("Copy Edits")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Copy") {
                        library.copiedEdit = CopiedEdits(edit, including: sections)
                        dismiss()
                    }
                    .disabled(sections.isEmpty)
                    .accessibilityIdentifier("copyEdits.confirm")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
