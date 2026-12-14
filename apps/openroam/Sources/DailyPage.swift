import SwiftUI

struct DailyPage: View {
    @EnvironmentObject private var store: GraphStore
    @State private var renaming = false
    @State private var newName = ""
    @State private var deleting = false
    @State private var showTitle = false
    @State private var scroll = ScrollPosition(edge: .top)
    @State private var offset: CGFloat = 0
    @State private var savedOffsets: [UUID: CGFloat] = [:]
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
                                if block.id != store.zoom || store.editing == block.id {
                                    blockRow(block).id(block.id)
                                }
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
                            PageReferences(page: page).id(page.id)
                        }
                    }
                    .padding(.horizontal, 15).padding(.bottom, 110)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollPosition($scroll)
                .onScrollGeometryChange(for: CGFloat.self) { geometry in
                    max(0, geometry.contentOffset.y + geometry.contentInsets.top)
                } action: { _, value in offset = value }
                .onChange(of: store.zoom) { old, new in
                    savedOffsets[old ?? page.id] = offset
                    let target = savedOffsets[new ?? page.id] ?? 0
                    Task { @MainActor in
                        await Task.yield()
                        scroll.scrollTo(y: target)
                    }
                }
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
                .overlay { Capsule().stroke(Color(uiColor: .separator), lineWidth: 1) }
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
            .foregroundStyle(RoamPalette.icon).padding(.horizontal, 15).frame(height: 43)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let zoom = store.zoom, let index = page.index(zoom) {
                let root = page.blocks[index]
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button(page.title) { store.focusBranch(nil) }.accessibilityIdentifier("crumb.page")
                        ForEach(page.ancestors(of: zoom)) { ancestor in
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(RoamPalette.muted)
                            Button(ancestor.body.isEmpty ? "Untitled" : ancestor.body) { store.focusBranch(ancestor.id) }
                                .lineLimit(1).frame(maxWidth: 170).accessibilityIdentifier("crumb." + ancestor.body)
                        }
                    }.font(.system(size: 14)).foregroundStyle(RoamPalette.link).padding(.vertical, 8)
                }
                if store.editing != zoom {
                    Text(root.body.isEmpty ? "Untitled" : root.body)
                        .font(.system(size: 30, weight: .semibold)).lineLimit(5)
                        .minimumScaleFactor(0.84).accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("roam.focusedTitle")
                        .onTapGesture { store.enter(zoom) }
                        .contextMenu { blockMenu(root) }
                }
            } else {
                Text(page.title)
                    .font(.system(size: 35, weight: .medium)).tracking(0.2).lineLimit(4)
                    .minimumScaleFactor(0.84).accessibilityAddTraits(.isHeader).accessibilityIdentifier("roam.title")
                    .onTapGesture { store.finishEditing() }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, store.zoom == nil ? 36 : 12).padding(.bottom, 27)
    }

    private func blockRow(_ block: OutlineBlock) -> some View {
        let base = store.zoom.flatMap(page.index).map { page.blocks[$0].level + 1 } ?? 0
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
            .accessibilityIdentifier("bullet." + block.body.trimmingCharacters(in: .whitespaces))
            .draggable(block.id.uuidString)
            if store.editing == block.id {
                TextField("Type '/' for commands", text: binding(for: block),
                          selection: store.selection(for: block.id), axis: .vertical)
                    .font(.system(size: store.library.fontSize))
                    .textInputAutocapitalization(.sentences)
                    .focused($focus, equals: block.id)
                    .accessibilityIdentifier("roam.blockEditor")
                    .padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading)
            } else {
                if let state = block.task {
                    Button {
                        store.modify { _ = $0.changeTask(block.id, on: page.id, to: state.next) }
                    } label: {
                        Image(systemName: state.icon)
                            .foregroundStyle(state == .done ? RoamPalette.link : RoamPalette.icon)
                            .frame(width: 24, height: 31)
                    }.buttonStyle(.plain).accessibilityLabel(state.next.action)
                        .accessibilityValue(state.rawValue).accessibilityIdentifier("todo." + block.body)
                }
                if let token = block.tokens.first, token.kind == .block, block.body == "((" + token.text + "))" {
                    let source = store.graph.resolve(token.text)
                    Button { store.panel = .reference(token.text) } label: {
                        HStack(spacing: 6) {
                            Image(systemName: source == nil ? "questionmark.square" : "link").font(.caption)
                            Text(source?.block.body ?? "Missing block").underline().multilineTextAlignment(.leading)
                        }.foregroundStyle(source == nil ? RoamPalette.muted : RoamPalette.link)
                            .frame(maxWidth: .infinity, minHeight: 31, alignment: .leading).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("reference." + (source?.block.body ?? "missing"))
                } else {
                    LinkedBlock(block: block)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, minHeight: 31, alignment: .leading)
                        .contentShape(Rectangle())
                        .onTapGesture { store.enter(block.id) }
                        .accessibilityIdentifier("block." + block.body.trimmingCharacters(in: .whitespaces))
                }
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
        let pageLinks = RoamToken.parse(block.body).filter { $0.kind != .block }
        if pageLinks.count == 1, let link = pageLinks.first {
            Button("Open " + link.text, systemImage: "arrow.up.forward") { store.open(link.text) }
                .accessibilityIdentifier("open.link." + link.text)
        } else if pageLinks.count > 1 {
            Menu("Open Page", systemImage: "arrow.up.forward") {
                ForEach(pageLinks.indices, id: \.self) { index in
                    Button(pageLinks[index].text) { store.open(pageLinks[index].text) }
                }
            }
        }
        Button("Zoom In", systemImage: "arrow.up.left.and.arrow.down.right") {
            store.focusBranch(block.id)
        }
        Button("Add Child", systemImage: "plus") { store.add(after: block.id, child: true) }
        Button("Indent", systemImage: "increase.indent") { store.editPage { $0.adjust(block.id, indent: true) } }
        Button("Outdent", systemImage: "decrease.indent") { store.editPage { $0.adjust(block.id, indent: false) } }
        Button("Move to Page", systemImage: "arrow.right") { open(.target(block.id)) }
        if store.zoom != block.id {
            Menu("Reorder", systemImage: "arrow.up.arrow.down") { moveActions(block) }
        }
        Button("Copy Block Reference", systemImage: "link") { store.copyReference(block) }
        if page.previousSibling(of: block.id) != nil {
            Button("Merge with Previous", systemImage: "arrow.merge") { store.mergePrevious(block.id) }
        }
        if let state = block.task {
            Menu("Task", systemImage: state.icon) {
                ForEach(OutlineTaskState.allCases.filter { $0 != state }, id: \.self) { choice in
                    Button(choice.action, systemImage: choice.icon) {
                        store.modify { _ = $0.changeTask(block.id, on: page.id, to: choice) }
                    }
                }
            }
        } else {
            Button("Make Task", systemImage: "checkmark.square") {
                store.modify { _ = $0.changeTask(block.id, on: page.id, to: .open) }
            }
        }
        Menu("Heading", systemImage: "textformat.size") {
            ForEach(0...3, id: \.self) { level in
                Button(level == 0 ? "Normal" : "Heading \(level)") { store.editBlock(block.id) { $0.heading = level } }
            }
        }
        Button("Delete Block and Children", systemImage: "trash", role: .destructive) { store.remove(block.id) }
    }

    private func binding(for block: OutlineBlock) -> Binding<String> {
        Binding(get: { store.page.blocks.first { $0.id == block.id }?.text ?? "" }, set: { text in
            guard store.editing == block.id else { return }
            if text.contains(where: \.isNewline) { store.split(block, text: text) }
            else { store.setText(text, for: block.id) }
        })
    }

    private func open(_ panel: GraphPanel) { store.finishEditing(); store.panel = panel }

    @ViewBuilder private func moveActions(_ block: OutlineBlock) -> some View {
        Button("Move Up", systemImage: "arrow.up") { store.moveSibling(block.id, down: false) }
            .disabled(page.previousSibling(of: block.id) == nil)
        Button("Move Down", systemImage: "arrow.down") { store.moveSibling(block.id, down: true) }
            .disabled(page.nextSibling(of: block.id) == nil)
    }

    private func editingBar(for block: OutlineBlock) -> some View {
        HStack(spacing: 12) {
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
            Button { store.split(block) } label: { Image(systemName: "return") }
                .accessibilityLabel("Split Block").accessibilityIdentifier("edit.return")
            Menu {
                Button("Previous Word", systemImage: "chevron.left") { store.moveByWord(block, forward: false) }
                Button("Next Word", systemImage: "chevron.right") { store.moveByWord(block, forward: true) }
                if store.zoom != block.id {
                    Divider()
                    moveActions(block)
                    if page.previousSibling(of: block.id) != nil {
                        Button("Merge with Previous", systemImage: "arrow.merge") { store.mergePrevious(block.id) }
                    }
                }
            } label: { Image(systemName: "ellipsis.circle") }
                .accessibilityLabel("Block Actions").accessibilityIdentifier("edit.actions")
            Spacer(minLength: 0)
            Button("Done") { focus = nil; store.finishEditing() }
                .font(.subheadline.bold()).foregroundStyle(RoamPalette.link).accessibilityIdentifier("edit.done")
        }
        .font(.system(size: 16, weight: .medium))
        .foregroundStyle(RoamPalette.icon)
        .padding(.horizontal, 15).frame(height: 44).background(.bar)
    }

    @ViewBuilder private func suggestions(for block: OutlineBlock) -> some View {
        let before = store.selectedText(in: block).before
        if let tail = before.range(of: "[[", options: .backwards), !before[tail.upperBound...].contains("]]") {
            let query = String(before[tail.upperBound...])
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
        } else if let slash = before.range(of: "/", options: .backwards),
                  slash.lowerBound == before.startIndex || before[before.index(before: slash.lowerBound)].isWhitespace {
            let text = String(before[slash.upperBound...])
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

struct PageReferences: View {
    @EnvironmentObject private var store: GraphStore
    let page: OutlinePage
    @State private var linked = true
    @State private var unlinked = false
    @State private var confirming = false
    @State private var pending: [RoamHit] = []

    var body: some View {
        let references = store.graph.backlinks(to: page.id)
        let mentions = store.graph.unlinked(to: page.id)
        VStack(alignment: .leading, spacing: 0) {
            if !references.isEmpty {
                group("Linked References", hits: references, expanded: $linked, allowLink: false)
            }
            if !mentions.isEmpty {
                group("Unlinked References", hits: mentions, expanded: $unlinked, allowLink: true)
            }
        }
        .alert("Link mentions of \(page.title)?", isPresented: $confirming) {
            Button("Link All") { convert(pending) }
            Button("Cancel", role: .cancel) { pending = [] }
        } message: {
            Text("Create page links in \(pending.count) source blocks. You can undo this from Page Options.")
        }
    }

    private func group(_ heading: String, hits: [RoamHit], expanded: Binding<Bool>, allowLink: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            HStack {
                Button { expanded.wrappedValue.toggle() } label: {
                    HStack(spacing: 7) {
                        Image(systemName: expanded.wrappedValue ? "chevron.down" : "chevron.right")
                            .font(.caption.bold())
                        Text("\(hits.count) " + heading).font(.headline)
                    }.foregroundStyle(RoamPalette.icon)
                }.accessibilityIdentifier("refs." + heading)
                Spacer()
                if allowLink && expanded.wrappedValue && hits.count > 1 {
                    Button("Link All") {
                        pending = hits
                        confirming = true
                    }.font(.subheadline.weight(.medium)).foregroundStyle(RoamPalette.link)
                        .accessibilityIdentifier("refs.linkAll")
                }
            }
            if expanded.wrappedValue {
                ForEach(hits) { hit in
                    HStack(alignment: .top, spacing: 10) {
                        Button { store.navigate(hit.page, block: hit.id) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(hit.title).foregroundStyle(RoamPalette.link).font(.subheadline.weight(.semibold))
                                if let source = store.graph.page(hit.page) {
                                    let path = source.ancestors(of: hit.id).map(\.body).joined(separator: " › ")
                                    if !path.isEmpty {
                                        Text(path).font(.footnote).foregroundStyle(RoamPalette.muted).lineLimit(2)
                                    }
                                }
                                Text("•  " + hit.block.body).font(.system(size: store.library.fontSize))
                            }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("ref." + hit.block.body)
                        if allowLink {
                            Button("Link") { convert([hit]) }
                                .font(.footnote.weight(.semibold)).foregroundStyle(RoamPalette.link)
                                .accessibilityIdentifier("mention.link." + hit.block.body)
                        }
                    }
                    .padding(12).background(RoamPalette.surface, in: RoundedRectangle(cornerRadius: 5))
                }
            }
        }.padding(.top, 35)
    }

    private func convert(_ hits: [RoamHit]) {
        store.finishEditing()
        var count = 0
        if store.modify({ graph in count = graph.linkMentions(of: page.id, in: hits) }) {
            if count > 0 { linked = true }
            if count < hits.count { store.error = "Some source blocks changed. Review the remaining mentions." }
        }
        pending = []
    }
}

struct LinkedBlock: View {
    @EnvironmentObject private var store: GraphStore
    let block: OutlineBlock
    var body: some View {
        let size = store.library.fontSize + (block.heading == 0 ? 0 : Double(max(1, 4 - block.heading)) * 4)
        Text(decorated)
            .font(.system(size: size, weight: block.heading == 0 ? .regular : .bold))
            .strikethrough(block.task == .done || block.task == .canceled)
            .lineSpacing(3)
            .foregroundStyle(block.task == .done || block.task == .canceled ? RoamPalette.muted : RoamPalette.ink)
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
