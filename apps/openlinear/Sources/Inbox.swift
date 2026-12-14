import SwiftUI

struct LinearInbox: View {
    @EnvironmentObject private var desk: LinearDesk
    @State private var segment = "Priority"
    @State private var unread = false
    @State private var query = ""
    @State private var searching = false
    private var book: LinearWorkspace { desk.workspace }
    private var entries: [InboxEntry] {
        book.notifications(snoozed: segment == "Snoozed").filter { entry in
            if segment == "Priority" && !entry.priority { return false }
            if segment == "Other" && entry.priority { return false }
            if unread && entry.read { return false }
            let title = book.issue(entry.issue)?.title ?? book.project(entry.project)?.title ?? ""
            return query.isEmpty || title.localizedCaseInsensitiveContains(query) ||
                entry.summary.localizedCaseInsensitiveContains(query) ||
                (book.issue(entry.issue)?.code.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            VStack(alignment: .leading, spacing: 0) {
                if !book.inbox.isEmpty {
                    LinearTabs(labels: ["Priority", "Other", "All", "Snoozed"], selected: $segment)
                }
                if searching {
                    TextField("Filter inbox", text: $query).textFieldStyle(.roundedBorder)
                        .padding(.horizontal, 19).padding(.bottom, 7)
                }
                if entries.isEmpty {
                    VStack(spacing: 15) {
                        Image(systemName: "tray")
                            .font(.system(size: 90, weight: .thin)).foregroundStyle(.tertiary)
                        Text("No notifications").font(.system(size: 14)).foregroundStyle(.secondary)
                            .accessibilityIdentifier("inbox.empty")
                    }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.bottom, 63)
                } else {
                    List {
                        ForEach(entries) { entry in row(entry) }
                    }.listStyle(.plain)
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                LinearTitle(title: "Inbox").frame(width: 180, alignment: .leading)
            }.sharedBackgroundVisibility(.hidden)
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { desk.newIssue() } label: { Image(systemName: "square.and.pencil") }
                    .accessibilityLabel("Create issue").accessibilityIdentifier("linear.new")
                    .keyboardShortcut("c", modifiers: .command)
                Menu {
                    Button("Mark all as read", systemImage: "checkmark.circle") {
                        let ids = Set(entries.map(\.id))
                        desk.change { book in
                            for i in book.inbox.indices where ids.contains(book.inbox[i].id) { book.inbox[i].read = true }
                        }
                    }
                    Toggle("Unread only", isOn: $unread)
                    Button("Filter inbox", systemImage: "magnifyingglass") { searching.toggle(); query = "" }
                    Button("Settings", systemImage: "gearshape") { desk.show(.settings) }
                } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Inbox Options")
            }
        }
    }

    private func row(_ entry: InboxEntry) -> some View {
        let item = book.issue(entry.issue)
        let project = book.project(entry.project)
        let pending = entry.isReminder && segment == "Snoozed"
        let rowID = pending ? "reminder." : entry.isReminder ? "delivered." : "notification."
        return Button {
            if !pending { desk.change { $0.updateInbox(entry.id) { $0.read = true } } }
            if let item { desk.show(.issue(item.id)) }
            else if let project { desk.show(.project(project.id)) }
        } label: {
            HStack(alignment: .top, spacing: 11) {
                TeamAvatar(person: book.member(entry.actor), size: 35).overlay(alignment: .bottomTrailing) {
                    if let item {
                        IssueStateIcon(value: item.status).font(.caption)
                            .padding(2).background(Color(uiColor: .systemBackground), in: Circle())
                    }
                }
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 5) {
                        if !entry.read { Circle().fill(LinearColor.violet).frame(width: 7, height: 7) }
                        Text(item?.title ?? project?.title ?? "").font(.system(size: 15, weight: entry.read ? .regular : .semibold))
                            .lineLimit(1)
                    }
                    if pending, let when = entry.snoozed {
                        Label(when.formatted(date: .abbreviated, time: .shortened), systemImage: "bell")
                            .font(.system(size: 13, weight: .medium)).foregroundStyle(LinearColor.violet)
                    } else {
                        Text(entry.summary).font(.system(size: 13)).foregroundStyle(.secondary)
                            .lineLimit(2).multilineTextAlignment(.leading)
                    }
                    HStack {
                        Text(book.member(entry.actor)?.name ?? entry.actor)
                        Text("·")
                        Text(entry.snoozed ?? entry.created, style: .relative)
                    }.font(.caption2).foregroundStyle(.tertiary)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(.vertical, 8).contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityIdentifier(rowID + (item?.code ?? project?.code ?? "item"))
            .listRowSeparator(.hidden)
            .swipeActions(edge: .leading) {
                Button(entry.read ? "Unread" : "Read", systemImage: "envelope") {
                    desk.change { $0.updateInbox(entry.id) { $0.read.toggle() } }
                }.tint(LinearColor.violet)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                Button("Archive", systemImage: "archivebox") {
                    desk.change { $0.updateInbox(entry.id) { $0.archived = true } }
                }.tint(.gray)
                if pending {
                    Button("Deliver now", systemImage: "bell") {
                        desk.change {
                            $0.updateInbox(entry.id) { value in
                                value.reminder = true
                                value.snoozed = nil
                                value.created = Date()
                                value.read = false
                            }
                        }
                    }.tint(LinearColor.violet)
                } else if !entry.isReminder {
                    Button(segment == "Snoozed" ? "Unsnooze" : "Snooze", systemImage: "clock") {
                        let until = segment == "Snoozed" ? nil : Date().addingTimeInterval(3600)
                        desk.change { $0.updateInbox(entry.id) { $0.snoozed = until } }
                    }.tint(.orange)
                }
            }
    }
}

struct JumpPanel: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                let drafts = desk.workspace.issueDrafts
                if !drafts.isEmpty {
                    NavigationLink {
                        IssueDraftShelf()
                    } label: {
                        HStack(spacing: 13) {
                            Image(systemName: "square.and.pencil").frame(width: 23)
                            Text("Drafts")
                            Spacer()
                            Text("\(drafts.count)").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }.accessibilityIdentifier("jump.drafts")
                }
                ForEach(desk.workspace.navigation) { tab in
                    Button { desk.select(tab) } label: {
                        HStack(spacing: 13) {
                            Image(systemName: tab.icon).frame(width: 23)
                            Text(tab.rawValue)
                            Spacer()
                            if desk.tab == tab { Image(systemName: "checkmark").foregroundStyle(LinearColor.violet) }
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("jump." + tab.rawValue)
                }
                if !desk.workspace.pinned.isEmpty || desk.workspace.savedViews.contains(where: \.pinned) {
                    Section("Pinned") {
                        ForEach(desk.workspace.savedViews.filter(\.pinned)) { item in SavedViewRow(view: item, menu: true) }
                        ForEach(desk.workspace.pinned, id: \.self) { id in
                            if let project = desk.workspace.project(id) { ProjectRow(item: project) }
                        }
                    }
                }
                Section {
                    Button("New issue", systemImage: "square.and.pencil") { desk.newIssue() }
                    Button("Settings", systemImage: "gearshape") { desk.show(.settings) }.accessibilityIdentifier("jump.settings")
                }
            }
            .navigationTitle(desk.workspace.name).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Edit") { desk.modal = .customize }.accessibilityIdentifier("jump.customize")
                }
            }
        }
        .presentationDetents(desk.workspace.savedViews.contains(where: \.pinned)
                             ? [.large] : [.fraction(0.77), .large])
    }
}

struct CustomizePanel: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(desk.workspace.navigation) { tab in
                        HStack(spacing: 13) {
                            Image(systemName: tab.icon).frame(width: 22)
                            Text(tab.rawValue)
                            Spacer()
                            if desk.workspace.navigation.first != tab {
                                Button {
                                    withAnimation {
                                        _ = desk.change { $0.placeTab(tab, at: 0) }
                                    }
                                } label: {
                                    Image(systemName: "arrow.up.to.line")
                                        .font(.subheadline).frame(width: 32, height: 31)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Move \(tab.rawValue) to the first tab")
                                .accessibilityIdentifier("customize.first." + tab.rawValue)
                            }
                        }.foregroundStyle(.primary)
                    }
                    .onMove { source, target in
                        desk.change { $0.navigation.move(fromOffsets: source, toOffset: target) }
                    }
                } footer: { Text("The first three items appear in the tab bar. Drag to reorder, or tap an arrow to make that item first.") }
                if !desk.workspace.savedViews.isEmpty {
                    Section("Saved views") {
                        ForEach(desk.workspace.savedViews) { item in
                            Button {
                                var copy = item
                                copy.pinned.toggle()
                                desk.change { $0.saveView(copy) }
                            } label: {
                                HStack {
                                    Text(item.title).lineLimit(1).foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: item.pinned ? "pin.fill" : "pin")
                                        .foregroundStyle(item.pinned ? LinearColor.violet : Color.secondary)
                                }
                            }.buttonStyle(.plain).accessibilityIdentifier("customize.pin." + item.title)
                        }
                    }
                }
                if desk.workspace.pinned.isEmpty {
                    Text("No pinned projects").font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 55)
                } else {
                    Section("Pinned projects") {
                        ForEach(desk.workspace.pinned, id: \.self) { id in
                            if let item = desk.workspace.project(id) { Label(item.title, systemImage: item.icon) }
                        }
                        .onDelete { indices in desk.change { $0.pinned.remove(atOffsets: indices) } }
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Customize").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Reset") { desk.change { $0.navigation = LinearTab.allCases } }
                        .disabled(desk.workspace.navigation == LinearTab.allCases)
                        .accessibilityIdentifier("customize.reset")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("customize.done")
                }
            }
        }
    }
}

struct LinearSearch: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var focus: Bool
    private var book: LinearWorkspace { desk.workspace }

    var body: some View {
        NavigationStack {
            List {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search or type a command", text: $query).focused($focus).autocorrectionDisabled()
                        .textInputAutocapitalization(.never).accessibilityIdentifier("linear.query")
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                            .accessibilityLabel("Clear")
                    }
                }
                if query.isEmpty {
                    IssueDrafts()
                    if !book.recent.isEmpty {
                        Section("Recent") {
                            ForEach(book.recent, id: \.self) { id in
                                if let issue = book.issue(id) { IssueRow(item: issue) }
                                if let project = book.project(id) { ProjectRow(item: project) }
                            }
                        }
                    }
                    Section("Commands") {
                        Button("Create issue", systemImage: "plus") { desk.newIssue() }
                        Button("Create project", systemImage: "cube") { desk.modal = .project(LinearProject(team: book.primaryTeam)) }
                        Button("Change theme", systemImage: "circle.lefthalf.filled") { desk.modal = .theme }
                    }
                } else {
                    let saved = book.savedViews.filter { $0.title.localizedCaseInsensitiveContains(query) }
                    if !saved.isEmpty {
                        Section("Views") { ForEach(saved) { item in SavedViewRow(view: item) } }
                    }
                    let issues = book.visible(.all, filter: IssueFilter(query: query))
                    let projects = book.activeProjects.filter { item in
                        [item.title, item.summary, item.code, item.overview].contains { $0.localizedCaseInsensitiveContains(query) }
                    }
                    if !issues.isEmpty {
                        Section("Issues") { ForEach(issues) { item in IssueRow(item: item) } }
                    }
                    if !projects.isEmpty {
                        Section("Projects") { ForEach(projects) { item in ProjectRow(item: item) } }
                    }
                    ForEach(book.activeProjects) { project in
                        ForEach(project.documents.filter {
                            $0.title.localizedCaseInsensitiveContains(query) || $0.body.localizedCaseInsensitiveContains(query)
                        }) { doc in
                            Button(doc.title, systemImage: "doc") { desk.show(.document(project.id, doc.id)) }
                        }
                    }
                    ForEach(book.members.filter { $0.name.localizedCaseInsensitiveContains(query) }) { member in
                        Button(member.name, systemImage: "person.circle") { desk.show(.member(member.id)) }
                    }
                    ForEach(book.navigation.filter { $0.rawValue.localizedCaseInsensitiveContains(query) }) { tab in
                        Button(tab.rawValue, systemImage: tab.icon) { desk.select(tab) }
                    }
                    Button("Create issue “\(query)”", systemImage: "plus") {
                        var draft = book.newIssue()
                        draft.title = query
                        desk.modal = .create(draft)
                    }
                }
            }
            .listStyle(.plain).navigationTitle("Search").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Close") { dismiss() }.accessibilityIdentifier("search.close") }
        }.onAppear { focus = true }
    }
}
