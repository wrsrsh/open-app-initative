import SwiftUI

struct IssueDetail: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    let id: UUID
    @State private var comment = ""
    @State private var loadedDraft = false
    @State private var creatingRelation = false
    @State private var reply: UUID?
    @State private var deleting = false
    @State private var reminder = false
    @State private var remindAt = Date().addingTimeInterval(3600)
    @State private var editingLink = false
    @State private var url = ""
    private struct Notice: Identifiable {
        let id = UUID()
        let symbol: String
        let text: String
    }

    @State private var notice: Notice?
    @FocusState private var focused: Bool
    private var book: LinearWorkspace { desk.workspace }
    private var draft: CommentDraft { CommentDraft(text: comment, reply: reply) }

    private func restoreDraft() {
        let saved = book.savedComment(id)
        comment = saved.text
        reply = saved.reply
        loadedDraft = true
    }

    private func storeDraft() {
        guard loadedDraft, book.issue(id) != nil, book.savedComment(id) != draft else { return }
        desk.change { $0.draftComment(draft, on: id) }
    }

    var body: some View {
        if let item = book.issue(id) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 17) {
                        header(item)
                        IssueProperties(item: Binding(
                            get: { desk.workspace.issue(id) ?? item }, set: { value in desk.save(value) }
                        ))
                        IssueLinks(item: item)
                        if !item.details.isEmpty {
                            RichIssueText(value: item.details).textSelection(.enabled)
                        }
                        ForEach(item.attachments.indices, id: \.self) { index in
                            if let image = UIImage(data: item.attachments[index]) {
                                Image(uiImage: image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 9))
                            }
                        }
                        children(item)
                        Divider().padding(.vertical, 7)
                        Text("Activity").font(.system(size: 16, weight: .semibold))
                        ForEach(item.activity) { event in
                            IssueActivity(item: item, event: event) {
                                reply = event.id
                                focused = true
                            }
                        }
                        Color.clear.frame(height: 18).id("latest")
                    }
                    .padding(.horizontal, 20).padding(.top, 13)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom) { input(item) }
                .onChange(of: item.activity.count) { old, new in
                    guard new > old, item.activity.last?.comment == true else { return }
                    withAnimation { proxy.scrollTo("latest", anchor: .bottom) }
                }
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button { desk.edit(item) { $0.favorite.toggle() } } label: {
                            Image(systemName: item.favorite ? "star.fill" : "star")
                                .foregroundStyle(item.favorite ? Color.orange : Color.primary)
                        }
                        .accessibilityLabel(item.favorite ? "Remove from Favorites" : "Add to Favorites")
                        .accessibilityAddTraits(item.favorite ? .isSelected : [])
                        .accessibilityIdentifier("issue.favorite")
                        Menu { options(item) } label: { Image(systemName: "ellipsis") }
                            .accessibilityLabel("Issue Options").accessibilityIdentifier("issue.options")
                    }
                }
            }
            .onAppear { restoreDraft() }
            .onDisappear { storeDraft(); loadedDraft = false }
            .onChange(of: phase) { _, state in if state != .active { storeDraft() } }
            .onChange(of: item.comments.map(\.id)) { _, comments in
                if let reply, !comments.contains(reply) { self.reply = nil }
            }
            .task(id: draft) {
                try? await Task.sleep(for: .milliseconds(250))
                if !Task.isCancelled { storeDraft() }
            }
            .sheet(isPresented: $creatingRelation) { IssueRelationPicker(item: item) }
            .alert("Move \(item.code) to the archive?", isPresented: $deleting) {
                Button("Delete issue", role: .destructive) {
                    if desk.change({ $0.archiveIssue(id) }) { dismiss() }
                }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $reminder) {
                NavigationStack {
                    Form {
                        DatePicker("Remind me", selection: $remindAt, in: Date()...)
                        Text("The issue will appear in your local inbox at the selected time.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }.navigationTitle("Remind me").navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            Button("Save") {
                                if desk.change({ book in
                                    book.inbox.insert(InboxEntry(issue: id, actor: book.me, summary: "Reminder",
                                                                 priority: true, snoozed: remindAt, created: remindAt), at: 0)
                                }) {
                                    notice = Notice(symbol: "bell", text: "Reminder saved")
                                    reminder = false
                                }
                            }
                        }
                }.presentationDetents([.medium])
            }
            .alert("Add link", isPresented: $editingLink) {
                TextField("https://", text: $url).textInputAutocapitalization(.never)
                Button("Add") {
                    guard let value = URL(string: url), let scheme = value.scheme, ["http", "https"].contains(scheme),
                          let host = value.host, !host.isEmpty else {
                        notice = Notice(symbol: "link", text: "Enter a web address starting with https://")
                        return
                    }
                    desk.edit(item) { $0.details += "\n\n[\(host)](\(value.absoluteString))" }
                }
                Button("Cancel", role: .cancel) {}
            }
        } else { ContentUnavailableView("Issue unavailable", systemImage: "archivebox") }
    }

    private func header(_ item: LinearIssue) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            if let parent = book.issue(item.parent) {
                Button { desk.show(.issue(parent.id)) } label: {
                    Label(parent.code + "  " + parent.title, systemImage: "arrow.turn.up.left")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Text(item.code).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
            Text(item.title).font(.system(size: 25, weight: .semibold)).tracking(-0.55)
                .accessibilityAddTraits(.isHeader).accessibilityIdentifier("issue.heading")
        }
    }

    private func children(_ item: LinearIssue) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            let values = book.visible(.children(id))
            if !values.isEmpty {
                Text("Sub-issues  \(values.filter { $0.status == .done }.count) of \(values.count)")
                    .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                ForEach(values) { child in IssueRow(item: child, showProject: false) }
            }
            HStack(spacing: 17) {
                Button("Add sub-issue", systemImage: "plus") { desk.newIssue(parent: id) }
                    .accessibilityIdentifier("issue.child")
                Button("Add relation", systemImage: "link") { creatingRelation = true }
                    .accessibilityIdentifier("issue.addRelation")
            }.font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 10)
        }
    }

    private func input(_ item: LinearIssue) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if let notice {
                HStack(spacing: 9) {
                    Image(systemName: notice.symbol).foregroundStyle(LinearColor.violet)
                        .accessibilityHidden(true)
                    Text(notice.text).font(.subheadline.weight(.medium))
                        .accessibilityIdentifier("issue.notice")
                    Spacer(minLength: 0)
                    Button { self.notice = nil } label: {
                        Image(systemName: "xmark").font(.subheadline)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }.accessibilityLabel("Dismiss message").accessibilityIdentifier("issue.noticeDone")
                }
                .padding(.leading, 15).padding(.trailing, 2)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15))
                .overlay { RoundedRectangle(cornerRadius: 15).stroke(LinearColor.separator) }
                .task(id: notice.id) {
                    try? await Task.sleep(for: .seconds(5))
                    if !Task.isCancelled && self.notice?.id == notice.id { self.notice = nil }
                }
            }
            if let reply, let event = item.activity.first(where: { $0.id == reply }) {
                HStack {
                    Text("Replying to \(book.member(event.author)?.name ?? event.author)").font(.footnote)
                    Spacer()
                    Button("Cancel") { self.reply = nil }
                }.padding(.horizontal)
            }
            HStack(spacing: 9) {
                Menu {
                    ForEach(Workflow.allCases) { value in
                        Button(value.rawValue, systemImage: value.icon) { desk.edit(item) { $0.status = value } }
                    }
                } label: {
                    IssueStateIcon(value: item.status).font(.title3).frame(width: 43, height: 43)
                }.glassEffect(.regular, in: Circle()).accessibilityLabel("Change status")
                HStack(spacing: 7) {
                    Menu {
                        ForEach(book.members) { member in
                            Button(member.name) { comment += "@\(member.id) "; focused = true }
                        }
                    } label: { Image(systemName: "plus").font(.callout) }.accessibilityLabel("Mention")
                    TextField("Comment", text: $comment, axis: .vertical).lineLimit(1...5)
                        .focused($focused).accessibilityIdentifier("issue.comment")
                    if !comment.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button {
                            if desk.change({ $0.comment(on: item.id, text: comment, reply: reply) }) {
                                comment = ""; reply = nil; focused = false
                            }
                        } label: {
                            Image(systemName: "arrow.up.circle.fill").font(.title2).foregroundStyle(LinearColor.violet)
                        }.accessibilityLabel("Post Comment").accessibilityIdentifier("issue.send")
                    }
                }.padding(.horizontal, 15).padding(.vertical, 11).glassEffect(.regular, in: Capsule())
                if !focused {
                    Button { desk.modal = .search } label: {
                        Image(systemName: "magnifyingglass").frame(width: 43, height: 43)
                    }.glassEffect(.regular, in: Circle()).accessibilityLabel("Search")
                }
            }
        }.padding(.horizontal, 14).padding(.bottom, 7)
    }

    @ViewBuilder private func options(_ item: LinearIssue) -> some View {
        Button(item.favorite ? "Remove favorite" : "Favorite issue", systemImage: "star") {
            desk.edit(item) { $0.favorite.toggle() }
        }
        Divider()
        ShareLink(item: desk.link(id)) { Label("Share", systemImage: "square.and.arrow.up") }
        Button("Copy link", systemImage: "link") { copy(desk.link(id), confirmation: "Issue link copied") }
        Button("Copy issue ID", systemImage: "doc.on.doc") { copy(item.code, confirmation: item.code + " copied") }
        Button("Copy branch name", systemImage: "arrow.triangle.branch") {
            let parts = item.title.lowercased().split { !$0.isLetter && !$0.isNumber }
            let branch = ([item.code.lowercased()] + parts.map(String.init)).joined(separator: "-")
            copy(branch, confirmation: "Branch name copied")
        }
        Divider()
        Button(item.subscribed ? "Unsubscribe" : "Subscribe", systemImage: "bell") {
            desk.edit(item) { $0.subscribed.toggle() }
        }
        Button("Remind me", systemImage: "clock") { reminder = true }
        Button("Edit issue", systemImage: "pencil") { desk.modal = .create(item) }
        Divider()
        Button("Add link…", systemImage: "link.badge.plus") { url = ""; editingLink = true }
        Menu("Move to team…", systemImage: "person.2") {
            ForEach(book.teams) { team in Button(team.name) { desk.edit(item) { $0.team = team.id } } }
        }
        if let project = book.project(item.project) {
            Button("Open project", systemImage: "cube") { desk.show(.project(project.id)) }
        }
        Button("Add relation", systemImage: "link") { creatingRelation = true }
            .accessibilityIdentifier("issue.relate")
        Button("Delete issue", systemImage: "trash", role: .destructive) { deleting = true }
    }

    private func copy(_ text: String, confirmation: String) {
        UIPasteboard.general.string = text
        notice = Notice(symbol: "doc.on.doc", text: confirmation)
    }
}

private struct IssueActivity: View {
    @EnvironmentObject private var desk: LinearDesk
    var item: LinearIssue
    var event: IssueEvent
    var reply: () -> Void
    @State private var editing = false
    @State private var deleting = false
    @State private var text = ""

    var body: some View {
        let person = desk.workspace.member(event.author)
        HStack(alignment: .top, spacing: 10) {
            if event.comment { TeamAvatar(person: person, size: 26) }
            else { Circle().stroke(Color.secondary, lineWidth: 1.2).frame(width: 7, height: 7).padding(.top, 5) }
            VStack(alignment: .leading, spacing: 6) {
                if event.comment {
                    HStack {
                        Text(person?.name ?? event.author).font(.subheadline.weight(.semibold))
                        Text(event.created, style: .relative).font(.caption).foregroundStyle(.secondary)
                        if event.edited != nil { Text("Edited").font(.caption).foregroundStyle(.secondary) }
                    }
                    if let id = event.replyTo, let parent = item.activity.first(where: { $0.id == id }) {
                        Text(parent.text).font(.footnote).lineLimit(2).foregroundStyle(.secondary)
                            .padding(8).background(LinearColor.fill, in: RoundedRectangle(cornerRadius: 7))
                    }
                    RichIssueText(value: event.text)
                    HStack(spacing: 11) {
                        ForEach(event.reactions.keys.sorted(), id: \.self) { emoji in
                            Button(emoji + " \(event.reactions[emoji]?.count ?? 0)") { react(emoji) }
                                .font(.caption).padding(5).background(LinearColor.fill, in: Capsule())
                        }
                        Menu {
                            ForEach(["👍", "🎉", "❤️", "👀", "🚀"], id: \.self) { emoji in Button(emoji) { react(emoji) } }
                        } label: { Image(systemName: "face.smiling") }.accessibilityLabel("Add Reaction")
                        Button("Reply", action: reply)
                        if event.author == desk.workspace.me {
                            Menu {
                                Button("Edit") { text = event.text; editing = true }
                                Button("Delete", role: .destructive) { deleting = true }
                            } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Comment Options")
                        }
                    }.font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text((person?.name ?? event.author) + " " + event.text)
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                    Text(event.created, style: .relative).font(.caption2).foregroundStyle(.tertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .alert("Delete comment?", isPresented: $deleting) {
            Button("Delete", role: .destructive) {
                desk.change { $0.changeComment(event.id, on: item.id, text: nil) }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Edit comment", isPresented: $editing) {
            TextField("Comment", text: $text)
            Button("Save") {
                desk.change { $0.changeComment(event.id, on: item.id, text: text) }
            }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
    }

    private func react(_ emoji: String) {
        let user = desk.workspace.me
        desk.edit(item) { value in
            guard let index = value.activity.firstIndex(where: { $0.id == event.id }) else { return }
            var users = value.activity[index].reactions[emoji] ?? []
            if users.contains(user) { users.remove(user) } else { users.insert(user) }
            value.activity[index].reactions[emoji] = users.isEmpty ? nil : users
        }
    }
}

struct RichIssueText: View {
    let value: String
    var body: some View {
        let text = (try? AttributedString(markdown: value, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(value)
        Text(text).font(.system(size: 16)).lineSpacing(3).frame(maxWidth: .infinity, alignment: .leading)
    }
}
