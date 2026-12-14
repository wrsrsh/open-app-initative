import SwiftUI

struct WorkspaceAppearanceSample: View {
    var dark: Bool
    var selected: Bool

    private var ink: Color { dark ? .white : .black }
    private var paper: Color { dark ? Color(white: 0.115) : .white }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 5) {
                RoundedRectangle(cornerRadius: 1).fill(LinearColor.violet.opacity(0.64))
                    .frame(width: 6, height: 6)
                ForEach(0..<6, id: \.self) { row in
                    Capsule().fill(ink.opacity(row == 2 ? 0.22 : 0.07))
                        .frame(width: row == 4 ? 15 : 21, height: 2.5)
                }
                Spacer(minLength: 0)
            }
            .padding(5)
            .background(ink.opacity(0.028))
            VStack(alignment: .leading, spacing: 0) {
                Capsule().fill(ink.opacity(0.2)).frame(width: 36, height: 3)
                    .padding(.vertical, 5)
                ForEach(0..<5, id: \.self) { index in
                    HStack(spacing: 4) {
                        Circle().stroke(index == 1 ? LinearColor.active : ink.opacity(0.24), lineWidth: 1)
                            .frame(width: 4, height: 4)
                        Capsule().fill(ink.opacity(0.14))
                            .frame(maxWidth: index == 2 ? 23 : 39, minHeight: 2.5, maxHeight: 2.5)
                        Spacer(minLength: 0)
                        Circle().fill(index.isMultiple(of: 2) ? LinearColor.violet.opacity(0.5) : ink.opacity(0.1))
                            .frame(width: 5, height: 5)
                    }
                    .frame(maxHeight: .infinity)
                    Divider().opacity(0.42)
                }
            }.padding(.horizontal, 6).padding(.vertical, 5)
        }
        .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84)
        .background(paper, in: RoundedRectangle(cornerRadius: 6))
        .overlay {
            RoundedRectangle(cornerRadius: 6)
                .stroke(selected ? LinearColor.violet : LinearColor.separator, lineWidth: selected ? 2 : 0.5)
        }
        .accessibilityHidden(true)
    }
}

struct WorkspaceTip: View {
    let tab: StarterTab
    let issues: [LinearIssue]
    let acknowledge: () -> Void
    @State private var showingGuide = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 5) {
                HStack(spacing: 6) {
                    IssueStateIcon(value: .todo)
                    IssueStateIcon(value: .doing)
                }
                HStack(spacing: 6) {
                    IssueStateIcon(value: .review)
                    IssueStateIcon(value: .done)
                }
            }
            .font(.system(size: 25))
            .accessibilityHidden(true)
            .padding(.bottom, 11)
            Text(tab == .all ? tab.rawValue : tab.rawValue + " issues")
                .font(.headline)
                .accessibilityIdentifier("intro.tipTitle")
            Text(guidance)
                .font(.subheadline).foregroundStyle(Color.primary.opacity(0.78)).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 16) {
                Button("Got it", action: acknowledge)
                    .buttonStyle(.borderedProminent).buttonBorderShape(.roundedRectangle(radius: 6))
                    .accessibilityIdentifier("intro.gotIt")
                Button("Documentation") { showingGuide = true }
                    .buttonStyle(.plain).accessibilityIdentifier("intro.statusGuide")
            }.font(.subheadline.weight(.medium)).padding(.top, 9)
        }
        .padding(.horizontal, 23).padding(.vertical, 25)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 10))
        .overlay { RoundedRectangle(cornerRadius: 10).stroke(LinearColor.separator) }
        .shadow(color: .black.opacity(0.05), radius: 12, y: 4)
        .sheet(isPresented: $showingGuide) {
            NavigationStack {
                List(Workflow.allCases) { state in
                    let count = issues.filter { $0.status == state }.count
                    HStack(spacing: 13) {
                        IssueStateIcon(value: state)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(state.rawValue)
                            Text(explanation(state)).font(.footnote).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(count.formatted()).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(state.rawValue), \(explanation(state))")
                    .accessibilityValue(count == 1 ? "1 issue" : "\(count) issues")
                    .accessibilityIdentifier("intro.count." + state.rawValue)
                }
                .navigationTitle("Issue status")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingGuide = false }.accessibilityIdentifier("intro.guideDone")
                    }
                }
            }.presentationDetents([.fraction(0.78), .large])
        }
    }

    private var guidance: String {
        switch tab {
        case .active:
            "Active issues are ready to start, in progress, or waiting for review. Tap an issue’s status circle to move it to a different stage."
        case .all:
            "This list includes every issue in the workspace, even finished work. Tap a status circle to reopen an issue or move it to the backlog."
        case .backlog:
            "Save ideas here until you’re ready to work on them. Tap the dashed circle and choose Todo to move an issue into Active."
        }
    }

    private func explanation(_ state: Workflow) -> String {
        switch state {
        case .triage: "Awaiting review"
        case .backlog: "Not scheduled yet"
        case .todo: "Ready to start"
        case .doing: "Work has started"
        case .review: "Awaiting feedback"
        case .done: "Completed"
        case .cancelled: "Closed without finishing"
        }
    }
}
