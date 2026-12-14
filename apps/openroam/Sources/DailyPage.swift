import SwiftUI

struct DailyPage: View {
    @EnvironmentObject private var store: GraphStore
    @State private var renaming = false
    @State private var newName = ""
    @State private var deleting = false
    @State private var linked = true
    @State private var unlinked = false
    @State private var showTitle = false
    @FocusState private var focus: UUID?
    private var page: OutlinePage { store.page }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        heading
                            .onGeometryChange(for: Bool.self) { geometry in
                                geometry.frame(in: .scrollView).maxY < 0
                            } action: { showTitle = $0 }
                        if page.blocks.isEmpty {
                            Button {
                                store.add()
                            } label: {
                                HStack(spacing: 15) {
                                    Text("•").foregroundStyle(RoamPalette.icon)
                                    Text("Click here to start writing. Type '/' to see commands.")
                                        .foregroundStyle(RoamPalette.faint).lineLimit(2)
                                }.font(.system(size: 14)).frame(maxWidth: .infinity, minHeight: 39, alignment: .leading)
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityIdentifier("roam.start")
                        } else {
                            ForEach(page.visible(root: store.zoom)) { block in
                                blockRow(block).id(block.id)
                            }
                            Button {
                                store.add(after: store.zoom, child: store.zoom != nil)
                            } label: {
                                HStack {
                                    Image(systemName: "plus").font(.caption)
                                    Text("Add a block").font(.footnote)
                                }.foregroundStyle(RoamPalette.muted).frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityIdentifier("roam.add")
                        }
                        if store.zoom == nil {
                            referenceGroups
                        }
                    }
                    .padding(.horizontal, 15).padding(.bottom, 110)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: store.editing, initial: true) { _, id in
                    focus = id
                    if let id {
                        Task { @MainActor in
                            await Task.yield()
                            focus = id
                            withAnimation { proxy.scrollTo(id, anchor: .center) }
                        }
                    }
                }
                .onChange(of: store.highlight, initial: true) { _, id in
                    if let id {
                        Task { @MainActor in await Task.yield(); proxy.scrollTo(id, anchor: .center) }
                    }
                }
            }
            if let id = store.editing {
                if let index = page.index(id) {
                    suggestions(for: page.blocks[index])
                    editingBar(for: page.blocks[index])
                }
            }
        }
        .alert("Rename Page", isPresented: $renaming) {
            TextField("Page name", text: $newName)
            Button("Rename") {
                var renamed = false
                store.modify { renamed = $0.rename(page.id, to: newName) }
                if !renamed { store.error = "Choose an unused page name." }
            }.disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Move \(page.title) to Trash?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Move to Trash", role: .destructive) { store.removePage() }
        }
    }

    private var topBar: some View {
        HStack(spacing: 9) {
            Button { open(.sidebar) } label: { Image(systemName: "list.bullet.indent").frame(width: 29, height: 37) }
                .accessibilityLabel("Sidebar").accessibilityIdentifier("roam.sidebar")
            if !store.trail.isEmpty || store.zoom != nil {
                Button { store.back() } label: { Image(systemName: "chevron.left") }
                    .accessibilityLabel("Back").accessibilityIdentifier("roam.back")
            } else { Spacer(minLength: 1).frame(maxWidth: 31) }
            Circle().fill(Color(red: 0.28, green: 0.72, blue: 0.53)).frame(width: 9, height: 9)
                .accessibilityLabel("On this iPhone")
            Button { open(.search) } label: {
                HStack(spacing: 5) {
                    Image(systemName: "magnifyingglass")
                    Text(showTitle ? page.title : "Find or Create Page")
                        .font(.system(size: 14)).foregroundStyle(RoamPalette.muted)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 7).frame(height: 29)
                .overlay { Capsule().stroke(RoamPalette.line) }
            }.accessibilityIdentifier("roam.search").keyboardShortcut("u", modifiers: .command)
            Button { open(.calendar) } label: { Image(systemName: "calendar") }
                .accessibilityLabel("Calendar").accessibilityIdentifier("roam.calendar")
            Menu {
                Button(page.pinned ? "Remove Shortcut" : "Add to Shortcuts", systemImage: "star") { store.togglePin() }
                if page.daily == nil {
                    Button("Rename Page", systemImage: "pencil") { newName = page.title; renaming = true }
                }
                Button("All Pages", systemImage: "doc.on.doc") { open(.allPages) }
                Button("Graph Overview", systemImage: "point.3.connected.trianglepath.dotted") { open(.map) }
                Button("Tasks", systemImage: "checklist") { open(.tasks) }
                Button("Undo", systemImage: "arrow.uturn.backward") { store.undo() }.disabled(!store.canUndo)
                Button("Redo", systemImage: "arrow.uturn.forward") { store.redo() }.disabled(!store.canRedo)
                ShareLink(item: page.markdown) { Label("Share Markdown", systemImage: "square.and.arrow.up") }
                Button("Settings", systemImage: "gearshape") { open(.settings) }
                if page.daily == nil {
                    Button("Delete Page", systemImage: "trash", role: .destructive) { deleting = true }
                }
            } label: { Image(systemName: "ellipsis").frame(width: 20, height: 36) }
                .accessibilityLabel("Page Options").accessibilityIdentifier("roam.options")
            Button { open(.help) } label: { Image(systemName: "questionmark.circle.fill") }
                .accessibilityLabel("Help").accessibilityIdentifier("roam.help")
        }.buttonStyle(.plain).font(.system(size: 16, weight: .semibold))
            .foregroundStyle(RoamPalette.icon).padding(.horizontal, 14).frame(height: 43)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(page.title)
                .font(.system(size: 35, weight: .semibold)).tracking(-0.3).lineLimit(4)
                .minimumScaleFactor(0.84).accessibilityAddTraits(.isHeader).accessibilityIdentifier("roam.title")
            if store.zoom != nil {
                Button("Show Entire Page", systemImage: "arrow.up.left") { store.zoom = nil }
                    .font(.footnote)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 32).padding(.bottom, 25)
        .onTapGesture { store.finishEditing() }
    }

    private func blockRow(_ block: OutlineBlock) -> some View {
        let base = store.zoom.flatMap(page.index).map { page.blocks[$0].level } ?? 0
        let depth = min(9, max(0, block.level - base))
        return HStack(alignment: .top, spacing: 0) {
            ForEach(0..<depth, id: \.self) { _ in
                Rectangle().fill(RoamPalette.line).frame(width: 1).padding(.trailing, 16)
            }
            Button {
                if page.hasChildren(block.id) { store.editBlock(block.id) { $0.folded.toggle() } }
                else { store.enter(block.id) }
            } label: {
                ZStack {
                    if block.folded && page.hasChildren(block.id) {
                        Circle().fill(RoamPalette.faint.opacity(0.7)).frame(width: 15, height: 15)
                    }
                    Circle().fill(RoamPalette.icon).frame(width: 5, height: 5)
                }.frame(width: 21, height: 31).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(page.hasChildren(block.id) ? (block.folded ? "Expand" : "Collapse") : "Edit Block")
            .accessibilityIdentifier("bullet." + block.body)
            .draggable(block.id.uuidString)
            if store.editing == block.id {
                TextField("Type '/' for commands", text: binding(for: block), axis: .vertical)
                    .font(.system(size: store.library.fontSize))
                    .textInputAutocapitalization(.sentences)
                    .focused($focus, equals: block.id)
                    .accessibilityIdentifier("roam.blockEditor")
                    .padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                if let checked = block.checked {
                    Button { store.editBlock(block.id) { $0.toggle() } } label: {
                        Image(systemName: checked ? "checkmark.square.fill" : "square")
                            .foregroundStyle(checked ? RoamPalette.link : RoamPalette.icon)
                            .frame(width: 24, height: 31)
                    }.buttonStyle(.plain).accessibilityLabel(checked ? "Reopen Task" : "Complete Task")
                        .accessibilityIdentifier("todo." + block.body)
                }
                LinkedBlock(block: block)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, minHeight: 31, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture { store.enter(block.id) }
                    .accessibilityIdentifier("block." + block.body)
            }
        }
        .background(store.highlight == block.id ? Color.yellow.opacity(0.20) : .clear, in: RoundedRectangle(cornerRadius: 4))
        .contextMenu { blockMenu(block) }
        .dropDestination(for: String.self) { values, _ in
            guard let raw = values.first, let id = UUID(uuidString: raw), page.index(id) != nil else { return false }
            store.editPage { $0.move(id, before: block.id) }
            return true
        }
    }

    @ViewBuilder private func blockMenu(_ block: OutlineBlock) -> some View {
        Button("Edit", systemImage: "pencil") { store.enter(block.id) }
        Button("Zoom In", systemImage: "arrow.up.left.and.arrow.down.right") {
            store.finishEditing()
            store.zoom = block.id
            store.editBlock(block.id) { $0.folded = false }
        }
        Button("Add Child", systemImage: "plus") { store.add(after: block.id, child: true) }
        Button("Indent", systemImage: "increase.indent") { store.editPage { $0.adjust(block.id, indent: true) } }
        Button("Outdent", systemImage: "decrease.indent") { store.editPage { $0.adjust(block.id, indent: false) } }
        Button("Move to Page", systemImage: "arrow.right") { open(.target(block.id)) }
        Button("Copy Block Reference", systemImage: "link") { UIPasteboard.general.string = block.reference }
        Button("Toggle Task", systemImage: "checkmark.square") { store.editBlock(block.id) { $0.toggle() } }
        Menu("Heading", systemImage: "textformat.size") {
            ForEach(0...3, id: \.self) { level in
                Button(level == 0 ? "Normal" : "Heading \(level)") { store.editBlock(block.id) { $0.heading = level } }
            }
        }
        Button("Delete Block and Children", systemImage: "trash", role: .destructive) { store.remove(block.id) }
    }

    private func binding(for block: OutlineBlock) -> Binding<String> {
        Binding(get: { store.page.blocks.first { $0.id == block.id }?.text ?? "" }, set: { text in
            if text.contains("\n") {
                let lines = text.components(separatedBy: "\n")
                var previous = block.id
                store.setText(lines.first ?? "", for: block.id)
                store.finishEditing()
                store.editPage { target in
                    for value in lines.dropFirst() { previous = target.append(value, after: previous) }
                }
                store.enter(previous)
            } else { store.setText(text, for: block.id) }
        })
    }

    @ViewBuilder private var referenceGroups: some View {
        let refs = store.graph.backlinks(to: page.id)
        let mentions = store.graph.unlinked(to: page.id)
        if !refs.isEmpty { referenceGroup("Linked References", hits: refs, expanded: $linked) }
        if !mentions.isEmpty { referenceGroup("Unlinked References", hits: mentions, expanded: $unlinked) }
    }

    private func referenceGroup(_ heading: String, hits: [RoamHit], expanded: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Button {
                expanded.wrappedValue.toggle()
            } label: {
                HStack {
                    Image(systemName: expanded.wrappedValue ? "chevron.down" : "chevron.right")
                    Text("\(hits.count) " + heading).font(.headline)
                }.foregroundStyle(RoamPalette.icon)
            }.accessibilityIdentifier("refs." + heading)
            if expanded.wrappedValue {
                ForEach(hits) { hit in
                    Button { store.navigate(hit.page, block: hit.id) } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(hit.title).foregroundStyle(RoamPalette.link).font(.subheadline.weight(.semibold))
                            Text("•  " + hit.block.body).font(.system(size: store.library.fontSize))
                        }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
                            .background(RoamPalette.surface, in: RoundedRectangle(cornerRadius: 5))
                    }.buttonStyle(.plain).accessibilityIdentifier("ref." + hit.block.body)
                }
            }
        }.padding(.top, 35)
    }

    private func open(_ panel: GraphPanel) { store.finishEditing(); store.panel = panel }

    private func editingBar(for block: OutlineBlock) -> some View {
        HStack(spacing: 15) {
            Button { store.editPage { $0.adjust(block.id, indent: false) } } label: {
                Image(systemName: "decrease.indent")
            }.accessibilityLabel("Outdent").accessibilityIdentifier("edit.outdent")
            Button { store.editPage { $0.adjust(block.id, indent: true) } } label: {
                Image(systemName: "increase.indent")
            }.accessibilityLabel("Indent").accessibilityIdentifier("edit.indent")
            Button { store.editBlock(block.id) { $0.toggle() } } label: {
                Image(systemName: "checkmark.square")
            }.accessibilityLabel("Task").accessibilityIdentifier("edit.task")
            Button { store.panel = .link(block.id) } label: { Text("[[ ]]") }
                .accessibilityLabel("Insert Page").accessibilityIdentifier("edit.page")
            Button { store.panel = .blockLink(block.id) } label: { Text("(( ))") }
                .accessibilityLabel("Insert Block Reference").accessibilityIdentifier("edit.reference")
            Button { store.add(after: block.id) } label: { Image(systemName: "return") }
                .accessibilityLabel("New Block").accessibilityIdentifier("edit.return")
            Spacer(minLength: 0)
            Button("Done") { focus = nil; store.finishEditing() }
                .font(.subheadline.bold()).foregroundStyle(RoamPalette.link).accessibilityIdentifier("edit.done")
        }
        .font(.system(size: 16, weight: .medium))
        .foregroundStyle(RoamPalette.icon)
        .padding(.horizontal, 15).frame(height: 44).background(.bar)
    }

    @ViewBuilder private func suggestions(for block: OutlineBlock) -> some View {
        if let tail = block.text.range(of: "[[", options: .backwards), !block.text[tail.upperBound...].contains("]]") {
            let query = String(block.text[tail.upperBound...])
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(store.graph.available.filter { query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) }.prefix(9)) { page in
                        Button(page.title) { store.insert("[[\(page.title)]]", into: block.id, prefix: "[[") }
                    }
                    if !query.isEmpty && store.graph.page(named: query) == nil {
                        Button("Create “\(query)”") { store.insert("[[\(query)]]", into: block.id, prefix: "[[") }
                    }
                }.buttonStyle(.bordered).padding(.horizontal)
            }.frame(height: 49)
        } else if let slash = block.text.range(of: "/", options: .backwards),
                  slash.lowerBound == block.text.startIndex || block.text[block.text.index(before: slash.lowerBound)].isWhitespace {
            let text = String(block.text[slash.upperBound...])
            let commands = ["TODO", "Today", "Tomorrow", "Current Time", "Date Picker", "Page Reference", "Block Reference", "Heading 1", "Heading 2"]
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(commands.filter { text.isEmpty || $0.localizedCaseInsensitiveContains(text) }, id: \.self) { command in
                        Button(command) { run(command, in: block) }.accessibilityIdentifier("command." + command)
                    }
                }.buttonStyle(.bordered).padding(.horizontal)
            }.frame(height: 49)
        }
    }

    private func run(_ command: String, in block: OutlineBlock) {
        let today = Date()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        let value: String
        switch command {
        case "TODO": value = "{{[[TODO]]}} "
        case "Today": value = "[[\(RoamDate.title(today))]]"
        case "Tomorrow": value = "[[\(RoamDate.title(tomorrow))]]"
        case "Current Time": value = RoamDate.time(today)
        default: value = ""
        }
        store.insert(value, into: block.id, prefix: "/")
        switch command {
        case "Date Picker": store.panel = .dateLink(block.id)
        case "Page Reference": store.panel = .link(block.id)
        case "Block Reference": store.panel = .blockLink(block.id)
        case "Heading 1": store.editBlock(block.id) { $0.heading = 1 }
        case "Heading 2": store.editBlock(block.id) { $0.heading = 2 }
        default: break
        }
    }
}

struct LinkedBlock: View {
    @EnvironmentObject private var store: GraphStore
    let block: OutlineBlock
    var body: some View {
        let size = store.library.fontSize + (block.heading == 0 ? 0 : Double(max(1, 4 - block.heading)) * 4)
        Text(decorated)
            .font(.system(size: size, weight: block.heading == 0 ? .regular : .bold))
            .strikethrough(block.checked == true)
            .lineSpacing(3)
            .foregroundStyle(block.checked == true ? RoamPalette.muted : RoamPalette.ink)
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == "localgraph", let index = Int(url.lastPathComponent) else { return .discarded }
                let tokens = RoamToken.parse(block.body)
                guard tokens.indices.contains(index) else { return .discarded }
                let token = tokens[index]
                if token.kind == .block { store.panel = .reference(token.text) }
                else { store.open(token.text) }
                return .handled
            })
    }

    private var decorated: AttributedString {
        let plain = block.body
        if plain.isEmpty { return AttributedString(" ") }
        let source = plain as NSString
        var result = AttributedString()
        var start = 0
        for (index, token) in RoamToken.parse(plain).enumerated() {
            result += markdown(source.substring(with: NSRange(location: start, length: token.range.location - start)))
            let prefix = token.kind == .tag ? "#" : ""
            let brackets = store.library.brackets && token.kind == .page
            if brackets { result += bracket("[[") }
            let name = token.kind == .block ? store.graph.resolve(token.text)?.block.body ?? "Missing block" : token.text
            var linked = AttributedString(prefix + name)
            linked.foregroundColor = RoamPalette.link
            linked.link = URL(string: "localgraph://jump/\(index)")
            if token.kind == .block { linked.underlineStyle = .single }
            result += linked
            if brackets { result += bracket("]]") }
            start = NSMaxRange(token.range)
        }
        result += markdown(source.substring(from: start))
        return result
    }

    private func bracket(_ value: String) -> AttributedString {
        var result = AttributedString(value)
        result.foregroundColor = RoamPalette.faint
        return result
    }
    private func markdown(_ value: String) -> AttributedString {
        (try? AttributedString(markdown: value, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(value)
    }
}
