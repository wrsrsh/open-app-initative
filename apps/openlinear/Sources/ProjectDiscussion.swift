import SwiftUI

struct UpdateReactions: View {
    @EnvironmentObject private var desk: LinearDesk
    let project: UUID
    let update: ProjectUpdate

    var body: some View {
        Menu {
            ForEach(["👍", "👀", "🎉", "❤️"], id: \.self) { symbol in
                Button(symbol) { toggle(symbol) }.accessibilityIdentifier("reaction.pick." + symbol)
            }
        } label: {
            Image(systemName: "face.smiling").frame(width: 28, height: 32)
        }.accessibilityLabel("Add reaction").accessibilityIdentifier("project.react")
        ForEach(update.symbols, id: \.self) { symbol in
            let people = update.reactions?[symbol] ?? []
            let active = people.contains(desk.workspace.me)
            Button { toggle(symbol) } label: {
                Text("\(symbol) \(people.count)").font(.footnote)
                    .foregroundStyle(active ? LinearColor.violet : Color.secondary)
                    .padding(.horizontal, 7).frame(height: 29)
                    .background(active ? LinearColor.violet.opacity(0.12) : LinearColor.fill, in: Capsule())
            }
            .accessibilityIdentifier("project.reaction." + symbol)
            .accessibilityValue(people.sorted().compactMap { desk.workspace.member($0)?.name }.joined(separator: ", "))
        }
    }

    private func toggle(_ symbol: String) {
        desk.change { $0.changeUpdate(update.id, in: project, .react(symbol)) }
    }
}

struct ProjectDiscussion: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    let project: UUID
    let update: UUID
    @State private var revision: IssueEvent?
    @State private var replacement = ""
    @State private var deleting: IssueEvent?
    @FocusState private var typing: Bool

    private var book: LinearWorkspace { desk.workspace }

    var body: some View {
        NavigationStack {
            Group {
                if let item = book.update(update, in: project) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            Label(item.health.rawValue, systemImage: item.health.icon)
                                .foregroundStyle(item.health.color).font(.subheadline)
                            RichIssueText(value: item.text)
                            HStack(spacing: 7) { UpdateReactions(project: project, update: item) }
                                .foregroundStyle(.secondary).buttonStyle(.plain)
                            Divider()
                            Text("Comments").font(.headline)
                            if item.comments.isEmpty {
                                Text("No comments yet").font(.subheadline).foregroundStyle(.secondary)
                            }
                            ForEach(item.comments) { comment in reply(comment) }
                        }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .safeAreaInset(edge: .bottom) { composer(item) }
                } else { ContentUnavailableView("Update unavailable", systemImage: "archivebox") }
            }
            .navigationTitle(book.project(project)?.title ?? "Project update")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("discussion.done")
                }
            }
        }
        .alert("Edit comment", isPresented: Binding(get: { revision != nil },
            set: { if !$0 { revision = nil } }), presenting: revision) { comment in
            TextField("Comment", text: $replacement)
            Button("Save") { send(.edit(comment.id, replacement)) }
                .disabled(replacement.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .alert("Delete comment?", isPresented: Binding(get: { deleting != nil },
            set: { if !$0 { deleting = nil } }), presenting: deleting) { comment in
            Button("Delete", role: .destructive) { send(.remove(comment.id)) }
            Button("Cancel", role: .cancel) {}
        } message: { comment in Text(comment.text) }
    }

    private func reply(_ note: IssueEvent) -> some View {
        let author = book.member(note.author)
        return HStack(alignment: .top, spacing: 10) {
            TeamAvatar(person: author, size: 27)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(author?.name ?? note.author).font(.subheadline.weight(.medium))
                    Text(note.created, style: .relative).font(.caption).foregroundStyle(.secondary)
                    if note.edited != nil { Text("Edited").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    if note.author == book.me {
                        Menu {
                            Button("Edit", systemImage: "pencil") {
                                replacement = note.text
                                revision = note
                            }
                            Button("Delete", systemImage: "trash", role: .destructive) { deleting = note }
                        } label: { Image(systemName: "ellipsis").frame(width: 28, height: 30) }
                        .accessibilityLabel("Comment options").accessibilityIdentifier("discussion.more")
                    }
                }
                RichIssueText(value: note.text).textSelection(.enabled)
            }
        }
    }

    private func composer(_ item: ProjectUpdate) -> some View {
        let value = item.commentDraft ?? ""
        return HStack(alignment: .bottom, spacing: 9) {
            TextField("Add a comment", text: Binding(
                get: { book.update(update, in: project)?.commentDraft ?? "" },
                set: { send(.draft($0)) }), axis: .vertical)
                .focused($typing).lineLimit(1...6).padding(.vertical, 9).padding(.horizontal, 12)
                .background(LinearColor.fill, in: RoundedRectangle(cornerRadius: 17))
                .accessibilityIdentifier("discussion.input")
            Button {
                send(.post(value))
                typing = false
            } label: { Image(systemName: "arrow.up.circle.fill").font(.title).frame(width: 36, height: 38) }
                .tint(LinearColor.violet).disabled(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Post comment").accessibilityIdentifier("discussion.send")
        }.padding(14).background(.bar)
    }

    private func send(_ action: ProjectUpdate.Action) {
        desk.change { $0.changeUpdate(update, in: project, action) }
    }
}
