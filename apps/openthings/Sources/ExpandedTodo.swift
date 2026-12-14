import SwiftUI

struct ExpandedTodo: View {
    @Binding var draft: Todo
    var save: () -> Void
    var open: () -> Void
    var complete: () -> Void
    var panel: (PlannerSheet) -> Void

    var body: some View {
        VStack(spacing: 15) {
            HStack(alignment: .top, spacing: 9) {
                Button(action: complete) { Image(systemName: "square").foregroundStyle(.tertiary) }
                    .accessibilityLabel("Complete \(draft.title)").accessibilityIdentifier("expanded.complete").padding(.top, 4)
                VStack(alignment: .leading, spacing: 11) {
                    TextField("To-Do", text: $draft.title, axis: .vertical)
                        .font(.system(size: 19)).accessibilityIdentifier("expanded.title")
                    TextField("Notes", text: $draft.notes, axis: .vertical).lineLimit(5...)
                        .font(.system(size: 18)).lineSpacing(1).accessibilityIdentifier("expanded.notes")
                    if draft.start != nil || draft.deadline != nil {
                        HStack(spacing: 14) {
                            if let start = draft.start {
                                Button { panel(.schedule([draft.id], false)) } label: {
                                    Label(draft.evening ? "This Evening" : start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)),
                                          systemImage: draft.evening ? "moon.fill" : "calendar")
                                }.foregroundStyle(ThingsColor.blue).accessibilityIdentifier("expanded.schedule")
                            }
                            if let due = draft.deadline {
                                Button { panel(.schedule([draft.id], true)) } label: {
                                    Label(due.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)), systemImage: "flag.fill")
                                }.foregroundStyle(ThingsColor.flag).accessibilityIdentifier("expanded.due")
                            }
                        }.font(.footnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.78)
                    }
                    ForEach($draft.checks) { $check in
                        Button { check.checked.toggle() } label: {
                            Label(check.text, systemImage: check.checked ? "checkmark.circle" : "circle")
                                .strikethrough(check.checked)
                        }.accessibilityIdentifier("expanded.check." + check.text)
                    }
                }
            }
            HStack(spacing: 24) {
                Button("Done", action: save).font(.subheadline.weight(.medium)).foregroundStyle(ThingsColor.blue)
                    .accessibilityIdentifier("expanded.done")
                Spacer()
                Button { panel(.schedule([draft.id], false)) } label: { Image(systemName: "calendar") }
                    .accessibilityLabel("When")
                Button { panel(.tags([draft.id])) } label: { Image(systemName: "tag") }.accessibilityLabel("Tags")
                Button(action: open) { Image(systemName: "checklist") }.accessibilityLabel("Edit Details")
                    .accessibilityIdentifier("expanded.details")
                Button { panel(.schedule([draft.id], true)) } label: { Image(systemName: "flag") }
                    .accessibilityLabel("Deadline")
            }.foregroundStyle(.secondary).font(.system(size: 19)).padding(.top, 19)
        }
        .buttonStyle(.plain)
        .padding(.vertical, 21).padding(.horizontal, 16)
        .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.13), radius: 12, y: 3)
        .padding(.vertical, 12)
    }
}
