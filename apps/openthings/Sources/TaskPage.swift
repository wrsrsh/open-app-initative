import SwiftUI

private extension View {
    func taskRowInsets() -> some View {
        self.listRowInsets(EdgeInsets(top: 0, leading: 19, bottom: 0, trailing: 18))
            .listRowSeparator(.hidden).listRowBackground(Color.clear)
    }
}

struct TaskPage: View {
    @EnvironmentObject private var planner: Planner
    @Environment(\.dismiss) private var dismiss
    let list: TaskList
    @State private var sheet: PlannerSheet?
    @State private var movement: PlannerSheet?
    @State private var filter: String?
    @State private var revealedCompleted = Set<UUID>()
    // The List can keep an editor alive for its removal animation. Its binding
    // must remain valid until SwiftUI releases that row.
    @State private var expandedDraft = Todo()
    @State private var expandedID: UUID?
    @State private var expandedDay: Date?
    private var expanded: Todo? {
        get { expandedID == nil ? nil : planner.book.resolvingInlineEdit(expandedDraft) }
        nonmutating set {
            if let newValue { expandedDraft = newValue }
            expandedID = newValue?.id
            if newValue == nil { expandedDay = nil }
        }
    }
    @State private var selected: Set<UUID> = []
    @State private var deleting = false
    private struct Placement: Hashable {
        let id: UUID
        let day: Date?
    }
    @State private var bounds: [Placement: CGRect] = [:]
    private struct HeadingLift {
        let id: UUID
        let location: CGPoint
    }
    @GestureState private var lifted: HeadingLift? = nil
    @State private var headingFrames: [UUID: CGRect] = [:]
    @State private var hover: Placement?
    @State private var dragging = false
    @State private var showUndo = false
    @State private var lastChange = UUID()

    private var project: Project? {
        guard case .project(let id) = list else { return nil }
        return planner.book.projects.first { $0.id == id }
    }
    private var area: UUID? {
        if case .area(let id) = list { return id }
        return nil
    }
    private var canDelete: Bool { project != nil || area != nil || list == .smart(.trash) }
    private var found: [Todo] { planner.book.items(list, now: planner.today) }
    private var tasks: [Todo] {
        if let filter { return found.filter { $0.tags.contains(filter) } }
        return found
    }
    private var archived: Bool { list == .smart(.logbook) || list == .smart(.trash) }

    private var editorPlacement: Placement? {
        expandedID.map { Placement(id: $0, day: expandedDay) }
    }

    var body: some View {
        ScrollViewReader { reader in
            List {
                header.opacity(expanded == nil ? 1 : 0.42).taskRowInsets()
                contents
                Color.clear.frame(height: 95).taskRowInsets()
            }
            // Reveal only the active occurrence. A task can have separate
            // start and due rows on the Upcoming timeline.
            .onChange(of: editorPlacement) { _, placement in
                if let placement { reader.scrollTo(placement) }
            }
        }
        .listStyle(.plain)
        .overlay {
            if let project, !project.headings.isEmpty, movement == nil {
                headingHandles(in: project)
            }
        }
        .onDisappear { if sheet == nil { closeExpanded() } }
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .background(ThingsColor.page.overlay(Color.primary.opacity(expanded == nil ? 0 : 0.025)).ignoresSafeArea())
        .refreshable { sheet = .quickFind }
        .toolbar {
            if movement == nil && expandedID == nil {
                ToolbarItem(placement: .topBarTrailing) {
                    if !selected.isEmpty {
                        Button("Done") { selected.removeAll() }
                            .buttonStyle(.borderedProminent).tint(ThingsColor.blue)
                            .buttonBorderShape(.roundedRectangle(radius: 6))
                            .accessibilityIdentifier("selection.done")
                    } else {
                        Menu { menu } label: { Image(systemName: "ellipsis") }
                            .accessibilityLabel("List Options").accessibilityIdentifier("things.options")
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { if expanded != nil { controls } }
        .overlay(alignment: .bottom) { if expanded == nil && movement == nil { controls } }
        .sheet(item: $sheet, onDismiss: { selected.removeAll() }) {
            PlannerModal(sheet: $sheet, content: $0)
        }
        .fullScreenCover(item: $movement, onDismiss: { selected.removeAll() }) { request in
            PlannerModal(sheet: $movement, content: request)
                .background {
                    Color.black.opacity(0.21).ignoresSafeArea()
                        .onTapGesture { movement = nil }
                }
                .presentationBackground(.clear)
        }
        .navigationBarBackButtonHidden(!selected.isEmpty || expandedID != nil)
        .toolbar(movement == nil && expandedID == nil ? .visible : .hidden, for: .navigationBar)
        .alert(list == .smart(.trash) ? "Empty Trash?" : "Delete \(planner.book.title(list))?", isPresented: $deleting) {
            if list == .smart(.trash) {
                Button("Empty Trash", role: .destructive) {
                    planner.edit { $0.todos.removeAll { $0.deleted != nil } }
                }
            } else {
                Button("Delete List", role: .destructive) {
                    if planner.edit({ $0.removeContainer(list) }) { dismiss() }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(list == .smart(.trash) ? "Remove all items from Trash." : "Your to-dos will be kept outside this list.")
        }
        .task(id: lastChange) {
            guard showUndo else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { withAnimation { showUndo = false } }
        }
    }

    @ViewBuilder private var menu: some View {
        Button("Quick Find", systemImage: "magnifyingglass") { sheet = .quickFind }
        if !tasks.isEmpty {
            Button("Select All", systemImage: "checkmark.circle") { selected = Set(tasks.map(\.id)) }
        }
        let tags = Set(found.flatMap(\.tags)).sorted()
        if !tags.isEmpty {
            Menu("Filter by Tag", systemImage: "tag") {
                Button("All Tags") { filter = nil }
                ForEach(tags, id: \.self) { tag in Button(tag) { filter = tag } }
            }
        }
        if let project {
            Button("New Heading", systemImage: "textformat.size") { sheet = .heading(project.id, nil) }
            Button("When", systemImage: "calendar") { sheet = .projectSchedule(project) }
                .accessibilityIdentifier("project.when")
            Button("Edit Project", systemImage: "pencil") { sheet = .edit(list) }
        }
        if let area {
            Button("New Project", systemImage: "circle") { sheet = .newProject(area) }
            Button("Edit Area", systemImage: "pencil") { sheet = .edit(list) }
        }
        if planner.canUndo { Button("Undo", systemImage: "arrow.uturn.backward") { planner.undo() } }
        if planner.canRedo { Button("Redo", systemImage: "arrow.uturn.forward") { planner.redo() } }
        if canDelete {
            Button(list == .smart(.trash) ? "Empty Trash" : "Delete List", systemImage: "trash", role: .destructive) {
                deleting = true
            }
        }
    }

    private func repeatDescription(_ item: Todo) -> String {
        if item.rule == .weekly, let day = item.start {
            return "Repeat every week on " + day.formatted(.dateTime.weekday(.wide))
        }
        return "Repeat " + item.rule.rawValue.lowercased()
    }

    private func nextDates(_ item: Todo) -> String {
        let dates = item.upcomingOccurrences(after: planner.today, count: 3).map {
            $0.start.formatted(.dateTime.month(.abbreviated).day())
        }
        return dates.isEmpty ? "" : "– " + dates.joined(separator: ", ") + ", …"
    }

    private var header: some View {
        let single = found.count == 1 && filter == nil ? found.first : nil
        let repeating: Todo? = single?.rule == .never ? nil : single
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                if let project {
                    if repeating != nil {
                        Image(systemName: "repeat.circle.fill").font(.system(size: 25)).foregroundStyle(ThingsColor.blue)
                    } else {
                        ProjectDisc(id: project.id, size: 23, color: ThingsColor.blue)
                    }
                } else {
                    ListIcon(list: list, size: 25)
                }
                Text(planner.book.title(list))
                    .font(.system(size: 26, weight: .bold))
                    .tracking(-0.55)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("things.listTitle")
                if project != nil {
                    Button { sheet = .edit(list) } label: { Image(systemName: "ellipsis").foregroundStyle(.secondary) }
                        .accessibilityLabel("Edit Project").buttonStyle(.plain)
                }
            }
            if let project, project.start != nil {
                Button { sheet = .projectSchedule(project) } label: {
                    let bucket = project.placement(at: planner.today)
                    Label(project.startLabel, systemImage: bucket.glyph)
                        .foregroundStyle(bucket.tint)
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(bucket.tint.opacity(0.11), in: Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("project.start")
            }
            if project != nil, let recurring = repeating {
                Divider()
                if !recurring.tags.isEmpty {
                    Button {
                        closeExpanded()
                        sheet = .tags([recurring.id])
                    } label: {
                        Text(recurring.tags.joined(separator: " • "))
                            .font(.body).foregroundStyle(ThingsColor.tag)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(ThingsColor.tag.opacity(0.14), in: Capsule())
                            .frame(minHeight: 34).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Edit tags on " + recurring.title)
                    .accessibilityIdentifier("project.seriesTags")
                    Divider()
                }
                Button {
                    closeExpanded()
                    sheet = .series(recurring.id)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Image(systemName: "repeat.circle.fill").foregroundStyle(ThingsColor.blue)
                        let frequency = repeatDescription(recurring)
                        let dates = Text(nextDates(recurring)).foregroundColor(.secondary)
                        Text("\(frequency) \(dates)")
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.body)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(repeatDescription(recurring) + " " + nextDates(recurring))
                .accessibilityHint("Inspect or change the upcoming dates")
                .accessibilityIdentifier("project.series")
                Divider()
                if let project, project.notes.isEmpty {
                    Button("Notes") { sheet = .edit(list) }.buttonStyle(.plain).foregroundStyle(.tertiary)
                        .padding(.bottom, 19)
                }
            }
            if let project, !project.notes.isEmpty {
                Text(project.notes).font(.body).lineSpacing(1).textSelection(.enabled)
                    .padding(.bottom, 14)
            }
            if let filter {
                Button { self.filter = nil } label: {
                    Label(filter, systemImage: "xmark.circle.fill")
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .foregroundStyle(ThingsColor.tag).background(ThingsColor.tag.opacity(0.14), in: Capsule())
                }.buttonStyle(.plain)
            }
            if list == .smart(.today), let events = planner.agenda[planner.today], !events.isEmpty {
                Agenda(events: events)
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(ThingsColor.surface, in: RoundedRectangle(cornerRadius: 13))
                    .padding(.bottom, 15)
            }
        }
        .padding(.top, project == nil ? 28 : 11).padding(.bottom, 20)
    }

    private var scheduledProjects: [Project] {
        guard filter == nil, case .smart(let bucket) = list else { return [] }
        switch bucket {
        case .someday, .today:
            return planner.book.projects.filter { $0.placement(at: planner.today) == bucket }
        case .tomorrow:
            return planner.book.projectDates(now: planner.today)[planner.tomorrow()] ?? []
        default: return []
        }
    }

    @ViewBuilder private func scheduledRows(_ projects: [Project]) -> some View {
        ForEach(projects) { project in
            ListButton(list: .project(project.id))
                .swipeActions(edge: .leading) {
                    Button("When", systemImage: "calendar") { sheet = .projectSchedule(project) }.tint(.orange)
                }
                .taskRowInsets()
        }
    }

    @ViewBuilder private var contents: some View {
        scheduledRows(scheduledProjects)
        if let area {
            ForEach(planner.book.projects.filter { $0.area == area }) { item in
                ListButton(list: .project(item.id)).taskRowInsets()
            }
        }
        if list == .smart(.upcoming) {
            let scheduled = planner.book.projectDates(now: planner.today)
            ForEach(planner.book.timeline(now: planner.today), id: \.day) { day, entries in
                timelineHeader(day)
                if filter == nil { scheduledRows(scheduled[day] ?? []) }
                let results = entries.filter { todo in filter.map { todo.tags.contains($0) } ?? true }
                taskRows(results, day: day)
            }
        } else if list == .smart(.today) {
            taskRows(tasks.filter { !$0.evening })
            let evening = tasks.filter(\.evening)
            if !evening.isEmpty {
                sectionTitle("This Evening", icon: "moon.fill")
                taskRows(evening)
            }
        } else if let project {
            taskRows(tasks.filter { $0.heading == nil })
            ForEach(project.headings) { heading in
                ProjectHeadingRow(project: project, heading: heading, sheet: $sheet,
                                  completed: $revealedCompleted, finishEditing: closeExpanded)
                    .background(lifted.flatMap { dropHeading(at: $0.location) } == heading.id
                                ? ThingsColor.blue.opacity(0.15) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 10))
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { headingFrames[heading.id] = $0 }
                    .onDisappear { headingFrames[heading.id] = nil }
                    .taskRowInsets()
                if heading.collapsed != true {
                    taskRows(tasks.filter { $0.heading == heading.id })
                    if revealedCompleted.contains(heading.id) {
                        let logged = planner.book.items(.smart(.logbook)).filter { item in
                            item.project == project.id && item.heading == heading.id &&
                            (filter.map { item.tags.contains($0) } ?? true)
                        }
                        taskRows(logged)
                    }
                }
            }
        } else if list == .smart(.anytime) || list == .smart(.someday) {
            taskRows(tasks.filter { $0.area == nil && $0.project == nil })
            ForEach(planner.book.projects) { project in
                let group = tasks.filter { $0.project == project.id }
                if !group.isEmpty {
                    sectionTitle(project.title, destination: .project(project.id))
                    taskRows(group)
                }
            }
            ForEach(planner.book.areas) { area in
                let group = tasks.filter { $0.area == area.id }
                if !group.isEmpty {
                    sectionTitle(area.title, destination: .area(area.id))
                    taskRows(group)
                }
            }
        } else if list == .smart(.logbook) {
            let groups = Dictionary(grouping: tasks) { Calendar.current.startOfDay(for: $0.completed ?? planner.today) }
            ForEach(groups.keys.sorted(by: >), id: \.self) { date in
                sectionTitle(date.formatted(.dateTime.weekday(.wide).day().month()))
                taskRows(groups[date] ?? [])
            }
        } else {
            taskRows(tasks)
        }
        if tasks.isEmpty && scheduledProjects.isEmpty && list != .smart(.upcoming) && project?.headings.isEmpty != false && area == nil {
            VStack(spacing: 13) {
                ListIcon(list: list, size: 54).opacity(0.45)
                Text(filter == nil ? "No To-Dos" : "No Matching To-Dos")
                    .font(.title3.weight(.medium)).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity).padding(.top, 104).taskRowInsets()
        }
    }

    private func timelineHeader(_ day: Date) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Button {
                sheet = .editor(planner.newTask(in: list, day: day), nil)
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    Divider()
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text(day.formatted(.dateTime.day())).font(.system(size: 32, weight: .bold))
                        Text(day == planner.tomorrow() ? "Tomorrow" : day.formatted(.dateTime.weekday(.wide)))
                            .font(.headline).foregroundStyle(.secondary)
                        Spacer()
                        Text(day.formatted(.dateTime.month(.abbreviated))).font(.subheadline).foregroundStyle(.tertiary)
                    }
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            if let events = planner.agenda[day] { Agenda(events: events) }
        }
        .padding(.top, 30).padding(.bottom, 9)
        .dropDestination(for: String.self) { values, _ in
            let ids = Set(values.compactMap(UUID.init(uuidString:)))
            guard !ids.isEmpty else { return false }
            planner.update(ids) { $0.plan(day) }
            return true
        }
        .taskRowInsets()
    }

    private func sectionTitle(_ title: String, icon: String? = nil, destination: TaskList? = nil) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                if let icon { Image(systemName: icon).foregroundStyle(.indigo.opacity(0.66)) }
                if let destination { ListIcon(list: destination, size: 17) }
                if let destination {
                    Button { planner.path.append(destination) } label: {
                        HStack(spacing: 5) {
                            Text(title).font(.system(size: 19, weight: .medium))
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("section." + title)
                } else { Text(title).font(.headline) }
            }
            Divider()
        }
        .opacity(expanded == nil ? 1 : 0.55)
        .padding(.top, destination == nil ? 34 : 52).padding(.bottom, 13).taskRowInsets()
    }

    @ViewBuilder private func taskRows(_ items: [Todo], day: Date? = nil) -> some View {
        ForEach(items) { item in
            let place = Placement(id: item.id, day: day)
            if expandedID == item.id && expandedDay == day {
                ExpandedTodo(draft: $expandedDraft, savedTitle: item.title, save: { closeExpanded() }, open: {
                    if let expanded { self.expanded = nil; sheet = .editor(expanded, nil) }
                }, complete: { closeExpanded(); toggle(item) }, panel: { modal in closeExpanded(); sheet = modal })
                    .id(place)
                    .listRowInsets(EdgeInsets()).listRowSeparator(.hidden).listRowBackground(Color.clear)
            } else {
            TaskLine(item: item, list: list, selected: selected.contains(item.id), selecting: !selected.isEmpty,
                     timelineDay: day, open: { open(item, on: day) }, toggle: { toggle(item) })
                .padding(.trailing, canDragHeading(item) ? 44 : 0)
                .background(hover == place ? ThingsColor.blue.opacity(0.14) : .clear,
                            in: RoundedRectangle(cornerRadius: 9))
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { bounds[place] = $0 }
                .onDisappear { bounds[place] = nil }
                .swipeActions(edge: .leading) {
                    if item.active {
                        Button("When", systemImage: "calendar") { sheet = .schedule([item.id], false) }.tint(.orange)
                    } else {
                        Button("Restore", systemImage: "arrow.uturn.backward") { toggle(item) }.tint(.green)
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    if list != .smart(.trash) {
                        Button("Delete", systemImage: "trash", role: .destructive) { trash([item.id]) }
                    }
                    Button("Select", systemImage: "checkmark.circle") { selected.insert(item.id) }.tint(ThingsColor.blue)
                }
                .contextMenu {
                    if item.active {
                        Button("When", systemImage: "calendar") { sheet = .schedule([item.id], false) }
                        if item.rule != .never {
                            Button("Repeating To-Do", systemImage: "repeat") {
                                closeExpanded()
                                sheet = .series(item.id)
                            }
                        }
                        Button("Deadline", systemImage: "flag") { sheet = .schedule([item.id], true) }
                        Button("Tags", systemImage: "tag") { sheet = .tags([item.id]) }
                        Button("Move", systemImage: "folder") { beginMove([item.id]) }
                        if let project, project.headings.contains(where: { $0.id != item.heading }) {
                            Menu("Move to Heading", systemImage: "text.alignleft") {
                                ForEach(project.headings.filter { $0.id != item.heading }) { heading in
                                    Button(heading.title) {
                                        planner.edit { $0.assign([item.id], to: heading.id, in: project.id) }
                                    }
                                }
                            }
                        }
                        Button("Duplicate", systemImage: "doc.on.doc") {
                            var copy = item
                            copy.id = UUID()
                            copy.successor = nil
                            planner.edit { $0.save(copy, before: item.id) }
                        }
                    } else {
                        Button("Restore", systemImage: "arrow.uturn.backward") { toggle(item) }
                    }
                    Button("Select", systemImage: "checkmark.circle") { selected.insert(item.id) }
                }
                .draggable(item.id.uuidString)
                .dropDestination(for: String.self) { values, _ in
                    let ids = Set(values.compactMap(UUID.init(uuidString:)))
                    guard !ids.isEmpty, !ids.contains(item.id) else { return false }
                    planner.edit { book in
                        book.move(ids, before: item.id, heading: item.heading, project: project?.id)
                        for i in book.todos.indices where ids.contains(book.todos[i].id) {
                            if let day { book.todos[i].plan(day) }
                            if list == .smart(.today) { book.todos[i].plan(planner.today, evening: item.evening) }
                        }
                    }
                    return true
                }
                .opacity(expanded == nil ? 1 : 0.32)
                .taskRowInsets()
            }
        }
    }

    private func canDragHeading(_ item: Todo) -> Bool {
        item.active && selected.isEmpty && expandedID == nil &&
        project?.headings.contains(where: { $0.id != item.heading }) == true
    }

    private func dropHeading(at point: CGPoint) -> UUID? {
        if let title = headingFrames.first(where: { $0.value.contains(point) }) { return title.key }
        guard let row = bounds.first(where: { $0.value.contains(point) }) else { return nil }
        return tasks.first(where: { $0.id == row.key.id })?.heading
    }

    // Give the handle its own hit target above the List. A row's long press
    // belongs to its context menu, and its vertical pan scrolls the list.
    private func headingHandles(in project: Project) -> some View {
        GeometryReader { proxy in
            let viewport = proxy.frame(in: .global)
            ForEach(tasks.filter(canDragHeading)) { item in
                if let row = bounds[Placement(id: item.id, day: nil)], viewport.contains(CGPoint(x: row.midX, y: row.midY)) {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(lifted?.id == item.id ? ThingsColor.blue : Color.secondary.opacity(0.55))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                        .gesture(headingDrag(for: item, in: project))
                        .accessibilityElement()
                        .accessibilityLabel("Move " + item.title)
                        .accessibilityHint("Drag to a heading or activate to choose a list")
                        .accessibilityIdentifier("heading.move." + item.title)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { beginMove([item.id]) }
                        .position(x: row.maxX - viewport.minX - 22, y: row.midY - viewport.minY)
                }
            }
            if let lifted, let item = tasks.first(where: { $0.id == lifted.id }) {
                Text(item.title)
                    .lineLimit(1).font(.subheadline.weight(.medium))
                    .padding(.horizontal, 15).padding(.vertical, 9)
                    .background(.regularMaterial, in: Capsule())
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    .frame(width: min(210, viewport.width * 0.65))
                    .position(x: min(viewport.width - 104, max(104, lifted.location.x - viewport.minX)),
                              y: max(24, lifted.location.y - viewport.minY - 45))
                    .accessibilityHidden(true).allowsHitTesting(false)
            }
        }
    }

    private func headingDrag(for item: Todo, in project: Project) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($lifted) { drag, state, _ in
                if hypot(drag.translation.width, drag.translation.height) >= 6 {
                    state = HeadingLift(id: item.id, location: drag.location)
                }
            }
            .onEnded { drag in
                if hypot(drag.translation.width, drag.translation.height) < 6 {
                    beginMove([item.id])
                    return
                }
                guard let target = dropHeading(at: drag.location), target != item.heading else { return }
                withAnimation(.snappy) {
                    _ = planner.edit { $0.assign([item.id], to: target, in: project.id) }
                }
            }
    }

    private func beginMove(_ ids: Set<UUID>) {
        closeExpanded()
        selected = ids
        movement = .move(ids)
    }

    private func closeExpanded() {
        if let expanded { planner.edit { $0.save(expanded) } }
        expanded = nil
    }

    @ViewBuilder private var controls: some View {
        if let expanded {
            HStack(spacing: 35) {
                Button("Move", systemImage: "arrow.right") {
                    beginMove([expanded.id])
                }.accessibilityIdentifier("expanded.move")
                Button { closeExpanded(); trash([expanded.id]) } label: { Image(systemName: "trash") }
                    .accessibilityLabel("Delete")
                Button {
                    self.expanded = nil
                    sheet = .editor(expanded, nil)
                } label: { Image(systemName: "ellipsis") }.accessibilityLabel("More")
            }
            .font(.body.weight(.medium)).foregroundStyle(.white)
            .padding(.horizontal, 21).frame(minWidth: 215, minHeight: 47)
            .background(Color(red: 0.15, green: 0.16, blue: 0.20), in: RoundedRectangle(cornerRadius: 10))
            .padding(.bottom, 5)
        } else if !selected.isEmpty {
            HStack(spacing: 27) {
                if archived {
                    Button("Restore", systemImage: "arrow.uturn.backward") {
                        let ids = selected
                        planner.update(ids) {
                            if $0.deleted != nil { $0.deleted = nil } else { $0.completed = nil }
                        }
                        selected.removeAll()
                    }
                } else {
                    Button("When", systemImage: "calendar") { sheet = .schedule(selected, false) }
                    Button("Move", systemImage: "arrow.right") { beginMove(selected) }
                        .accessibilityIdentifier("things.move")
                }
                if list != .smart(.trash) {
                    Button { trash(selected) } label: { Image(systemName: "trash") }.accessibilityLabel("Delete")
                }
                if !archived {
                    Menu {
                        Button("Tags") { sheet = .tags(selected) }
                        Button("Deadline") { sheet = .schedule(selected, true) }
                        Button("Complete") {
                            planner.edit { book in for id in selected { book.complete(id) } }
                            selected.removeAll()
                        }
                    } label: { Image(systemName: "ellipsis") }.accessibilityLabel("More Actions")
                }
            }
            .font(.body.weight(.medium)).foregroundStyle(.white)
            .padding(.horizontal, 18).frame(maxWidth: 342, minHeight: 48)
            .background(Color(red: 0.15, green: 0.16, blue: 0.20), in: RoundedRectangle(cornerRadius: 11))
            .padding(.bottom, 5)
        } else {
            HStack(alignment: .bottom) {
                if dragging {
                    Image(systemName: "tray.and.arrow.down.fill").foregroundStyle(.white)
                        .frame(width: 52, height: 52).background(.secondary, in: Circle())
                        .padding(.leading, 16).padding(.bottom, 12)
                } else if showUndo && planner.canUndo {
                    Button("Undo", systemImage: "arrow.uturn.backward") {
                        planner.undo()
                        showUndo = false
                    }.buttonStyle(.borderedProminent).padding()
                }
                Spacer()
                if !archived {
                    MagicPlus(action: {
                        sheet = .editor(planner.newTask(in: list, heading: project?.headings.last?.id), nil)
                    }, onDrag: { point in
                        dragging = point != nil
                        hover = point.flatMap { p in bounds.first { $0.value.contains(p) }?.key }
                    }, onDrop: { p in
                        let row = tasks.first { $0.id == hover?.id }
                        if p.x < 72 && p.y > 500 { sheet = .editor(Todo(), nil) }
                        else if let project, p.x < 44 { sheet = .heading(project.id, nil) }
                        else {
                            var new = planner.newTask(in: list, heading: row?.heading, day: hover?.day ?? row?.start)
                            if list == .smart(.today) { new.evening = row?.evening ?? false }
                            sheet = .editor(new, hover?.id)
                        }
                    })
                }
            }
        }
    }

    private func open(_ item: Todo, on day: Date? = nil) {
        if !selected.isEmpty {
            if selected.contains(item.id) { selected.remove(item.id) } else { selected.insert(item.id) }
        } else if item.deleted != nil {
            selected.insert(item.id)
        } else if item.active {
            // The same to-do can appear once at its start and again at its
            // deadline. Carry edits across those rows without duplicating it.
            if expandedID != item.id {
                closeExpanded()
                expanded = item
            }
            expandedDay = day
        } else {
            sheet = .editor(item, nil)
        }
    }

    private func toggle(_ item: Todo) {
        if !selected.isEmpty { open(item); return }
        if expandedID == item.id { closeExpanded() }
        withAnimation(.snappy) {
            if item.deleted != nil { planner.update([item.id]) { $0.deleted = nil } }
            else { planner.edit { $0.complete(item.id) } }
            showUndo = true
            lastChange = UUID()
        }
    }

    private func trash(_ ids: Set<UUID>) {
        planner.update(ids) { $0.deleted = Date() }
        selected.removeAll()
        showUndo = true
        lastChange = UUID()
    }
}

private struct Agenda: View {
    var events: [AgendaItem]
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(events) { item in
                HStack(spacing: 5) {
                    if let time = item.time {
                        Text(time, format: .dateTime.hour().minute()).monospacedDigit()
                    } else { Text("•") }
                    Text(item.title).foregroundStyle(.secondary).lineLimit(1)
                }.foregroundStyle(item.color)
            }
        }.font(.system(size: 14))
    }
}

struct TaskLine: View {
    @EnvironmentObject private var planner: Planner
    let item: Todo
    let list: TaskList
    var selected = false
    var selecting = false
    var timelineDay: Date? = nil
    var inQuickFind = false
    var open: () -> Void
    var toggle: () -> Void

    private var completedChecks: Int { item.checks.filter(\.checked).count }
    private var dateRole: TaskDateRole? { timelineDay.flatMap { item.role(on: $0) } }
    private var details: String {
        var values = [String]()
        if let dateRole { values.append(dateRole.rawValue) }
        if !item.checks.isEmpty {
            values.append("\(completedChecks) of \(item.checks.count) checklist items complete")
        }
        return values.joined(separator: ", ")
    }
    private var showParent: Bool {
        switch list {
        case .smart(.today), .smart(.tomorrow), .smart(.upcoming), .smart(.deadlines), .smart(.logbook), .tag:
            return item.project != nil || item.area != nil
        default: return false
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 0) {
            Button(action: toggle) {
                Image(systemName: item.deleted != nil ? "arrow.uturn.backward" : item.completed != nil ? "checkmark.square.fill" : "square")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(item.completed == nil ? Color.secondary.opacity(0.55) : ThingsColor.blue)
                    .frame(width: 29, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier((inQuickFind ? "find.check." : "check.") + item.title)
            .accessibilityLabel((item.active ? "Complete " : "Restore ") + item.title)
            Button(action: open) {
                HStack(spacing: 4) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 4) {
                            if item.today(planner.today) && list != .smart(.today) {
                                Image(systemName: item.evening ? "moon.fill" : "star.fill")
                                    .foregroundStyle(item.evening ? Color.indigo.opacity(0.6) : ThingsColor.star)
                            }
                            if list == .smart(.upcoming), let start = item.start, item.rule != .never, start > planner.today {
                                Image(systemName: "repeat.circle.fill").foregroundStyle(ThingsColor.blue)
                            }
                            if item.start != nil && (list == planner.book.parent(of: item)) && !item.today(planner.today) {
                                if let start = item.start {
                                    Text(start, format: .dateTime.day().month(.abbreviated)).foregroundStyle(.secondary)
                                }
                            }
                            Text(item.title).font(.system(size: 18)).lineLimit(2)
                                .foregroundStyle(item.completed == nil ? Color.primary : Color.secondary)
                                .layoutPriority(1)
                            if !item.notes.isEmpty { Image(systemName: "doc").foregroundStyle(.tertiary) }
                            if !item.checks.isEmpty {
                                HStack(spacing: 2) {
                                    Image(systemName: "checklist")
                                    if completedChecks > 0 {
                                        Text("\(completedChecks)/\(item.checks.count)").monospacedDigit()
                                    }
                                }
                                .foregroundStyle(.secondary).fixedSize()
                            }
                            if !item.tags.isEmpty { Image(systemName: "tag").foregroundStyle(.tertiary) }
                            if item.reminder != nil { Image(systemName: "bell").foregroundStyle(.tertiary) }
                        }.font(.caption2)
                        if showParent {
                            Text(planner.book.title(planner.book.parent(of: item)))
                                .font(.system(size: 14)).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    if let due = item.deadline {
                        let isDeadline = dateRole == .deadline || dateRole == .both
                        let label = isDeadline ? "Deadline" : Calendar.current.isDateInToday(due)
                            ? "today" : due.formatted(.dateTime.day().month(.abbreviated))
                        HStack(spacing: 3) {
                            Image(systemName: "flag.fill")
                            Text(label)
                        }.font(.caption2.weight(.medium)).foregroundStyle(ThingsColor.flag)
                    }
                    if selecting {
                        Image(systemName: selected ? "circle.inset.filled" : "circle")
                            .font(.system(size: 21, weight: .medium))
                            .foregroundStyle(selected ? ThingsColor.blue : Color.secondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: showParent ? 46 : 44)
                .contentShape(Rectangle())
            }
            .accessibilityValue(details)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier((inQuickFind ? "find.task." : "task.") + item.title)
        }
        .buttonStyle(.plain)
        .background {
            if selected {
                RoundedRectangle(cornerRadius: 7).fill(ThingsColor.blue.opacity(0.20))
                    .padding(.horizontal, -10)
            }
        }
    }
}
