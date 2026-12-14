import SwiftUI

struct GraphList: View {
    @EnvironmentObject private var store: GraphStore
    @State private var query = ""
    @State private var naming = false
    @State private var name = ""
    @State private var renaming: UUID?

    private var search: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var items: [NoteGraph] {
        store.library.graphs.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }
            .sorted { $0.visited > $1.visited }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                GraphEmblem().frame(width: 31, height: 31)
                Text("Roam").font(.system(size: 31, design: .serif))
                Spacer()
                Button { name = ""; renaming = nil; naming = true } label: {
                    Image(systemName: "plus").font(.system(size: 19, weight: .medium))
                        .foregroundStyle(RoamPalette.icon).frame(width: 44, height: 44).contentShape(Rectangle())
                }.accessibilityLabel("New Graph").accessibilityIdentifier("graph.new")
            }
            .padding(.horizontal, 16).frame(height: 51)
            Divider()
            HStack(spacing: 11) {
                Image(systemName: "magnifyingglass").font(.system(size: 20)).foregroundStyle(.secondary)
                TextField("Search graph names", text: $query,
                          prompt: Text("Search graph names").foregroundStyle(RoamPalette.muted))
                    .font(.system(size: 15)).autocorrectionDisabled().submitLabel(.search)
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("graph.query")
                    .onSubmit {
                        guard !search.isEmpty else { return }
                        if let exact = items.first(where: { $0.name.caseInsensitiveCompare(search) == .orderedSame }) {
                            store.select(exact.id)
                        } else if items.count == 1, let match = items.first {
                            store.select(match.id)
                        }
                    }
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(RoamPalette.muted)
                            .frame(width: 32, height: 32)
                    }
                    .accessibilityLabel("Clear graph search").accessibilityIdentifier("graph.clearQuery")
                }
            }.padding(.horizontal, 16).frame(minHeight: 40).padding(.top, 17).padding(.bottom, 18)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text("SORTED BY RECENTLY VISITED")
                        .font(.system(size: 13, weight: .bold)).foregroundStyle(RoamPalette.muted)
                        .padding(.horizontal, 16)
                    ForEach(items) { graph in
                        Button { store.select(graph.id) } label: {
                            Text(graph.name).font(.system(size: 20, weight: .bold))
                                .frame(maxWidth: .infinity, minHeight: 65, alignment: .leading)
                                .padding(.horizontal, 16).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("graph." + graph.name)
                            .contextMenu {
                                Button("Rename", systemImage: "pencil") {
                                    name = graph.name
                                    renaming = graph.id
                                    naming = true
                                }
                                Button("Quick Capture", systemImage: "plus.circle") {
                                    store.select(graph.id)
                                    store.tab = .capture
                                }
                            }
                        Divider()
                    }
                    if items.isEmpty {
                        Button("Create “\(search)”") { store.createGraph(search) }.padding()
                            .disabled(search.isEmpty).accessibilityIdentifier("graph.createSearch")
                    }
                }
            }
        }
        .alert(renaming == nil ? "New Graph" : "Rename Graph", isPresented: $naming) {
            TextField("Graph Name", text: $name)
            Button(renaming == nil ? "Create" : "Save") {
                let value = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if let renaming {
                    if store.library.graphs.contains(where: { $0.id != renaming && $0.name.caseInsensitiveCompare(value) == .orderedSame }) {
                        store.error = "Another graph uses this name."
                    } else { store.commit { $0.mutate(renaming) { $0.name = value } } }
                } else { store.createGraph(value) }
            }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
    }
}

struct QuickCapture: View {
    @EnvironmentObject private var store: GraphStore
    @State private var graphID: UUID?
    @State private var selected = Date()
    @State private var choosing = false
    @State private var discarding = false
    @State private var conflict: CaptureDestination?
    @State private var selection: TextSelection?
    @State private var showingDrafts = false
    @FocusState private var active: Bool
    private var graph: NoteGraph { store.library.graphs.first { $0.id == graphID } ?? store.graph }
    private var text: String { graph.captureDraft }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Menu {
                        ForEach(store.library.graphs) { item in
                            Button(item.name) { active = false; selection = nil; graphID = item.id }
                        }
                    } label: { menuRow("Graph", name: graph.name) }
                        .accessibilityIdentifier("capture.graph")
                    TimelineView(.periodic(from: Calendar.current.dateInterval(of: .minute, for: Date())?.start ?? Date(),
                                           by: 60)) { clock in
                        VStack(alignment: .leading, spacing: 8) {
                            destinationPicker(at: clock.date)
                            HStack(spacing: 4) {
                                Text("•").foregroundStyle(RoamPalette.icon).padding(.trailing, 6)
                                let open = Text("[[").foregroundStyle(RoamPalette.faint)
                                let close = Text("]]").foregroundStyle(RoamPalette.faint)
                                let day = Text(RoamDate.title(clock.date)).foregroundStyle(RoamPalette.link)
                                Text("\(open)\(day)\(close) at \(RoamDate.time(clock.date))")
                                    .accessibilityIdentifier("capture.timestamp")
                            }.padding(.leading, 22).padding(.top, 15)
                        }
                    }
                    HStack(alignment: .top, spacing: 10) {
                        Rectangle().fill(RoamPalette.faint).frame(width: 1)
                        Text("•").foregroundStyle(RoamPalette.icon).padding(.leading, 12)
                        entry
                    }.fixedSize(horizontal: false, vertical: true).padding(.leading, 23)
                        .frame(minHeight: 24, alignment: .topLeading)
                    HStack {
                        if !text.isEmpty { draftControls }
                        let count = graph.drafts.values.filter { !$0.isEmpty }.count
                        if count > 0 {
                            Button {
                                active = false
                                selection = nil
                                showingDrafts = true
                            } label: {
                                Text("Drafts (\(count))").lineLimit(1).minimumScaleFactor(0.8)
                                    .padding(.horizontal, 6).frame(minHeight: 42).contentShape(Rectangle())
                            }
                            .foregroundStyle(RoamPalette.link)
                            .accessibilityValue(count == 1 ? "1 draft" : "\(count) drafts")
                            .accessibilityIdentifier("capture.drafts")
                        }
                        Spacer()
                        Button("Send") { send() }
                            .font(.system(size: 14)).foregroundStyle(.white)
                            .padding(.horizontal, 11).frame(height: 31)
                            .background(RoamPalette.link.gradient, in: RoundedRectangle(cornerRadius: 3))
                            .overlay { RoundedRectangle(cornerRadius: 3).stroke(.black.opacity(0.25), lineWidth: 1) }
                            .accessibilityIdentifier("capture.send")
                    }
                    Spacer(minLength: max(65, geo.size.height - 361))
                    Rectangle().fill(RoamPalette.icon.opacity(0.8)).frame(height: 1)
                    Text("Recent Entries").font(.system(size: 14, weight: .bold)).foregroundStyle(RoamPalette.muted)
                        .padding(.vertical, 7)
                    ForEach(graph.captures.prefix(25)) { record in
                        if let item = graph.page(record.page), item.trashed == nil,
                           let index = item.index(record.block) {
                            Button {
                                if store.graph.id != graph.id { store.select(graph.id) }
                                store.navigate(item.id, block: record.block)
                            } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.blocks[index].text).lineLimit(2).foregroundStyle(RoamPalette.ink)
                                    Text(item.title + " · " + RoamDate.time(record.stamp))
                                        .font(.caption).foregroundStyle(RoamPalette.muted)
                                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityIdentifier("recent." + item.blocks[index].text)
                            Divider()
                        }
                    }
                }
                .padding(.horizontal, 13).padding(.top, 29).padding(.bottom, 25)
                .font(.system(size: 14))
            }.scrollDismissesKeyboard(.interactively)
        }
        .sheet(isPresented: $choosing) { calendar }
        .sheet(isPresented: $showingDrafts) { CaptureDraftList(graphID: graph.id) }
        .alert("Discard this draft?", isPresented: $discarding) {
            Button("Cancel", role: .cancel) {}
            Button("Discard", role: .destructive) { selection = nil; discard() }
        } message: {
            Text("Saved entries stay in the graph.")
        }
        .alert("Another draft is saved here", isPresented: Binding(
            get: { conflict != nil }, set: { if !$0 { conflict = nil } }
        ), presenting: conflict) { target in
            Button("Stay Here", role: .cancel) {}
            Button("Open Saved Draft") { change(target, carry: false) }
        } message: { _ in
            Text("Your current draft will stay on its original page.")
        }
    }

    private func menuRow(_ title: String, name: String, hint: String = "") -> some View {
        HStack(spacing: 4) {
            Text(title + ":").foregroundStyle(RoamPalette.muted.opacity(0.8))
            Text(name).foregroundStyle(RoamPalette.ink).lineLimit(1)
            Spacer()
            Text(hint).foregroundStyle(RoamPalette.muted.opacity(0.8)).lineLimit(1)
            Image(systemName: "arrowtriangle.down.fill").font(.system(size: 9)).foregroundStyle(RoamPalette.icon)
        }
        .padding(.horizontal, 7).frame(height: 39)
        .overlay { RoundedRectangle(cornerRadius: 2).stroke(Color(uiColor: .separator), lineWidth: 1) }
        .contentShape(Rectangle())
    }

    private var pageLabel: String {
        switch graph.captureTarget {
        case .today: "Today"
        case .day(let date): RoamDate.title(date)
        case .page(let id): graph.available.first { $0.id == id }?.title ?? "Unavailable Page"
        }
    }

    private func destinationPicker(at stamp: Date) -> some View {
        Menu {
            Button("Today", systemImage: "calendar") { change(.today) }
            Button("Tomorrow", systemImage: "sunrise") { change(.day(offset(1))) }
                .accessibilityIdentifier("capture.tomorrow")
            Button("Choose Date…", systemImage: "calendar.badge.plus") {
                active = false
                if case .day(let day) = graph.captureTarget { selected = day }
                else { selected = Date() }
                choosing = true
            }.accessibilityIdentifier("capture.calendar")
            Section("Pages") {
                ForEach(graph.available.sorted { $0.modified > $1.modified }) { item in
                    Button(item.title) { change(.page(item.id)) }
                        .accessibilityIdentifier("capture.destination." + item.title)
                }
            }
        } label: {
            menuRow("Page", name: pageLabel, hint: graph.captureTarget == .today ? RoamDate.title(stamp) : "")
        }.accessibilityIdentifier("capture.page")
    }

    private var calendar: some View {
        NavigationStack {
            List {
                DatePicker("Daily note", selection: $selected, displayedComponents: .date)
                    .datePickerStyle(.graphical)
                Button("Yesterday") { selected = offset(-1) }
                Button("Today") { selected = Date() }
                Button("Tomorrow") { selected = offset(1) }.accessibilityIdentifier("capture.nextDay")
            }
            .navigationTitle("Daily Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { choosing = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Choose") {
                        choosing = false
                        change(.day(Calendar.current.startOfDay(for: selected)))
                    }.accessibilityIdentifier("capture.choose")
                }
            }
        }
    }

    private func offset(_ days: Int) -> Date {
        let day = Calendar.current.startOfDay(for: Date())
        return Calendar.current.date(byAdding: .day, value: days, to: day) ?? day
    }

    private var entry: some View {
        let id = graph.id
        let destination = graph.captureTarget
        let input = Binding<String>(
            get: { store.library.graphs.first { $0.id == id }?.drafts[destination.key] ?? "" },
            set: { changed in
                store.commit { book in
                    book.mutate(id) { $0.setCaptureDraft(changed, for: destination) }
                }
            })
        return TextField("", text: input, selection: $selection, axis: .vertical)
            .focused($active).lineLimit(1...9)
            .id(id.uuidString + destination.key)
            .accessibilityLabel("Capture text").accessibilityIdentifier("capture.input")
    }

    private var draftControls: some View {
        HStack(spacing: 19) {
            Button {
                active = false
                discarding = true
            } label: { Image(systemName: "trash") }
                .accessibilityLabel("Discard Draft").accessibilityIdentifier("capture.discard")
            Button {
                let margin = text.components(separatedBy: "\n").last?.prefix { $0 == " " || $0 == "\t" } ?? ""
                let value = text + "\n" + String(margin) + "  "
                let id = graph.id
                let target = graph.captureTarget
                if store.commit({ $0.mutate(id) { $0.setCaptureDraft(value, for: target) } }) {
                    selection = TextSelection(insertionPoint: value.endIndex)
                    active = true
                }
            } label: { Label("Child", systemImage: "increase.indent") }
                .accessibilityIdentifier("capture.child")
        }.foregroundStyle(RoamPalette.link).frame(minHeight: 36)
    }

    private func change(_ destination: CaptureDestination, carry: Bool = true) {
        active = false
        selection = nil
        let id = graph.id
        var success = false
        guard store.commit({ book in
            book.mutate(id) { success = $0.selectCapture(destination, carryDraft: carry) }
        }) else { return }
        if success { return }
        if carry { conflict = destination }
        else { store.error = "Choose another page. The selected page is no longer available." }
    }

    private func discard() {
        let id = graph.id
        let target = graph.captureTarget
        store.commit { $0.mutate(id) { $0.setCaptureDraft("", for: target) } }
    }

    private func send() {
        let value = text
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { active = true; return }
        let now = Date()
        let id = graph.id
        let destination = graph.captureTarget
        var inserted: UUID?
        let insert: (inout NoteGraph) -> Void = { graph in
            inserted = graph.sendCapture(value, to: destination, at: now)
        }
        let saved: Bool
        if id == store.graph.id { saved = store.modify(insert) }
        else { saved = store.commit { $0.mutate(id, insert) } }
        guard saved else { return }
        if inserted != nil { active = false; selection = nil }
        else if !graph.captureDraft.isEmpty {
            store.error = "The destination changed. Choose an available page to send this draft."
        }
    }
}
