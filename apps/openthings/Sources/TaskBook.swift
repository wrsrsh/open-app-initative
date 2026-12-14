import Foundation

enum Bucket: String, CaseIterable, Codable, Identifiable {
    case inbox = "Inbox", today = "Today", upcoming = "Upcoming", anytime = "Anytime"
    case someday = "Someday", logbook = "Logbook", tomorrow = "Tomorrow"
    case deadlines = "Deadlines", trash = "Trash"

    var id: String { rawValue }
    static let primary: [Self] = [.inbox, .today, .upcoming, .anytime, .someday, .logbook]
}

enum TaskList: Hashable {
    case smart(Bucket), area(UUID), project(UUID), tag(String)
}

struct Area: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var collapsed = false
}

struct Heading: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
}

enum ProjectStart: Codable, Equatable {
    case on(Date), someday
}

struct Project: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var notes = ""
    var area: UUID?
    var headings: [Heading] = []
    var start: ProjectStart?
    var isIntro: Bool?

    func placement(at now: Date, calendar: Calendar = .current) -> Bucket {
        switch start {
        case nil: return .anytime
        case .someday: return .someday
        case .on(let day):
            return calendar.compare(day, to: now, toGranularity: .day) == .orderedDescending
                ? .upcoming : .today
        }
    }

    func isLater(at now: Date, calendar: Calendar = .current) -> Bool {
        let location = placement(at: now, calendar: calendar)
        return location == .upcoming || location == .someday
    }
}

struct Check: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String
    var checked = false
}

enum RepeatRule: String, Codable, CaseIterable, Identifiable {
    case never = "Never", daily = "Daily", weekly = "Weekly", monthly = "Monthly", yearly = "Yearly"

    var id: String { rawValue }

    func next(after date: Date, relativeTo now: Date, calendar: Calendar = .current) -> Date? {
        let component: Calendar.Component
        switch self {
        case .never: return nil
        case .daily: component = .day
        case .weekly: component = .weekOfYear
        case .monthly: component = .month
        case .yearly: component = .year
        }
        // Calculate every new occurrence from the original date to preserve month ends.
        let today = calendar.startOfDay(for: now)
        var periods = max(1, calendar.dateComponents([component], from: date, to: today).value(for: component) ?? 1)
        while let result = calendar.date(byAdding: component, value: periods, to: date) {
            if calendar.startOfDay(for: result) > today { return result }
            periods += 1
        }
        return nil
    }
}

struct Todo: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var notes = ""
    var checks: [Check] = []
    var tags: [String] = []
    var project: UUID?
    var area: UUID?
    var heading: UUID?
    var inbox = true
    var someday = false
    var start: Date?
    var evening = false
    var deadline: Date?
    var reminder: Date?
    var rule: RepeatRule = .never {
        didSet { if rule != oldValue { repeatOrigin = nil } }
    }
    // Keep an anchor for month ends and leap-day anniversaries.
    var repeatOrigin: Date?
    var completed: Date?
    var deleted: Date?
    var successor: UUID?

    var active: Bool { completed == nil && deleted == nil }

    mutating func plan(_ day: Date? = nil, evening: Bool = false, someday: Bool = false, calendar: Calendar = .current) {
        let normalized = day.map(calendar.startOfDay(for:))
        if normalized != start { repeatOrigin = nil }
        self.start = normalized
        self.evening = evening && day != nil
        self.someday = someday
        inbox = false
        if let alarm = reminder, let day {
            reminder = calendar.date(bySettingHour: calendar.component(.hour, from: alarm),
                                     minute: calendar.component(.minute, from: alarm), second: 0, of: day)
        } else if day == nil {
            reminder = nil
            rule = .never
        }
    }

    mutating func file(in list: TaskList, under heading: UUID? = nil) {
        area = nil
        project = nil
        self.heading = nil
        inbox = false
        switch list {
        case let .project(id): project = id; self.heading = heading
        case let .area(id): area = id
        case .smart(.inbox):
            plan()
            inbox = true
            deadline = nil
        default: break
        }
    }

    func due(on date: Date, calendar: Calendar = .current) -> Bool {
        guard let deadline else { return false }
        return calendar.compare(deadline, to: date, toGranularity: .day) != .orderedDescending
    }

    func today(_ date: Date, calendar: Calendar = .current) -> Bool {
        guard active && !inbox else { return false }
        if due(on: date, calendar: calendar) { return true }
        guard let start, !someday else { return false }
        return calendar.compare(start, to: date, toGranularity: .day) != .orderedDescending
    }

    func matches(_ list: TaskList, now: Date, calendar: Calendar = .current) -> Bool {
        if list == .smart(.trash) { return deleted != nil }
        if list == .smart(.logbook) { return deleted == nil && completed != nil }
        guard active else { return false }
        let isToday = today(now, calendar: calendar)
        let isFuture = start.map { calendar.compare($0, to: now, toGranularity: .day) == .orderedDescending } ?? false
        switch list {
        case .smart(.inbox): return inbox
        case .smart(.today): return isToday
        case .smart(.someday): return someday && !isToday
        case .smart(.anytime): return !inbox && ((!someday && !isFuture) || isToday)
        case .smart(.upcoming):
            return !inbox && !someday && (isFuture || (deadline != nil && !due(on: now, calendar: calendar)))
        case .smart(.tomorrow):
            guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) else { return false }
            return [start, deadline].compactMap { $0 }.contains { calendar.isDate($0, inSameDayAs: tomorrow) }
        case .smart(.deadlines): return deadline != nil
        case .smart: return false
        case .area(let id): return area == id
        case .project(let id): return project == id
        case .tag(let tag): return tags.contains(tag)
        }
    }

    func copyForNextOccurrence(after now: Date, calendar: Calendar = .current) -> Todo? {
        let anchor = repeatOrigin ?? start ?? now
        let threshold = max(start ?? now, now)
        guard let next = rule.next(after: anchor, relativeTo: threshold, calendar: calendar) else { return nil }
        var copy = self
        copy.id = UUID()
        let delta = calendar.dateComponents([.day], from: calendar.startOfDay(for: start ?? now),
                                             to: calendar.startOfDay(for: next)).day ?? 0
        copy.start = calendar.startOfDay(for: next)
        copy.repeatOrigin = anchor
        copy.inbox = false
        copy.someday = false
        copy.completed = nil
        copy.successor = nil
        copy.deadline = deadline.flatMap { calendar.date(byAdding: .day, value: delta, to: $0) }
        copy.reminder = reminder.flatMap { calendar.date(byAdding: .day, value: delta, to: $0) }
        copy.checks = checks.map { Check(text: $0.text) }
        return copy
    }

    func search(_ query: String, deep: Bool) -> Bool {
        if title.localizedCaseInsensitiveContains(query) { return true }
        return deep && ([notes] + checks.map(\.text)).contains { $0.localizedCaseInsensitiveContains(query) }
    }
}

struct TaskBook: Codable, Equatable {
    var areas: [Area] = []
    var projects: [Project] = []
    var todos: [Todo] = []
    var tags: [String] = ["Errand", "Home", "Office", "Important", "Waiting"]

    func pendingReminders(at now: Date = Date()) -> [Todo] {
        todos.filter { $0.active && ($0.reminder ?? .distantPast) > now }
            .sorted { ($0.reminder ?? .distantFuture) < ($1.reminder ?? .distantFuture) }
    }

    func title(_ list: TaskList) -> String {
        switch list {
        case .smart(let bucket): bucket.rawValue
        case .area(let id): areas.first { $0.id == id }?.title ?? "Area"
        case .project(let id): projects.first { $0.id == id }?.title ?? "Project"
        case .tag(let name): name
        }
    }

    func parent(of todo: Todo) -> TaskList {
        if let project = todo.project { return .project(project) }
        if let area = todo.area { return .area(area) }
        return .smart(todo.inbox ? .inbox : .anytime)
    }

    func projectDates(now: Date, calendar: Calendar = .current) -> [Date: [Project]] {
        var dates: [Date: [Project]] = [:]
        for project in projects where project.placement(at: now, calendar: calendar) == .upcoming {
            if case .on(let date) = project.start {
                dates[calendar.startOfDay(for: date), default: []].append(project)
            }
        }
        return dates
    }

    func items(_ list: TaskList, now: Date = Date()) -> [Todo] {
        let waiting = list == .smart(.anytime)
            ? Set(projects.filter { $0.isLater(at: now) }.map(\.id)) : []
        let items = todos.filter { todo in
            guard todo.matches(list, now: now) else { return false }
            // A child with its own start or due date can still need attention today.
            if let parent = todo.project, waiting.contains(parent) { return todo.today(now) }
            return true
        }
        switch list {
        case .smart(.trash): return items.sorted { ($0.deleted ?? .distantPast) > ($1.deleted ?? .distantPast) }
        case .smart(.logbook): return items.sorted { ($0.completed ?? .distantPast) > ($1.completed ?? .distantPast) }
        case .smart(.deadlines): return items.sorted { ($0.deadline ?? .distantFuture) < ($1.deadline ?? .distantFuture) }
        default: return items
        }
    }

    func timeline(now: Date, calendar: Calendar = .current) -> [(day: Date, items: [Todo])] {
        let today = calendar.startOfDay(for: now)
        var days = projectDates(now: now, calendar: calendar).mapValues { _ in [Todo]() }
        for offset in 1...7 {
            if let day = calendar.date(byAdding: .day, value: offset, to: today) { days[day] = [] }
        }
        for todo in todos where todo.matches(.smart(.upcoming), now: now, calendar: calendar) {
            let dates = [todo.start, todo.deadline].compactMap { $0 }.map(calendar.startOfDay(for:))
            for date in Set(dates) where date > today { days[date, default: []].append(todo) }
        }
        return days.keys.sorted().map { ($0, days[$0] ?? []) }
    }

    mutating func save(_ draft: Todo, before next: UUID? = nil) {
        var item = draft
        item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !item.title.isEmpty else { return }
        item.checks.removeAll { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        for tag in item.tags where !tags.contains(tag) { tags.append(tag) }
        if let index = todos.firstIndex(where: { $0.id == item.id }) {
            todos[index] = item
        } else {
            todos.insert(item, at: todos.firstIndex { $0.id == next } ?? todos.count)
        }
    }

    mutating func complete(_ id: UUID, now: Date = Date(), calendar: Calendar = .current) {
        guard let i = todos.firstIndex(where: { $0.id == id && $0.deleted == nil }) else { return }
        if todos[i].completed != nil {
            todos[i].completed = nil
        } else {
            if !todos.contains(where: { $0.id == todos[i].successor }),
               let next = todos[i].copyForNextOccurrence(after: now, calendar: calendar) {
                todos[i].successor = next.id
                todos.insert(next, at: i + 1)
            }
            todos[i].completed = now
        }
    }

    mutating func move(_ ids: Set<UUID>, before target: UUID?, heading: UUID? = nil, project: UUID? = nil) {
        guard target.map({ !ids.contains($0) }) ?? true else { return }
        var moving = todos.filter { ids.contains($0.id) }
        if let project {
            for i in moving.indices { moving[i].file(in: .project(project), under: heading) }
        }
        todos.removeAll { ids.contains($0.id) }
        todos.insert(contentsOf: moving, at: todos.firstIndex { $0.id == target } ?? todos.endIndex)
    }

    mutating func removeHeading(_ id: UUID, project: UUID) {
        guard let i = projects.firstIndex(where: { $0.id == project }) else { return }
        projects[i].headings.removeAll { $0.id == id }
        for i in todos.indices where todos[i].heading == id { todos[i].heading = nil }
    }

    mutating func removeContainer(_ list: TaskList) {
        switch list {
        case let .area(id):
            areas.removeAll { $0.id == id }
            for i in projects.indices where projects[i].area == id { projects[i].area = nil }
            for i in todos.indices where todos[i].area == id { todos[i].area = nil }
        case let .project(id):
            let area = projects.first { $0.id == id }?.area
            projects.removeAll { $0.id == id }
            for i in todos.indices where todos[i].project == id {
                todos[i].file(in: area.map(TaskList.area) ?? .smart(.anytime))
            }
        case let .tag(tag):
            tags.removeAll { $0 == tag }
            for i in todos.indices { todos[i].tags.removeAll { $0 == tag } }
        default: break
        }
    }
}

extension TaskBook {
    var tutorial: Project? {
        projects.first { $0.isIntro == true } ?? projects.first { $0.title == "Meet Things for iPhone" }
    }

    mutating func addTutorial() {
        guard tutorial == nil else { return }
        let project = Project(title: "Meet Things for iPhone", isIntro: true)
        projects.insert(project, at: 0)
        let lessons = [
            ("Tap this to-do", "You’re looking at a to-do. Check the box on the left to complete it. You’ll find finished to-dos in your Logbook."),
            ("Create your first to-do", "Tap the blue plus button, give the new to-do a name, and save it."),
            ("Put this to-do in Today", "Swipe to the right and choose Today. A star marks your plan for the day."),
            ("Make a checklist", "Open the checklist control below to break a task down into smaller steps."),
            ("Organize related work", "Tap the project menu and choose New Heading to group to-dos."),
            ("Find anything", "Pull down on a list to search for tasks, tags, and projects.")
        ]
        for entry in lessons { save(Todo(title: entry.0, notes: entry.1, project: project.id, inbox: false)) }
    }
}

struct PlannerDisk {
    let url: URL

    static func library(sampleID: UUID?) throws -> Self {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        let name = sampleID.map { "UITests/" + $0.uuidString } ?? "Library"
        return Self(url: support.appendingPathComponent("OpenThings/" + name + "/tasks.json"))
    }

    func read(default makeDefault: @autoclosure () -> TaskBook) throws -> TaskBook {
        if !FileManager.default.fileExists(atPath: url.path) {
            let data = makeDefault()
            try write(data)
            return data
        }
        return try JSONDecoder().decode(TaskBook.self, from: Data(contentsOf: url))
    }

    func write(_ book: TaskBook) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(book).write(to: url, options: .atomic)
    }
}
