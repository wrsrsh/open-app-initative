import SwiftUI

/// A return path to the original starter issues. The normal issue detail screen
/// remains the single editor and the lesson never talks to a repository.
struct WorkspaceGuideView: View {
    @EnvironmentObject private var desk: LinearDesk
    @State private var confirmation: StarterTransition?
    private var progress: StarterProgress? { desk.workspace.starterProgress }

    var body: some View {
        Group {
            if let progress {
                List {
                    lesson(progress)
                    checklist(progress)
                }
                .listStyle(.insetGrouped)
            } else {
                ContentUnavailableView("Starter issues unavailable", systemImage: "list.bullet.rectangle")
            }
        }
        .navigationTitle("Workspace guide")
        .alert(item: $confirmation) { action in
            Alert(
                title: Text(action.title + "?"),
                message: Text("Change \(action.issue.code) from \(action.issue.status.rawValue) to \(action.next.status.rawValue) on this iPhone. The change will appear in issue activity."),
                primaryButton: .default(Text("Apply change")) { advance(action) },
                secondaryButton: .cancel()
            )
        }
    }

    private func advance(_ action: StarterTransition) {
        var updated = desk.workspace
        guard updated.advanceStarter(action) else {
            desk.error = "The issue has changed. Review the latest status before continuing."
            return
        }
        desk.change { $0 = updated }
    }

    private func lesson(_ progress: StarterProgress) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "arrow.triangle.branch").foregroundStyle(LinearColor.violet)
                        .accessibilityHidden(true)
                    Text("Sample pull request #42").font(.headline)
                }
                Text(progress.lesson.title + " · " + progress.project.code + " · " + progress.project.status.rawValue)
                    .font(.subheadline.weight(.medium)).accessibilityIdentifier("guide.lesson")
                Text(guidance(progress))
                    .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("guide.explanation")
            }.padding(.vertical, 7)
                .accessibilityElement(children: .contain)
            if let action = progress.transition {
                Button {
                    confirmation = action
                } label: {
                    Label(action.title, systemImage: icon(action.next))
                        .font(.body.weight(.medium)).foregroundStyle(LinearColor.violet).frame(minHeight: 36)
                }
                .accessibilityIdentifier("guide.advance")
            }
        } header: {
            Text("Local workflow")
        } footer: {
            Text("This example only updates your starter issue. It uses no repository or account.")
        }
    }

    private func guidance(_ progress: StarterProgress) -> String {
        let project = progress.project
        if project.deleted != nil {
            return "Restore \(project.code) from Archive to see the linked issue."
        }
        guard let next = progress.lesson.next else {
            return "Lesson complete. Open \(project.code) below to review its activity."
        }
        guard project.status == progress.lesson.status else {
            return "The issue changed outside the lesson. To continue, open \(project.code) below and change its status to \(progress.lesson.status.rawValue)."
        }
        switch next {
        case .opened: return "Link the sample to \(project.code) and move it to In Review."
        case .merged: return "Mark the reviewed issue Done by merging the sample."
        case .reverted: return "Revert the sample to return the issue to Todo and keep its history."
        case .draft: return "Start with the issue below."
        }
    }

    private func icon(_ event: PullRequestLesson) -> String {
        switch event {
        case .draft, .opened: "arrow.triangle.branch"
        case .merged: "checkmark.circle"
        case .reverted: "arrow.uturn.backward"
        }
    }

    private func checklist(_ progress: StarterProgress) -> some View {
        Section {
            ForEach(progress.rows) { issue in
                Button {
                    if issue.deleted == nil { desk.show(.issue(issue.id)) }
                    else { desk.show(.archive) }
                } label: {
                    row(issue)
                }
                .accessibilityLabel(issue.code + ", " + issue.title + ", " + status(issue))
                .accessibilityHint(issue.deleted == nil ? "Open issue" : "Open Archive to restore this issue")
                .accessibilityIdentifier("guide.issue." + issue.code)
            }
        } header: {
            Text("Starter issues · \(progress.completed) of \(progress.rows.count) done")
                .textCase(nil)
                .accessibilityLabel("\(progress.completed) of \(progress.rows.count) done")
                .accessibilityIdentifier("guide.progress")
        } footer: {
            Text("Open an issue to change its status or add a comment. Only issues marked Done count toward the total.")
        }
    }

    private func status(_ issue: LinearIssue) -> String {
        issue.deleted == nil ? issue.status.rawValue : "Archived"
    }

    private func row(_ issue: LinearIssue) -> some View {
        HStack(spacing: 12) {
            if issue.deleted == nil {
                IssueStateIcon(value: issue.status)
            } else {
                Image(systemName: "archivebox").foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(issue.title).font(.body.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                Text(issue.code + " · " + status(issue)).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 5)
        .foregroundStyle(.primary)
    }
}
