import SwiftUI

struct ProjectHeadingRow: View {
    @EnvironmentObject private var planner: Planner
    let project: Project
    let heading: Heading
    @Binding var sheet: PlannerSheet?
    @Binding var completed: Set<UUID>
    let finishEditing: () -> Void
    @State private var confirming = false
    @State private var deleting = false

    private var progress: ProjectProgress { planner.book.progress(in: project.id, under: heading.id) }
    private var collapsed: Bool { heading.collapsed == true }

    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 8) {
                Text(heading.title).font(.headline.bold()).lineLimit(2)
                    .strikethrough(progress.total > 0 && progress.remaining == 0)
                if progress.total > 0 {
                    Text("\(progress.finished)/\(progress.total)")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        .accessibilityLabel(progress.summary)
                        .accessibilityIdentifier("heading.progress." + heading.title)
                }
                Spacer(minLength: 3)
                if progress.total > 0 {
                    Button { fold(!collapsed) } label: {
                        Image(systemName: "chevron.right").rotationEffect(.degrees(collapsed ? 0 : 90))
                            .font(.caption.weight(.medium)).frame(width: 33, height: 36)
                    }
                    .accessibilityLabel((collapsed ? "Expand " : "Collapse ") + heading.title)
                    .accessibilityIdentifier("heading.fold." + heading.title)
                }
                Menu { menu } label: { Image(systemName: "ellipsis").frame(width: 35, height: 36) }
                    .accessibilityLabel("Options for " + heading.title)
                    .accessibilityIdentifier("heading.options." + heading.title)
            }
            .foregroundStyle(Color.accentColor).buttonStyle(.plain)
            Divider()
        }
        .padding(.top, 17).padding(.bottom, 8)
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { values, _ in
            let ids = Set(values.compactMap(UUID.init(uuidString:)))
            guard !ids.isEmpty else { return false }
            finishEditing()
            var moved = false
            return planner.edit({ moved = $0.assign(ids, to: heading.id, in: project.id) }) && moved
        }
        .alert("Complete \(heading.title)?", isPresented: $confirming) {
            Button("Complete") {
                planner.edit { $0.finishHeading(heading.id, in: project.id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Finish the \(progress.remaining) remaining to-dos. Repeating to-dos will stay scheduled.")
        }
        .alert("Delete \(heading.title)?", isPresented: $deleting) {
            Button("Delete Heading", role: .destructive) {
                planner.edit { $0.removeHeading(heading.id, project: project.id) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("All to-dos will stay in \(project.title).") }
    }

    @ViewBuilder private var menu: some View {
        Button("Add To-Do", systemImage: "plus") {
            fold(false)
            sheet = .editor(planner.newTask(in: .project(project.id), heading: heading.id), nil)
        }
        Button("Rename Heading", systemImage: "pencil") {
            finishEditing()
            sheet = .heading(project.id, heading)
        }
        if progress.finished > 0 {
            let opened = completed.contains(heading.id)
            Button(opened ? "Hide Completed" : "Show Completed", systemImage: "checkmark.square") {
                fold(false)
                if opened { completed.remove(heading.id) } else { completed.insert(heading.id) }
            }
        }
        if progress.remaining > 0 {
            Button("Complete Heading", systemImage: "checkmark.circle") {
                finishEditing()
                confirming = true
            }
        }
        Divider()
        Button("Delete Heading", systemImage: "trash", role: .destructive) {
            finishEditing()
            deleting = true
        }
    }

    private func fold(_ value: Bool) {
        finishEditing()
        guard collapsed != value else { return }
        withAnimation(.snappy) {
            _ = planner.edit { $0.fold(heading.id, in: project.id, collapsed: value) }
        }
    }
}
