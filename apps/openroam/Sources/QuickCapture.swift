import SwiftUI

struct GraphList: View {
    @EnvironmentObject private var store: GraphStore
    @State private var query = ""
    @State private var naming = false
    @State private var name = ""
    @State private var renaming: UUID?

    private var items: [NoteGraph] {
        store.library.graphs.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }
            .sorted { $0.visited > $1.visited }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Image(systemName: "network").font(.system(size: 31, weight: .medium))
                Text("Roam").font(.system(size: 32, design: .serif))
                Spacer()
                Button { name = ""; renaming = nil; naming = true } label: {
                    Image(systemName: "plus").font(.system(size: 19, weight: .medium))
                        .foregroundStyle(RoamPalette.icon).frame(width: 35, height: 39)
                }.accessibilityLabel("New Graph").accessibilityIdentifier("graph.new")
            }
            .padding(.horizontal, 16).frame(height: 57)
            Divider()
            HStack(spacing: 11) {
                Image(systemName: "magnifyingglass").font(.system(size: 20)).foregroundStyle(.secondary)
                TextField("Search graph names", text: $query).font(.system(size: 14)).autocorrectionDisabled()
                    .accessibilityIdentifier("graph.query")
            }.padding(.horizontal, 16).padding(.top, 24).padding(.bottom, 25)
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
                        Button("Create “\(query)”") { store.createGraph(query) }.padding()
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
    @State private var pageID: UUID?
    @State private var stamp = Date()
    @FocusState private var active: Bool
    private var graph: NoteGraph { store.library.graphs.first { $0.id == graphID } ?? store.graph }
    private var page: OutlinePage? { pageID.flatMap(graph.page) }
    private var key: String { pageID?.uuidString ?? "today" }
    private var text: String { graph.drafts[key] ?? "" }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Menu {
                        ForEach(store.library.graphs) { item in
                            Button(item.name) { graphID = item.id; pageID = nil; stamp = Date() }
                        }
                    } label: { menuRow("Graph", name: graph.name) }
                        .accessibilityIdentifier("capture.graph")
                    Menu {
                        Button("Today", systemImage: "calendar") { pageID = nil; stamp = Date() }
                        ForEach(graph.available.sorted { $0.modified > $1.modified }) { item in
                            Button(item.title) { pageID = item.id; stamp = Date() }
                        }
                    } label: {
                        menuRow("Page", name: page?.title ?? "Today", hint: page == nil ? RoamDate.title(stamp) : "")
                    }.accessibilityIdentifier("capture.page")
                    HStack(spacing: 4) {
                        Text("•").foregroundStyle(RoamPalette.icon).padding(.trailing, 6)
                        let open = Text("[[").foregroundStyle(RoamPalette.faint)
                        let close = Text("]]").foregroundStyle(RoamPalette.faint)
                        let day = Text(RoamDate.title(stamp)).foregroundStyle(RoamPalette.link)
                        Text("\(open)\(day)\(close) at \(RoamDate.time(stamp))")
                    }.padding(.leading, 20).padding(.top, 14)
                    HStack(alignment: .top, spacing: 10) {
                        Rectangle().fill(RoamPalette.faint).frame(width: 1)
                        Text("•").foregroundStyle(RoamPalette.icon).padding(.leading, 12)
                        TextField("", text: Binding(get: { text }, set: { changed in
                            let id = graph.id
                            let current = key
                            store.commit { library in
                                library.mutate(id) { graph in graph.drafts[current] = changed.isEmpty ? nil : changed }
                            }
                        }), axis: .vertical)
                        .focused($active).lineLimit(1...9)
                        .accessibilityLabel("Capture text").accessibilityIdentifier("capture.input")
                    }.fixedSize(horizontal: false, vertical: true).padding(.leading, 23)
                        .frame(minHeight: 24, alignment: .topLeading)
                    HStack {
                        Spacer()
                        Button("Send") { send() }
                            .font(.system(size: 14)).foregroundStyle(.white)
                            .padding(.horizontal, 11).frame(height: 31)
                            .background(RoamPalette.link.gradient, in: RoundedRectangle(cornerRadius: 3))
                            .overlay { RoundedRectangle(cornerRadius: 3).stroke(.black.opacity(0.25), lineWidth: 1) }
                            .accessibilityIdentifier("capture.send")
                    }
                    Spacer(minLength: max(65, geo.size.height - 367))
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
                .padding(.horizontal, 13).padding(.top, 27).padding(.bottom, 25)
                .font(.system(size: 14))
            }.scrollDismissesKeyboard(.interactively)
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
        .padding(.horizontal, 6).frame(height: 37)
        .overlay { RoundedRectangle(cornerRadius: 2).stroke(RoamPalette.line, lineWidth: 1) }
        .contentShape(Rectangle())
    }

    private func send() {
        let value = text
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { active = true; return }
        let now = Date()
        let target = graph.id
        let chosen = pageID
        let draftKey = key
        let insert: (inout NoteGraph) -> Void = { graph in
            let page = chosen ?? graph.ensure(RoamDate.title(now), date: now)
            if graph.capture(value, into: page, at: now) != nil { graph.drafts[draftKey] = nil }
        }
        let saved: Bool
        if target == store.graph.id { saved = store.modify(insert) }
        else { saved = store.commit { $0.mutate(target, insert) } }
        if saved { active = false; stamp = Date() }
    }
}
