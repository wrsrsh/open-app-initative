import SwiftUI

struct ConversationLibrary: View {
    @EnvironmentObject private var desk: ChatDesk
    @State private var filter = ChatFilter.all
    @State private var project: String?
    @State private var search = ""
    @State private var deleting: UUID?
    @FocusState private var editing: Bool
    private var results: [ChatThread] { desk.book.list(filter, query: search, project: project) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { desk.history = false } label: { ClayCircle(image: "line.3.horizontal.decrease") }
                    .accessibilityLabel("Back to chat").accessibilityIdentifier("history.back")
                Spacer(minLength: 8)
                HStack(spacing: 0) {
                    Menu {
                        filterOption(.drafts)
                        filterOption(.artifacts)
                        filterOption(.archived)
                        if !desk.book.projects.isEmpty {
                            Section("Projects") {
                                ForEach(desk.book.projects, id: \.self) { item in
                                    Button(item, systemImage: item == project ? "checkmark" : "folder") {
                                        filter = .all
                                        project = item
                                    }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: inCollection ? "folder.fill" : "folder")
                            .frame(width: 42, height: 46).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Drafts, artifacts, archive and projects")
                    .accessibilityIdentifier("history.collections")
                    Button { desk.panel = .settings } label: {
                        Image(systemName: "gearshape").frame(width: 42, height: 46).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Settings").accessibilityIdentifier("history.settings")
                }
                .font(.system(size: 17, weight: .medium))
                .background(Clay.card, in: Capsule())
                .shadow(color: .black.opacity(0.065), radius: 14, y: 6)
                Menu {
                    filterOption(.all)
                    filterOption(.starred)
                } label: {
                    HStack(spacing: 7) {
                        Text(project ?? filter.rawValue).font(.system(size: 18, weight: .medium)).lineLimit(1)
                        Image(systemName: "chevron.down").font(.system(size: 12, weight: .medium))
                    }
                    .frame(maxWidth: 128, minHeight: 46)
                    .background(Clay.card, in: Capsule())
                    .shadow(color: .black.opacity(0.065), radius: 14, y: 6)
                    .contentShape(Capsule())
                }.accessibilityIdentifier("history.filter")
            }.padding(.horizontal, 16).padding(.bottom, 8).padding(.top, 1)
            if results.isEmpty {
                ContentUnavailableView(search.isEmpty ? "No chats here" : "No matches", systemImage: "bubble.left",
                                       description: Text(search.isEmpty ? "Start a conversation or choose another filter." : "Try a different phrase."))
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("history.empty")
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(results) { thread in
                            Button { editing = false; desk.open(thread.id) } label: {
                                HStack(spacing: 13) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(thread.title).font(.system(size: 18)).lineLimit(1)
                                        if let hit = thread.searchHit(search), hit.source != .title {
                                            excerpt(hit)
                                        } else if thread.draft.canSend && (filter == .drafts || !search.isEmpty) {
                                            HStack(spacing: 5) {
                                                Text("Draft").foregroundStyle(Clay.coral)
                                                Text(thread.draft.summary).lineLimit(1).foregroundStyle(Clay.quiet)
                                            }.font(.system(size: 14)).padding(.vertical, 1)
                                        }
                                        HStack(spacing: 6) {
                                            Text(thread.modified.formatted(.relative(presentation: .numeric, unitsStyle: .wide)))
                                            if let name = thread.project { Text("·  " + name).lineLimit(1) }
                                            if thread.streaming { ProgressView().controlSize(.mini) }
                                        }.font(.system(size: 14)).foregroundStyle(Clay.quiet)
                                    }
                                    Spacer()
                                    if thread.draft.canSend && filter != .drafts && search.isEmpty {
                                        Image(systemName: "square.and.pencil").font(.footnote).foregroundStyle(Clay.quiet)
                                            .accessibilityLabel("Draft")
                                    }
                                    if thread.starred { Image(systemName: "star.fill").foregroundStyle(Clay.coral) }
                                    Image(systemName: "chevron.right").foregroundStyle(Clay.quiet)
                                }.frame(minHeight: 62).contentShape(Rectangle())
                            }.accessibilityIdentifier("thread." + thread.title)
                            .contextMenu {
                                Button(thread.starred ? "Unstar" : "Star", systemImage: "star") {
                                    desk.update(thread.id) { $0.starred.toggle() }
                                }
                                Button(thread.archived ? "Restore" : "Archive", systemImage: "archivebox") {
                                    if thread.archived { desk.update(thread.id) { $0.archived = false } }
                                    else { desk.archive(thread.id) }
                                }
                                Button("Delete", systemImage: "trash", role: .destructive) { deleting = thread.id }
                            }
                        }
                    }.padding(.horizontal, 18)
                }.scrollDismissesKeyboard(.interactively)
            }
            HStack {
                Spacer()
                Button { desk.compose(project: project) } label: {
                    Label("New chat", systemImage: "plus").font(.system(size: 16, weight: .medium))
                        .padding(.horizontal, 19).frame(height: 48).foregroundStyle(Clay.paper)
                        .background(Clay.inverted, in: Capsule())
                }.accessibilityIdentifier("history.new")
            }.padding(.trailing, 21).padding(.bottom, 16)
            HStack(spacing: 11) {
                Image(systemName: "magnifyingglass").font(.system(size: 19))
                TextField("Search", text: $search, prompt: Text("Search").foregroundStyle(Clay.quiet)).focused($editing).autocorrectionDisabled()
                    .textInputAutocapitalization(.never).accessibilityIdentifier("history.query")
                    .onSubmit { editing = false }
                if !search.isEmpty {
                    Button { search = ""; editing = false } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Clay.quiet)
                    }.accessibilityIdentifier("history.clear").accessibilityLabel("Clear")
                }
            }.padding(.horizontal, 20).frame(height: 51).background(Clay.card, in: Capsule())
                .shadow(color: .black.opacity(0.07), radius: 18, y: 4)
                .padding(.horizontal, 22).padding(.bottom, 2)
        }.frame(maxWidth: 820)
        .alert("Delete this chat?", isPresented: Binding(get: { deleting != nil },
            set: { if !$0 { deleting = nil } }), presenting: deleting) { id in
            Button("Cancel", role: .cancel) {}
            Button("Delete chat", role: .destructive) { desk.delete(id) }
        } message: { _ in
            Text("Its messages, attachments and artifact versions will be removed from this device.")
        }
    }

    private func excerpt(_ hit: ChatThread.SearchHit) -> some View {
        let label = hit.source.rawValue
        let summary = hit.before + hit.match + hit.after
        return HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(label).foregroundStyle(Clay.coral).lineLimit(1)
            Text("\(hit.before)\(Text(hit.match).bold())\(hit.after)")
                .foregroundStyle(Clay.quiet).lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .font(.system(size: 14)).padding(.vertical, 2)
        .accessibilityElement(children: .ignore).accessibilityLabel(label + ", " + summary)
    }

    private var inCollection: Bool {
        project != nil || (filter != .all && filter != .starred)
    }

    private func filterOption(_ option: ChatFilter) -> some View {
        Button {
            project = nil
            filter = option
        } label: {
            Label(option.rawValue, systemImage: option == filter && project == nil ? "checkmark" : symbol(option))
        }
    }

    private func symbol(_ option: ChatFilter) -> String {
        switch option {
        case .all: "bubble.left.and.bubble.right"
        case .starred: "star"
        case .archived: "archivebox"
        case .artifacts: "doc.on.doc"
        case .drafts: "square.and.pencil"
        }
    }
}

struct MoveChatPanel: View {
    @EnvironmentObject private var desk: ChatDesk
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        NavigationStack {
            List {
                Section("Projects") {
                    Button("No project", systemImage: "folder.badge.minus") { desk.move(to: nil) }
                    ForEach(desk.book.projects, id: \.self) { item in
                        Button(item, systemImage: item == desk.book.active?.project ? "checkmark" : "folder") {
                            desk.move(to: item)
                        }.accessibilityIdentifier("move." + item)
                    }
                }
                Section("New project") {
                    TextField("Project name", text: $name).accessibilityIdentifier("move.name")
                    Button("Create and move") { desk.move(to: name) }.disabled(name.trimmed.isEmpty)
                        .accessibilityIdentifier("move.create")
                }
            }.navigationTitle("Move to project").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Cancel") { dismiss() } }
        }.presentationDetents([.medium, .large])
    }
}

struct LocalPreferences: View {
    @EnvironmentObject private var desk: ChatDesk
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Local display name", text: $name)
                    Picker("Appearance", selection: Binding(get: { desk.book.theme }, set: desk.appearance)) {
                        ForEach(["Light", "Dark", "System"], id: \.self) { theme in Text(theme).tag(theme) }
                    }
                    LabeledContent("Saved chats", value: String(desk.book.list().count))
                    LabeledContent("Archived", value: String(desk.book.list(.archived).count))
                } header: { Text("Local profile") }
                Section {
                    NavigationLink {
                        WorkspaceExports()
                    } label: {
                        Label("Local exports", systemImage: "tray.full")
                    }.accessibilityIdentifier("settings.exports")
                } footer: { Text("Independent copies saved from artifacts on this device.") }
                Section("Offline workspace") {
                    Text("Local Studio and Local Brief use text tools on this device. You can choose Apple’s on-device model on supported devices.")
                    Text("Temporary chats are cleared when you open another conversation. Attachments stay in this workspace until their chat is deleted.")
                    Text("This independent app has no connection to Anthropic. Cloud accounts and remote tools are unavailable.")
                }.font(.subheadline).foregroundStyle(.secondary)
            }.navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
                .onAppear { name = desk.book.name }
                .toolbar { Button("Done") { desk.renameProfile(name); dismiss() } }
        }
    }
}

struct EnginePanel: View {
    @EnvironmentObject private var desk: ChatDesk
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                ForEach(ReplyEngine.allCases) { engine in
                    Button { desk.setEngine(engine) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(engine.rawValue).font(.headline)
                                Text(detail(engine)).font(.subheadline).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                            }
                            Spacer()
                            if engine == desk.book.active?.engine { Image(systemName: "checkmark").foregroundStyle(Clay.coral) }
                        }.padding(.vertical, 7).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(engine == .device && !desk.deviceReady)
                        .accessibilityIdentifier("model." + engine.rawValue)
                }
            }.navigationTitle("Choose a model").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Close") { dismiss() } }
        }.presentationDetents([.height(460), .large])
    }

    private func detail(_ engine: ReplyEngine) -> String {
        switch engine {
        case .studio: "Offline tools for summaries, calculations, plans, flashcards and drafts."
        case .brief: "The same local tools with shorter extracts and lists."
        case .device: desk.deviceReady ? "Uses Apple Intelligence on this device." : "Apple Intelligence is unavailable on this device."
        }
    }
}
