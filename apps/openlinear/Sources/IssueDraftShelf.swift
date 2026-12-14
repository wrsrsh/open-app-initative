import SwiftUI

struct IssueDraftShelf: View {
    @EnvironmentObject private var desk: LinearDesk
    @State private var deleting: LinearIssue?
    private var book: LinearWorkspace { desk.workspace }

    var body: some View {
        List {
            if book.issueDrafts.isEmpty {
                ContentUnavailableView("No drafts", systemImage: "square.and.pencil",
                                       description: Text("Save an unfinished issue to pick it up here."))
            } else {
                Section {
                    ForEach(book.issueDrafts) { item in
                        Button { desk.modal = .create(item) } label: {
                            HStack(alignment: .top, spacing: 12) {
                                IssueStateIcon(value: item.status).padding(.top, 3)
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 4) {
                                        Text(book.team(item.team)?.name ?? item.team)
                                        if let project = book.project(item.project) {
                                            Text("·")
                                            Text(project.title)
                                        }
                                        Spacer()
                                        Text(item.modified, style: .relative).lineLimit(1)
                                    }.font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    Text(item.title.isEmpty ? "Untitled issue" : item.title)
                                        .font(.body.weight(.medium)).lineLimit(2)
                                    if !item.details.isEmpty {
                                        Text(item.details).font(.subheadline).lineLimit(2).foregroundStyle(.secondary)
                                    }
                                    HStack(spacing: 8) {
                                        Text(item.priority.rawValue)
                                        if let member = book.member(item.assignee) { Text("· " + member.name) }
                                        if !item.attachments.isEmpty {
                                            Label("\(item.attachments.count)", systemImage: "paperclip")
                                        }
                                    }.font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("draft.resume." + item.title)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button("Discard", systemImage: "trash") { deleting = item }.tint(.red)
                        }
                    }
                } footer: {
                    Text("Drafts stay on this device. An issue number is assigned when you create the issue.")
                }
            }
        }
        .listStyle(.plain)
        .navigationTitle("Drafts")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { desk.modal = .create(book.newIssue()) } label: { Image(systemName: "square.and.pencil") }
                    .accessibilityLabel("New Issue").accessibilityIdentifier("draft.new")
            }
        }
        .alert("Discard this draft?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), presenting: deleting) { item in
            Button("Discard", role: .destructive) { desk.change { $0.discardDraft(item.id) } }
            Button("Cancel", role: .cancel) {}
        } message: { item in
            Text(item.title.isEmpty ? "The description and attachments will be removed." : item.title)
        }
    }
}
