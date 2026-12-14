import SwiftUI

private struct SetupCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 18, content: content)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.vertical, 21)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).stroke(LinearColor.separator) }
            .shadow(color: .black.opacity(0.08), radius: 11, y: 4)
    }
}

private struct SetupHeading: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 14) {
            Text(title).font(.system(size: 26, weight: .medium)).tracking(-0.45)
            Text(detail).foregroundStyle(Color.primary.opacity(0.76)).lineSpacing(2)
        }.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }
}

private struct SetupButton: View {
    let title: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(LinearColor.violet, in: RoundedRectangle(cornerRadius: 7))
        }.accessibilityIdentifier(identifier)
    }
}

struct PullRequestStep: View {
    let prefix: String
    @Binding var lesson: PullRequestLesson
    let proceed: () -> Void
    @State private var preview = false

    var body: some View {
        VStack(spacing: 23) {
            Image(systemName: "arrow.triangle.branch")
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(.secondary).accessibilityHidden(true)
            SetupHeading(title: "Try the GitHub workflow",
                         detail: "See how a pull request can update an issue with a local example.")
            SetupCard {
                fact("Sample pull request #42 links to \(prefix)-3 in your starter workspace.")
                fact("Opening, merging and reverting the sample each change the issue’s status.")
                fact("No repository, sign-in or network connection is used.")
            }
            .font(.subheadline)
            SetupButton(title: lesson == .draft ? "Try the local example" : "Review sample · " + lesson.title,
                        identifier: "intro.preview") { preview = true }
            Button {
                proceed()
            } label: {
                Text(lesson == .draft ? "I’ll do this later" : "Continue")
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain).accessibilityIdentifier("intro.tools")
        }
        .sheet(isPresented: $preview) {
            PullRequestPreview(prefix: prefix, progress: lesson) { result in
                lesson = result
                preview = false
            }
        }
    }

    private func fact(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: "checkmark").foregroundStyle(LinearColor.violet).accessibilityHidden(true)
            Text(text).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PullRequestPreview: View {
    @Environment(\.dismiss) private var dismiss
    let prefix: String
    @State var progress: PullRequestLesson
    let apply: (PullRequestLesson) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Label("Local example", systemImage: "iphone")
                        .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Add the project outline").font(.title2.bold())
                        Text("Pull request #42 · " + progress.title).foregroundStyle(.secondary)
                            .accessibilityIdentifier("preview.pull")
                    }
                    SetupCard {
                        Text(prefix + "-3").font(.subheadline).foregroundStyle(.secondary)
                        Text("Create your first project").font(.headline)
                        HStack {
                            IssueStateIcon(value: progress.status)
                            Text(progress.status.rawValue).accessibilityIdentifier("preview.status")
                        }
                    }
                    Text("Choose a sample state. It will appear in the starter issue’s activity after you finish setup.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let next = progress.next {
                        SetupButton(title: actionTitle, identifier: "preview.advance") { progress = next }
                    }
                    Button("Reset sample") { progress = .draft }
                        .disabled(progress == .draft).accessibilityIdentifier("preview.reset")
                }.padding(24)
            }
            .navigationTitle("Pull request")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("preview.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { apply(progress) }.accessibilityIdentifier("preview.apply")
                }
            }
        }
    }

    private var actionTitle: String {
        switch progress {
        case .draft: "Open pull request"
        case .opened: "Merge pull request"
        case .merged: "Revert merge"
        case .reverted: "Reverted"
        }
    }
}

struct LocalTeammatesStep: View {
    @Binding var owner: String
    @Binding var selected: Set<PracticeTeammate>
    let proceed: () -> Void
    @State private var picking = false
    @FocusState private var renaming: Bool

    private var names: String {
        PracticeTeammate.allCases.filter(selected.contains).map(\.rawValue).joined(separator: ", ")
    }

    var body: some View {
        VStack(spacing: 25) {
            SetupHeading(title: "Build your local team",
                         detail: "Choose fictional teammates to try assignments. No invitations are sent.")
            SetupCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your display name").font(.subheadline.weight(.medium))
                    TextField("You", text: $owner).focused($renaming)
                        .submitLabel(.done).onSubmit { renaming = false }
                        .textFieldStyle(.roundedBorder).accessibilityIdentifier("intro.profile")
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Local teammates").font(.subheadline.weight(.medium))
                    Button {
                        renaming = false
                        picking = true
                    } label: {
                        Text(selected.isEmpty ? "Select example profiles" : names)
                            .foregroundStyle(selected.isEmpty ? Color.secondary : Color.primary)
                            .multilineTextAlignment(.leading).padding(12)
                            .frame(maxWidth: .infinity, minHeight: 53, alignment: .leading)
                            .overlay { RoundedRectangle(cornerRadius: 6).stroke(LinearColor.separator) }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("intro.member")
                }
            }
            .onChange(of: owner) { _, name in
                let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
                selected = selected.filter { $0.rawValue.localizedCaseInsensitiveCompare(value) != .orderedSame }
            }
            SetupButton(title: "Continue", identifier: "intro.teammates", action: proceed)
            Button("I’ll do this later") { selected.removeAll(); proceed() }
                .frame(minHeight: 44).buttonStyle(.plain).accessibilityIdentifier("intro.skip")
        }
        .sheet(isPresented: $picking) {
            PracticeDirectory(owner: owner, choices: selected) { result in
                selected = result
                picking = false
            }
        }
    }
}

private struct PracticeDirectory: View {
    @Environment(\.dismiss) private var dismiss
    let owner: String
    @State var choices: Set<PracticeTeammate>
    let apply: (Set<PracticeTeammate>) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(PracticeTeammate.allCases) { option in
                        let selected = choices.contains(option)
                        Button {
                            if selected { choices.remove(option) } else { choices.insert(option) }
                        } label: {
                            HStack(spacing: 13) {
                                TeamAvatar(person: option.person, size: 35)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(option.rawValue).foregroundStyle(.primary)
                                    Text(option.address).font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selected ? LinearColor.violet : Color.secondary)
                            }
                            .frame(minHeight: 52).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(option.rawValue.localizedCaseInsensitiveCompare(owner.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("member." + option.id)
                    }
                } footer: {
                    Text("Selected profiles are added on this iPhone. These sample addresses cannot receive messages.")
                }
            }
            .navigationTitle("Example teammates").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("members.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { apply(choices) }.accessibilityIdentifier("members.apply")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct IssuePreferencesStep: View {
    @Binding var preferences: SetupInboxPreferences
    let proceed: () -> Void
    @State private var preview: SetupInboxPreferences?

    var body: some View {
        // Read the current selection in the step so changes to either switch
        // refresh the button as well as the switch's own label.
        let selection = preferences
        VStack(spacing: 25) {
            SetupHeading(title: "Subscribe to updates",
                         detail: "Choose the updates you want to see in this workspace’s Inbox.")
            SetupCard {
                option("Project updates", detail: "See a new entry when a project update is posted.",
                       value: $preferences.projects, key: "intro.updatesToggle")
                Divider()
                option("Issue assignments", detail: "Find out when an issue is assigned to you.",
                       value: $preferences.assignments, key: "intro.assignments")
                Divider()
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("On this iPhone").font(.subheadline.weight(.medium))
                        Text("No emails or external subscriptions.").font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { preview = selection } label: {
                        Text("Preview").frame(minHeight: 34).contentShape(Rectangle())
                    }
                    .buttonStyle(.bordered)
                    .accessibilityValue("\(selection.examples.count) selected")
                    .accessibilityIdentifier("intro.previewUpdates")
                }
            }
            SetupButton(title: "Continue", identifier: "intro.preferences", action: proceed)
        }
        .sheet(item: $preview) { snapshot in
            NavigationStack {
                List {
                    if snapshot.examples.isEmpty {
                        Text("No updates selected").foregroundStyle(.secondary)
                    }
                    ForEach(snapshot.examples, id: \.self) { entry in
                        let project = entry == .project
                        Label(entry.rawValue, systemImage: project ? "square.grid.2x2" : "person")
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(entry.rawValue)
                            .accessibilityIdentifier(project ? "updates.project" : "updates.assignment")
                    }
                }
                .navigationTitle("Inbox preview").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { preview = nil }.accessibilityIdentifier("updates.done")
                    }
                }
            }.presentationDetents([.medium, .large])
        }
    }

    private func option(_ title: String, detail: String, value: Binding<Bool>, key: String) -> some View {
        Toggle(isOn: value) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.body.weight(.medium))
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(LinearColor.violet)
        .accessibilityIdentifier(key)
    }
}
