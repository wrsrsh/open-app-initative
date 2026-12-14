import SwiftUI

struct ExpandedTodo: View {
    @Binding var draft: Todo
    var savedTitle: String
    var save: () -> Void
    var open: () -> Void
    var complete: () -> Void
    var panel: (PlannerSheet) -> Void

    var body: some View {
        VStack(spacing: 15) {
            HStack(alignment: .top, spacing: 3) {
                Button(action: complete) {
                    Image(systemName: "square").font(.system(size: 19, weight: .light))
                        .foregroundStyle(.secondary.opacity(0.65)).frame(width: 34, height: 44)
                        .contentShape(Rectangle())
                }
                .padding(.top, -10).padding(.leading, -8)
                .accessibilityLabel("Complete \(draft.title)").accessibilityIdentifier("expanded.complete")
                VStack(alignment: .leading, spacing: 11) {
                    TextField(savedTitle, text: $draft.title, axis: .vertical)
                        .accessibilityLabel("To-Do")
                        .font(.system(size: 20)).accessibilityIdentifier("expanded.title")
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .lineLimit((draft.notes.isEmpty ? 2 : 5)...)
                        .font(.system(size: 18)).lineSpacing(2).accessibilityIdentifier("expanded.notes")
                    if !draft.tags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(draft.tags, id: \.self) { tag in
                                    Button { panel(.tags([draft.id])) } label: {
                                        Text(tag).font(.footnote.weight(.medium))
                                            .padding(.horizontal, 11).padding(.vertical, 5)
                                            .foregroundStyle(ThingsColor.tag)
                                            .background(ThingsColor.tag.opacity(0.14), in: Capsule())
                                            .frame(minHeight: 34).contentShape(Rectangle())
                                    }
                                    .accessibilityLabel("Edit tags, " + tag)
                                    .accessibilityIdentifier("expanded.tag." + tag)
                                }
                            }
                        }
                    }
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
                            Label(check.text, systemImage: check.checked ? "checkmark.circle.fill" : "circle")
                                .strikethrough(check.checked)
                                .foregroundStyle(check.checked ? Color.secondary : Color.primary)
                                .frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(check.checked ? .isSelected : [])
                        .accessibilityValue(check.checked ? "Completed" : "Incomplete")
                        .accessibilityIdentifier("expanded.check." + check.text)
                    }
                }
            }
            HStack(spacing: 0) {
                Button("Done", action: save).font(.subheadline.weight(.medium)).foregroundStyle(ThingsColor.blue)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityIdentifier("expanded.done")
                Spacer()
                tool("calendar", label: "When", key: "when") { panel(.schedule([draft.id], false)) }
                tool("tag", label: "Tags", key: "tags") { panel(.tags([draft.id])) }
                tool("checklist", label: "Edit Details", key: "details", perform: open)
                tool("flag", label: "Deadline", key: "deadline") { panel(.schedule([draft.id], true)) }
            }.foregroundStyle(.secondary).font(.system(size: 19)).padding(.top, 1).padding(.trailing, -7)
        }
        .buttonStyle(.plain)
        .padding(.top, 21).padding(.bottom, 8).padding(.horizontal, 16)
        .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.13), radius: 12, y: 3)
        .padding(.vertical, 12)
    }

    private func tool(_ icon: String, label: String, key: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Image(systemName: icon).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(label).accessibilityIdentifier("expanded." + key)
    }
}
