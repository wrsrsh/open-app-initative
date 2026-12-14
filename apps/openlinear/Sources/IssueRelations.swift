import SwiftUI

private extension IssueRelation.Kind {
    var icon: String {
        switch self {
        case .related: "link"
        case .blocks: "exclamationmark.octagon"
        case .blocked: "minus.circle"
        }
    }

    var tint: Color {
        switch self {
        case .related: .secondary
        case .blocks: .orange
        case .blocked: .red
        }
    }
}

struct IssueLinks: View {
    @EnvironmentObject private var desk: LinearDesk
    let item: LinearIssue
    @State private var removing: IssueRelation?
    @State private var confirming = false

    var body: some View {
        let links = desk.workspace.connections(to: item.id)
        if !links.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(links) { link in
                    if let other = desk.workspace.issue(link.other(item.id)) {
                        row(other, via: link)
                    }
                }
            }
            .alert("Remove relation?", isPresented: $confirming, presenting: removing) { relation in
                Button("Remove", role: .destructive) {
                    desk.change { $0.unlink(relation.id) }
                }
                Button("Cancel", role: .cancel) {}
            } message: { relation in
                if let other = desk.workspace.issue(relation.other(item.id)) {
                    Text("\(item.code) and \(other.code) will no longer be linked. Both issues will stay in your workspace.")
                }
            }
        }
    }

    private func row(_ other: LinearIssue, via link: IssueRelation) -> some View {
        let kind = link.label(from: item.id)
        return HStack(spacing: 8) {
            Button { desk.show(.issue(other.id)) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Label(kind.rawValue, systemImage: kind.icon)
                        .font(.caption.weight(.medium)).foregroundStyle(kind.tint)
                    HStack(spacing: 7) {
                        IssueStateIcon(value: other.status)
                        Text(other.code).foregroundStyle(.secondary)
                        Text(other.title).lineLimit(1)
                    }.font(.subheadline)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("relation.open." + other.code)
            Button {
                removing = link
                confirming = true
            } label: {
                Image(systemName: "xmark").font(.caption).frame(width: 40, height: 40)
                    .foregroundStyle(.secondary).contentShape(Rectangle())
            }.accessibilityLabel("Remove relation to " + other.code)
                .accessibilityIdentifier("relation.unlink." + other.code)
        }
        .padding(.leading, 12).padding(.vertical, 9)
        .background(LinearColor.fill, in: RoundedRectangle(cornerRadius: 10))
    }
}

struct IssueRelationPicker: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    let item: LinearIssue
    @State private var kind = IssueRelation.Kind.related
    @State private var query = ""
    @State private var cycle = false

    var body: some View {
        NavigationStack {
            let matches = desk.workspace.relatedCandidates(for: item.id, matching: query)
            List {
                Section {
                    Picker("Relationship to \(item.code)", selection: $kind) {
                        ForEach(IssueRelation.Kind.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }.pickerStyle(.segmented)
                    HStack {
                        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                        TextField("Find an issue", text: $query).autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                            .accessibilityIdentifier("relation.search")
                    }
                } header: {
                    Text(item.code + "   " + item.title).lineLimit(2)
                }
                Section(desk.workspace.team(item.team)?.name ?? item.team) {
                    if matches.isEmpty {
                        ContentUnavailableView("No issues to link", systemImage: "link",
                            description: Text("Choose an issue on the same team that isn’t already linked."))
                    }
                    ForEach(matches) { other in
                        Button {
                            var linked = false
                            if desk.change({ linked = $0.connect(item.id, to: other.id, kind: kind) }) {
                                if linked { dismiss() } else { cycle = true }
                            }
                        } label: {
                            HStack(spacing: 11) {
                                IssueStateIcon(value: other.status)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(other.code).font(.caption).foregroundStyle(.secondary)
                                    Text(other.title).font(.callout).lineLimit(2)
                                }
                                Spacer()
                                Image(systemName: kind.icon).foregroundStyle(kind.tint)
                            }.contentShape(Rectangle()).padding(.vertical, 3)
                        }.buttonStyle(.plain).accessibilityIdentifier("relation.pick." + other.code)
                    }
                }
            }
            .listStyle(.plain).scrollDismissesKeyboard(.immediately)
            .navigationTitle("Add relation").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("relation.cancel")
                }
            }
            .alert("Circular dependency", isPresented: $cycle) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("This would create a chain of issues that block each other. Choose Related or change the direction.")
            }
        }
    }
}

struct IssueDrafts: View {
    @EnvironmentObject private var desk: LinearDesk
    var body: some View {
        let pending = desk.workspace.activeIssues.filter { desk.workspace.savedComment($0.id) != CommentDraft() }
        if !pending.isEmpty {
            Section("Drafts") {
                ForEach(pending) { item in
                    let draft = desk.workspace.savedComment(item.id)
                    Button { desk.show(.issue(item.id)) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Label(item.code + "   " + item.title, systemImage: "square.and.pencil")
                                .font(.subheadline.weight(.medium)).lineLimit(1)
                            Text(draft.text.isEmpty ? "Unsent reply" : draft.text)
                                .font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                        }.padding(.vertical, 3)
                    }.buttonStyle(.plain).accessibilityIdentifier("draft.comment." + item.code)
                }
            }
        }
    }
}
