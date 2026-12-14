import SwiftUI
import WidgetKit
@preconcurrency import EventKit
@preconcurrency import UserNotifications

@main
struct OpenThingsApp: App {
    @StateObject private var planner = Planner()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            PlannerRoot()
                .environmentObject(planner)
                .tint(ThingsColor.blue)
                .preferredColorScheme(planner.appearance.scheme)
                .onAppear { planner.refresh() }
                .onOpenURL { url in
                    if let route = ThingsWidgetData.Route(url: url) { planner.follow(route) }
                }
                .sheet(item: $planner.linkedTask) { item in
                    TodoEditor(draft: item).environmentObject(planner)
                }
                .onChange(of: phase) { _, phase in
                    if phase == .active { planner.refresh() }
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in planner.refresh() }
                .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in planner.reloadAgenda() }
                .alert("OpenThings", isPresented: Binding(
                    get: { planner.error != nil }, set: { if !$0 { planner.error = nil } }
                )) { Button("OK", role: .cancel) {} } message: { Text(planner.error ?? "") }
        }
    }
}

enum ThingsColor {
    static let blue = Color(red: 0.26, green: 0.55, blue: 0.99)
    static let flag = Color(red: 0.98, green: 0.22, blue: 0.40)
    static let star = Color(red: 1, green: 0.79, blue: 0.01)
    static let line = Color(uiColor: .separator).opacity(0.52)
    static let muted = Color(uiColor: .secondaryLabel)
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let page = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.118, green: 0.133, blue: 0.169, alpha: 1) : .white
    })
    static let tag = Color(red: 0.10, green: 0.54, blue: 0.40)
}

extension Bucket {
    var glyph: String {
        switch self {
        case .inbox: "tray.fill"
        case .today: "star.fill"
        case .upcoming, .tomorrow: "calendar"
        case .anytime: "square.3.layers.3d"
        case .someday: "archivebox.fill"
        case .logbook: "book.closed.fill"
        case .deadlines: "flag.fill"
        case .trash: "trash"
        }
    }
    var tint: Color {
        switch self {
        case .inbox: Color(red: 0.08, green: 0.68, blue: 0.97)
        case .today: ThingsColor.star
        case .upcoming, .tomorrow, .deadlines: ThingsColor.flag
        case .anytime: Color(red: 0.19, green: 0.68, blue: 0.63)
        case .someday: Color(red: 0.77, green: 0.67, blue: 0.40)
        case .logbook: Color(red: 0.34, green: 0.77, blue: 0.35)
        case .trash: .secondary
        }
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system = "System", light = "Light", dark = "Dark"
    var id: String { rawValue }
    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct AgendaItem: Identifiable {
    let id = UUID()
    var time: Date?
    var title: String
    var color: Color
}

@MainActor
final class Planner: ObservableObject {
    @Published private(set) var book = TaskBook()
    @Published var onboarding = false
    @Published private(set) var replayingTour = false
    @Published private(set) var today = Calendar.current.startOfDay(for: Date())
    @Published private(set) var agenda: [Date: [AgendaItem]] = [:]
    @Published private(set) var calendarEnabled = false
    @Published private(set) var calendarNotice: String?
    @Published private(set) var sampleCalendarDenied = false
    @Published var appearance = Appearance.system {
        didSet { if !sample { UserDefaults.standard.set(appearance.rawValue, forKey: "appearance") } }
    }
    @Published var path: [TaskList] = []
    @Published var error: String?
    @Published var linkedTask: Todo?
    @Published private(set) var copiedTaskLink: URL?
    @Published var widgetEnabled = false {
        didSet {
            guard !sample else { return }
            UserDefaults.standard.set(widgetEnabled, forKey: "shareTodayWidget")
            syncWidget()
        }
    }
    @Published private var undoStack: [TaskBook] = []
    @Published private var redoStack: [TaskBook] = []
    private let events = EKEventStore()
    private var disk: PlannerDisk?
    private let sample: Bool
    private var reminders: Task<Void, Never>?
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    init() {
        let args = ProcessInfo.processInfo.arguments
        let id = args.firstIndex(of: "--sample-library").flatMap { i in
            args.indices.contains(i + 1) ? UUID(uuidString: args[i + 1]) : nil
        }
        sample = id != nil
        let tour = sample ? args.contains("--tour") : !UserDefaults.standard.bool(forKey: "introFinished")
        onboarding = tour
        if sample && args.contains("--dark") { appearance = .dark }
        if !sample {
            widgetEnabled = UserDefaults.standard.bool(forKey: "shareTodayWidget")
            appearance = Appearance(rawValue: UserDefaults.standard.string(forKey: "appearance") ?? "") ?? .system
        }
        let practice = sample && args.contains("--practice")
        sampleCalendarDenied = sample && args.contains("--calendar-denied")
        calendarEnabled = sample ? !practice && !tour && !sampleCalendarDenied : UserDefaults.standard.bool(forKey: "calendarEvents")
        do {
            let file = try PlannerDisk.library(sampleID: id)
            book = try file.read(default: id == nil || tour ? TaskBook() : (practice ? .practice() : .sample()))
            disk = file
        } catch {
            self.error = "The library couldn’t be opened. Your existing file has been preserved.\n" + error.localizedDescription
        }
    }

    func replayTour() {
        path = []
        replayingTour = true
        onboarding = true
    }

    func finishTour(keepTutorial: Bool) {
        if keepTutorial && !edit({ $0.addTutorial() }) { return }
        if !sample { UserDefaults.standard.set(true, forKey: "introFinished") }
        replayingTour = false
        onboarding = false
    }

    func refresh() {
        today = Calendar.current.startOfDay(for: Date())
        reloadAgenda()
        syncWidget()
        syncReminders()
    }

    func tomorrow(_ offset: Int = 1) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: today) ?? today
    }

    @discardableResult
    func edit(_ change: (inout TaskBook) -> Void) -> Bool {
        var modified = book
        change(&modified)
        guard modified != book else { return true }
        let old = book
        guard persist(modified) else { return false }
        undoStack.append(old)
        if undoStack.count > 35 { undoStack.removeFirst() }
        redoStack.removeAll()
        return true
    }

    private func persist(_ changed: TaskBook) -> Bool {
        guard let disk else { error = "This library is unavailable. No changes were saved."; return false }
        do {
            try disk.write(changed)
            book = changed
            syncWidget()
            syncReminders()
            return true
        } catch {
            self.error = "Changes could not be saved.\n" + error.localizedDescription
            return false
        }
    }

    func undo() {
        let old = book
        guard let restored = undoStack.last, persist(restored) else { return }
        undoStack.removeLast()
        redoStack.append(old)
    }

    func redo() {
        let old = book
        guard let restored = redoStack.last, persist(restored) else { return }
        redoStack.removeLast()
        undoStack.append(old)
    }

    func newTask(in list: TaskList, heading: UUID? = nil, day: Date? = nil) -> Todo {
        var todo = Todo()
        switch list {
        case .smart(.today): todo.plan(today)
        case .smart(.upcoming), .smart(.tomorrow): todo.plan(day ?? tomorrow())
        case .smart(.anytime): todo.plan()
        case .smart(.someday): todo.plan(someday: true)
        case .smart(.deadlines): todo.plan(); todo.deadline = today
        case .area, .project: todo.file(in: list, under: heading)
        case .tag(let tag): todo.tags = [tag]; todo.plan()
        default: break
        }
        return todo
    }

    func update(_ ids: Set<UUID>, _ change: (inout Todo) -> Void) {
        edit { book in
            for i in book.todos.indices where ids.contains(book.todos[i].id) { change(&book.todos[i]) }
        }
    }

    func showCalendar(_ show: Bool) async {
        calendarNotice = nil
        if show && sampleCalendarDenied {
            calendarNotice = "Calendar access is off. Tasks and reminders still work."
            return
        }
        if show && !sample {
            do {
                guard try await events.requestFullAccessToEvents() else {
                    calendarNotice = "Allow calendar access in Settings to see your events."
                    return
                }
            } catch { calendarNotice = error.localizedDescription; return }
        }
        calendarEnabled = show
        if !sample { UserDefaults.standard.set(show, forKey: "calendarEvents") }
        reloadAgenda()
    }

    func useSampleEvents() {
        guard sample else { return }
        sampleCalendarDenied = false
        calendarNotice = nil
        calendarEnabled = true
        reloadAgenda()
    }

    func reloadAgenda() {
        agenda = [:]
        guard calendarEnabled else { return }
        if sample {
            let blue = Color(red: 0.19, green: 0.59, blue: 0.89)
            let green = Color(red: 0.40, green: 0.71, blue: 0.27)
            func event(_ title: String, _ hour: Int, _ minute: Int, color: Color, day: Int = 0) -> AgendaItem {
                let date = Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: tomorrow(day))
                return .init(time: date, title: title, color: color)
            }
            agenda[today] = [.init(time: nil, title: "Ben’s birthday", color: blue),
                             event("Hit the gym with Lucas", 7, 0, color: blue),
                             event("Coffee with Emma", 8, 30, color: blue),
                             event("Team meeting", 11, 0, color: green),
                             event("Budget review", 15, 30, color: green)]
            agenda[tomorrow()] = [event("Interview Michael", 10, 0, color: green, day: 1),
                                  event("Benefits presentation", 13, 0, color: green, day: 1)]
            agenda[tomorrow(2)] = [event("Monthly conference call", 13, 0, color: green, day: 2),
                                   event("Eye doctor", 17, 30, color: blue, day: 2),
                                   event("Call mom & dad", 20, 0, color: blue, day: 2)]
        } else if EKEventStore.authorizationStatus(for: .event) == .fullAccess {
            let predicate = events.predicateForEvents(withStart: today, end: tomorrow(8), calendars: nil)
            for event in events.events(matching: predicate).sorted(by: { $0.startDate < $1.startDate }) {
                guard let start = event.startDate, let end = event.endDate else { continue }
                let cgColor: CGColor? = event.calendar?.cgColor
                let color = cgColor.map { Color(cgColor: $0) } ?? .blue
                let entry = AgendaItem(time: event.isAllDay ? nil : start, title: event.title ?? "Event", color: color)
                for offset in 0...7 {
                    let date = tomorrow(offset)
                    if start < tomorrow(offset + 1), end > date || start == date { agenda[date, default: []].append(entry) }
                }
            }
        }
    }

    func copyLink(for id: UUID) {
        guard book.linkedTodo(id) != nil else { return }
        let url = ThingsWidgetData.Route.item(id).url
        copiedTaskLink = url
        UIPasteboard.general.url = url
    }

    func follow(_ route: ThingsWidgetData.Route) {
        guard !onboarding else { return }
        switch route {
        case .today:
            linkedTask = nil
            path = [.smart(.today)]
        case .add:
            linkedTask = newTask(in: .smart(.today))
        case .item(let id):
            guard let item = book.linkedTodo(id) else {
                linkedTask = nil
                path = [.smart(.today)]
                error = "This to-do is no longer available. You can restore deleted to-dos from Trash."
                return
            }
            linkedTask = item
        }
    }

    private func syncWidget() {
        guard !sample, disk != nil else { return }
        let data = widgetEnabled ? book.widgetData(from: today) : nil
        if ThingsWidgetData.publish(data) {
            WidgetCenter.shared.reloadTimelines(ofKind: ThingsWidgetData.kind)
        }
    }

    private func syncReminders() {
        guard !sample, disk != nil else { return }
        reminders?.cancel()
        let pending = book.pendingReminders()
        reminders = Task {
            let center = UNUserNotificationCenter.current()
            let old = await center.pendingNotificationRequests()
            guard !Task.isCancelled else { return }
            let stale = old.map(\.identifier).filter { $0.hasPrefix("todo.") }
            center.removePendingNotificationRequests(withIdentifiers: stale)
            guard !pending.isEmpty else { return }
            do {
                guard try await center.requestAuthorization(options: [.alert, .sound]) else {
                    error = "Reminders are saved. Turn on notifications in Settings to receive alerts."
                    return
                }
                for todo in pending.prefix(64) {
                    guard !Task.isCancelled, let when = todo.reminder else { return }
                    let content = UNMutableNotificationContent()
                    content.title = todo.title
                    content.sound = .default
                    let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: when)
                    let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                    try await center.add(UNNotificationRequest(identifier: "todo." + todo.id.uuidString,
                                                                content: content, trigger: trigger))
                }
            } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
        }
    }
}
