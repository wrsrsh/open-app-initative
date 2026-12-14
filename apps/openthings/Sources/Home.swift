import SwiftUI

struct PlannerRoot: View {
    @EnvironmentObject private var planner: Planner

    var body: some View {
        NavigationStack(path: $planner.path) {
            Group {
                if planner.onboarding { IntroTour() } else { ThingsHome() }
            }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: TaskList.self) { list in
                    TaskPage(list: list)
                        .id(list)
                        .navigationBarTitleDisplayMode(.inline)
                }
        }
    }
}

struct ProjectDisc: View {
    @EnvironmentObject private var planner: Planner
    var id: UUID
    var size: CGFloat = 21
    var color = Color.secondary

    var body: some View {
        let progress = planner.book.progress(in: id)
        let fraction = CGFloat(progress.fraction)
        ZStack {
            Circle().stroke(color, lineWidth: size / 13)
            Circle().trim(from: 0, to: fraction).stroke(color, lineWidth: size * 0.20)
                .padding(size * 0.20).rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(progress.summary)
        .accessibilityIdentifier("project.progress." + planner.book.title(.project(id)))
    }
}

struct ListIcon: View {
    let list: TaskList
    var size: CGFloat = 21
    var body: some View {
        Group {
            switch list {
            case .smart(let bucket):
                BucketGlyph(bucket: bucket, size: size)
            case .area:
                Image(systemName: "shippingbox").foregroundStyle(.secondary)
            case .project(let id): ProjectDisc(id: id, size: size * 0.88)
            case .tag:
                Image(systemName: "tag").foregroundStyle(ThingsColor.tag)
            }
        }
        .font(.system(size: size, weight: .medium))
        .frame(width: size + 4, height: size + 4)
    }
}

private struct BucketGlyph: View {
    let bucket: Bucket
    let size: CGFloat

    var body: some View {
        Group {
            switch bucket {
            case .inbox:
                RoundedRectangle(cornerRadius: size * 0.18)
                    .fill(bucket.tint.gradient)
                    .overlay {
                        Image(systemName: "tray.fill")
                            .font(.system(size: size * 0.61, weight: .semibold))
                            .foregroundStyle(.white)
                    }
            case .anytime:
                ZStack {
                    ForEach(0..<3, id: \.self) { level in
                        Image(systemName: "diamond.fill")
                            .resizable()
                            .frame(width: size, height: size * 0.56)
                            .foregroundStyle(bucket.tint.opacity(0.74 + Double(level) * 0.13))
                            .offset(y: size * CGFloat(1 - level) * 0.205)
                    }
                }
            case .logbook:
                RoundedRectangle(cornerRadius: size * 0.12)
                    .fill(bucket.tint.gradient)
                    .overlay(alignment: .leading) {
                        Rectangle().fill(.black.opacity(0.12)).frame(width: size * 0.10)
                            .padding(.leading, size * 0.09)
                    }
                    .overlay {
                        Image(systemName: "checkmark")
                            .font(.system(size: size * 0.51, weight: .bold))
                            .foregroundStyle(.white).offset(x: size * 0.065)
                    }
                    .frame(width: size * 0.80)
            default:
                Image(systemName: bucket.glyph).foregroundStyle(bucket.tint)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct ListButton: View {
    @EnvironmentObject private var planner: Planner
    let list: TaskList
    var inQuickFind = false
    var action: (() -> Void)?

    // Quick Find can sit above another copy of the same list. Distinguish
    // the active destination from the home row and from a same-named tag.
    private var identifier: String {
        let name = planner.book.title(list)
        guard inQuickFind else { return "list." + name }
        switch list {
        case .smart: return "find.list." + name
        case .tag: return "find.tag." + name
        case .project: return "find.project." + name
        case .area: return "find.area." + name
        }
    }

    var body: some View {
        Button {
            if let action { action() } else { planner.path.append(list) }
        } label: {
            HStack(spacing: 8) {
                ListIcon(list: list)
                Text(planner.book.title(list))
                    .font(.system(size: 19, weight: weight))
                    .lineLimit(1)
                Spacer()
                if list == .smart(.today) || list == .smart(.inbox) {
                    let tasks = planner.book.items(list, now: planner.today)
                    if list == .smart(.today) {
                        let urgent = tasks.filter { $0.due(on: planner.today) }.count
                        if urgent > 0 {
                            Text(String(urgent)).font(.subheadline.bold()).foregroundStyle(.white)
                                .frame(minWidth: 29, minHeight: 23)
                                .background(ThingsColor.flag, in: Capsule())
                        }
                    }
                    if !tasks.isEmpty {
                        Text(String(tasks.count)).foregroundStyle(.secondary).monospacedDigit()
                            .contentTransition(.numericText())
                    }
                }
            }.frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private var weight: Font.Weight {
        if case .smart = list { return .semibold }
        return .regular
    }
}

enum PlannerSheet: Identifiable {
    case editor(Todo, UUID?)
    case quickFind, settings, newList, newProject(UUID?), newArea
    case edit(TaskList), heading(UUID, Heading?), projectSchedule(Project)
    case schedule(Set<UUID>, Bool), tags(Set<UUID>), move(Set<UUID>)
    case series(UUID)
    var id: String {
        switch self {
        case .editor(let item, _): "task" + item.id.uuidString
        case .quickFind: "find"
        case .settings: "settings"
        case .newList: "new"
        case .newProject: "project"
        case .newArea: "area"
        case .edit: "edit"
        case .heading: "heading"
        case .projectSchedule: "start-project"
        case .series(let id): "series-" + id.uuidString
        case .schedule(_, let deadline): deadline ? "deadline" : "schedule"
        case .tags: "tags"
        case .move: "move"
        }
    }
}

struct PlannerModal: View {
    @EnvironmentObject private var planner: Planner
    @Binding var sheet: PlannerSheet?
    var content: PlannerSheet

    @ViewBuilder var body: some View {
        switch content {
        case .editor(let todo, let before):
            TodoEditor(draft: todo, before: before)
        case .quickFind:
            QuickFind(sheet: $sheet)
        case .settings:
            PlannerSettings()
        case .newList:
            VStack(spacing: 16) {
                Text("Create New").font(.headline).foregroundStyle(.secondary)
                Button { sheet = .editor(Todo(), nil) } label: { Label("To-Do", systemImage: "square") }
                    .accessibilityIdentifier("create.todo")
                Button { sheet = .newProject(nil) } label: { Label("Project", systemImage: "circle") }
                    .accessibilityIdentifier("create.project")
                Button { sheet = .newArea } label: { Label("Area", systemImage: "shippingbox") }
                    .accessibilityIdentifier("create.area")
            }.font(.title3).padding().presentationDetents([.height(240)])
        case .projectSchedule(let project):
            ProjectSchedule(project: project)
        case .newArea, .newProject, .heading, .edit:
            ListEditor(action: content, book: planner.book)
        case .series(let id):
            SeriesPreview(id: id) { sheet = .schedule([id], false) }
        case .schedule(let ids, let deadline):
            let source = planner.book.todos.first { ids.contains($0.id) } ?? Todo()
            DatePanel(todo: source, deadline: deadline) { value in
                planner.update(ids) { todo in
                    if deadline {
                        todo.deadline = value.deadline
                        if value.deadline != nil { todo.inbox = false }
                    } else {
                        todo.plan(value.start, evening: value.evening, someday: value.someday)
                        todo.rule = value.rule
                        todo.reminder = value.reminder
                    }
                }
            }
        case .tags(let ids):
            TagPanel(selected: planner.book.sharedTags(in: ids)) { tags in
                planner.edit { $0.setTags(tags, for: ids) }
            }
        case .move(let ids):
            MovePanel(selection: planner.book.todos.filter { ids.contains($0.id) }) { list, heading in
                if case .project(let project) = list, let heading {
                    planner.edit { $0.assign(ids, to: heading, in: project) }
                } else {
                    planner.update(ids) { $0.file(in: list) }
                }
            }
        }
    }
}

struct MagicPlus: View {
    var menu = false
    var action: () -> Void
    var onDrag: ((CGPoint?) -> Void)?
    var onDrop: ((CGPoint) -> Void)?
    @GestureState private var offset = CGSize.zero

    var body: some View {
        Button(action: action) {
            HStack(spacing: 1) {
                Image(systemName: "plus").font(.system(size: 29, weight: .light))
                if menu { Image(systemName: "chevron.down").font(.system(size: 11, weight: .medium)) }
            }
            .frame(width: menu ? 58 : 56, height: 56)
            .foregroundStyle(.white)
            .background(ThingsColor.blue.gradient, in: Circle())
            .shadow(color: ThingsColor.blue.opacity(0.26), radius: 12, y: 5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(menu ? "Create New" : "New To-Do")
        .accessibilityIdentifier("things.plus")
        .scaleEffect(offset == .zero ? 1 : 1.26)
        .offset(offset)
        .simultaneousGesture(
            DragGesture(minimumDistance: 8, coordinateSpace: .global)
                .updating($offset) { drag, state, _ in state = drag.translation }
                .onChanged { onDrag?($0.location) }
                .onEnded { drag in onDrop?(drag.location); onDrag?(nil) }
        )
        .padding(.trailing, 17)
        .padding(.bottom, 12)
    }
}

private struct ThingsHome: View {
    @EnvironmentObject var planner: Planner
    @State private var sheet: PlannerSheet?
    @State private var areaBounds: [UUID: CGRect] = [:]
    @State private var highlightedArea: UUID?

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                Button { sheet = .quickFind } label: {
                    Label("Quick Find", systemImage: "magnifyingglass")
                        .font(.system(size: 17)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("things.quickFind")
                .padding(.horizontal, -6).padding(.bottom, 24).offset(y: -4)
                ForEach(Bucket.primary) { bucket in
                    ListButton(list: .smart(bucket))
                        .padding(.bottom, bucket == .inbox || bucket == .someday ? 14 : 2)
                }
                group(nil)
                ForEach(planner.book.areas) { area in
                    VStack(spacing: 0) {
                        Divider().padding(.top, 20).padding(.bottom, 15)
                        HStack {
                            ListButton(list: .area(area.id))
                            Button {
                                withAnimation(.snappy) {
                                    _ = planner.edit { book in
                                        guard let i = book.areas.firstIndex(where: { $0.id == area.id }) else { return }
                                        book.areas[i].collapsed.toggle()
                                    }
                                }
                            } label: {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 13, weight: .medium))
                                    .rotationEffect(.degrees(area.collapsed ? 0 : 180))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 38, height: 44)
                            }.accessibilityLabel(area.collapsed ? "Expand \(area.title)" : "Collapse \(area.title)")
                        }
                        if !area.collapsed { group(area.id) }
                    }
                    .background(highlightedArea == area.id ? ThingsColor.blue.opacity(0.12) : .clear,
                                in: RoundedRectangle(cornerRadius: 10))
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { areaBounds[area.id] = $0 }
                }
                if !planner.book.areas.isEmpty {
                    Divider().padding(.vertical, 18)
                    Button { sheet = .newList } label: { Label("New List", systemImage: "plus") }
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 25).padding(.bottom, 106)
        }
        .background(ThingsColor.page.ignoresSafeArea())
        .refreshable { sheet = .quickFind }
        .overlay(alignment: .bottom) {
            Button { sheet = .settings } label: { Label("Settings", systemImage: "gearshape") }
                .buttonStyle(.plain)
                .accessibilityIdentifier("things.settings").foregroundStyle(.secondary).font(.callout)
                .padding(.horizontal, 11).padding(.vertical, 8)
                .background(.regularMaterial, in: Capsule())
                .padding(.bottom, 15)
        }
        .overlay(alignment: .bottomTrailing) {
            MagicPlus(menu: true, action: { sheet = .newList }, onDrag: { point in
                highlightedArea = point.flatMap { p in areaBounds.first { $0.value.contains(p) }?.key }
            }, onDrop: { _ in
                if let highlightedArea { sheet = .newProject(highlightedArea) }
                else { sheet = .editor(Todo(), nil) }
            })
        }
        .sheet(item: $sheet) { PlannerModal(sheet: $sheet, content: $0) }
    }

    @ViewBuilder private func group(_ area: UUID?) -> some View {
        let items = planner.book.projects.filter { $0.area == area }
        if !items.isEmpty && area == nil { Divider().padding(.vertical, 15) }
        ProjectGroup(area: area) { project in
            ListButton(list: .project(project.id))
                .contextMenu {
                    Button("When", systemImage: "calendar") { sheet = .projectSchedule(project) }
                    Button("Edit Project", systemImage: "pencil") { sheet = .edit(.project(project.id)) }
                    Button("New To-Do", systemImage: "plus") {
                        sheet = .editor(planner.newTask(in: .project(project.id)), nil)
                    }
                }
        }
    }
}

private struct PlannerSettings: View {
    @EnvironmentObject var planner: Planner
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Appearance", selection: $planner.appearance) {
                        ForEach(Appearance.allCases) { value in Text(value.rawValue).tag(value) }
                    }.pickerStyle(.menu).accessibilityIdentifier("things.appearance")
                    Toggle("Calendar Events", isOn: Binding(
                        get: { planner.calendarEnabled }, set: { show in Task { await planner.showCalendar(show) } }
                    )).accessibilityIdentifier("things.calendar")
                    if let message = planner.calendarNotice {
                        Text(message).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("calendar.denied")
                        if planner.sampleCalendarDenied {
                            Button("Use Example Calendar", systemImage: "calendar") { planner.useSampleEvents() }
                                .accessibilityIdentifier("calendar.example")
                        }
                    }
                } header: { Text("General") } footer: {
                    Text("Display events for the next seven days in Today and Upcoming.")
                }
                Section {
                    Toggle("Today Widget", isOn: $planner.widgetEnabled)
                        .accessibilityIdentifier("things.shareWidget")
                    if planner.widgetEnabled {
                        HStack {
                            Spacer()
                            ThingsTodayFace(summary: planner.book.widgetData(from: planner.today).days.first,
                                            small: true) { route in
                                dismiss()
                                Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(450))
                                    planner.follow(route)
                                }
                            }
                            .padding(14).frame(width: 170, height: 170)
                            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 22))
                            .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                            Spacer()
                        }.padding(.vertical, 11)
                    }
                } footer: {
                    Text("Share only the titles and IDs shown in the widget, task counts, and evening and deadline indicators. Tap a task in the preview to open it.")
                }
                Section {
                    Button("Replay Introduction", systemImage: "play.circle") {
                        dismiss()
                        planner.replayTour()
                    }.accessibilityIdentifier("things.tour")
                }
                Section("Lists") {
                    ForEach([Bucket.tomorrow, .deadlines, .trash]) { bucket in
                        ListButton(list: .smart(bucket)) { dismiss(); planner.path.append(.smart(bucket)) }
                    }
                }
                Section("Tags") {
                    ForEach(planner.book.tags, id: \.self) { tag in
                        ListButton(list: .tag(tag)) { dismiss(); planner.path.append(.tag(tag)) }
                    }
                    .onDelete { indices in
                        let tags = indices.map { planner.book.tags[$0] }
                        planner.edit { book in for tag in tags { book.removeContainer(.tag(tag)) } }
                    }
                }
                if planner.book.todos.isEmpty && planner.book.areas.isEmpty && planner.book.projects.isEmpty {
                    Button("Add Example Projects") { planner.edit { $0 = .sample() }; dismiss() }
                }
                Section {
                    Button("Undo") { planner.undo() }.disabled(!planner.canUndo)
                    Button("Redo") { planner.redo() }.disabled(!planner.canRedo)
                } footer: { Text("OpenThings saves your to-dos on this device.") }
            }.navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
        }
    }
}
