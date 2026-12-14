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
    var collapsed: Bool?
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

    struct Occurrence: Equatable {
        let start: Date
        let deadline: Date?
        let reminder: Date?
    }

    /// Compute future dates without creating tasks or notification requests.
    /// Preview, completion and skipping use the same calendar and original anchor.
    func upcomingOccurrences(after now: Date, count: Int, calendar: Calendar = .current) -> [Occurrence] {
        guard count > 0, rule != .never else { return [] }
        let anchor = repeatOrigin ?? start ?? now
        var threshold = max(start ?? now, now)
        var previous = Occurrence(start: start ?? now, deadline: deadline, reminder: reminder)
        var results: [Occurrence] = []
        for _ in 0..<count {
            guard let next = rule.next(after: anchor, relativeTo: threshold, calendar: calendar) else { break }
            let day = calendar.startOfDay(for: next)
            let delta = calendar.dateComponents([.day], from: calendar.startOfDay(for: previous.start), to: day).day ?? 0
            let item = Occurrence(start: day,
                                  deadline: previous.deadline.flatMap { calendar.date(byAdding: .day, value: delta, to: $0) },
                                  reminder: previous.reminder.flatMap { calendar.date(byAdding: .day, value: delta, to: $0) })
            results.append(item)
            previous = item
            threshold = day
        }
        return results
    }

    func copyForNextOccurrence(after now: Date, calendar: Calendar = .current) -> Todo? {
        guard let occurrence = upcomingOccurrences(after: now, count: 1, calendar: calendar).first else { return nil }
        var copy = self
        copy.id = UUID()
        copy.start = occurrence.start
        copy.repeatOrigin = repeatOrigin ?? start ?? now
        copy.inbox = false
        copy.someday = false
        copy.completed = nil
        copy.successor = nil
        copy.deadline = occurrence.deadline
        copy.reminder = occurrence.reminder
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

    // A partially edited title must not discard notes and checklist changes
    // when the inline editor closes or hands off to another sheet.
    func resolvingInlineEdit(_ draft: Todo) -> Todo {
        guard draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let original = todos.first(where: { $0.id == draft.id }) else { return draft }
        var edited = draft
        edited.title = original.title
        return edited
    }

    mutating func save(_ draft: Todo, before next: UUID? = nil) {
        var item = draft
        item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !item.title.isEmpty else { return }
        item.checks.removeAll { $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        item.tags = registeredTags(item.tags)
        if let index = todos.firstIndex(where: { $0.id == item.id }) {
            todos[index] = item
        } else {
            todos.insert(item, at: todos.firstIndex { $0.id == next } ?? todos.count)
        }
    }

    func canSkipOccurrence(_ item: Todo) -> Bool {
        item.active && item.rule != .never && !todos.contains { $0.id == item.successor }
    }

    /// A skip advances the current task in place. No Logbook entry is written
    /// and links to the original task and its reminder remain valid.
    @discardableResult
    mutating func skipOccurrence(_ id: UUID, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let index = todos.firstIndex(where: { $0.id == id }), canSkipOccurrence(todos[index]),
              var next = todos[index].copyForNextOccurrence(after: now, calendar: calendar) else { return false }
        next.id = id
        todos[index] = next
        return true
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

struct ProjectProgress: Equatable {
    var finished = 0
    var total = 0
    var fraction: Double { total == 0 ? 0 : Double(finished) / Double(total) }
    var summary: String { "\(finished) of \(total) completed" }
    var remaining: Int { total - finished }
}

extension TaskBook {
    func progress(in project: UUID, under heading: UUID? = nil) -> ProjectProgress {
        var result = ProjectProgress()
        for item in todos where item.project == project && item.deleted == nil {
            if let heading, item.heading != heading { continue }
            result.total += 1
            if item.completed != nil { result.finished += 1 }
        }
        return result
    }

    mutating func fold(_ heading: UUID, in project: UUID, collapsed: Bool) {
        guard let p = projects.firstIndex(where: { $0.id == project }),
              let h = projects[p].headings.firstIndex(where: { $0.id == heading }) else { return }
        projects[p].headings[h].collapsed = collapsed
    }

    /// Work from a snapshot so a recurring task's newly scheduled occurrence
    /// remains open when the rest of its heading is completed.
    mutating func finishHeading(_ heading: UUID, in project: UUID, now: Date = Date(), calendar: Calendar = .current) {
        guard projects.contains(where: { $0.id == project && $0.headings.contains { $0.id == heading } }) else { return }
        let ids = todos.filter { $0.active && $0.project == project && $0.heading == heading }.map(\.id)
        for id in ids { complete(id, now: now, calendar: calendar) }
    }

    @discardableResult
    mutating func assign(_ ids: Set<UUID>, to heading: UUID, in project: UUID) -> Bool {
        guard !ids.isEmpty,
              projects.contains(where: { $0.id == project && $0.headings.contains { $0.id == heading } }) else { return false }
        let positions = todos.indices.filter { ids.contains(todos[$0].id) && todos[$0].active }
        guard positions.count == ids.count else { return false }
        for i in positions { todos[i].file(in: .project(project), under: heading) }
        fold(heading, in: project, collapsed: false)
        return true
    }

    func matching(_ input: String, deep: Bool, tag: String? = nil) -> [Todo] {
        let term = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty || tag != nil else { return [] }
        return todos.filter { todo in
            guard todo.deleted == nil else { return false }
            if let tag, !todo.tags.contains(tag) { return false }
            return term.isEmpty || todo.search(term, deep: deep)
        }
    }

    func sharedTags(in ids: Set<UUID>) -> [String] {
        let tasks = todos.filter { ids.contains($0.id) }
        guard let first = tasks.first else { return [] }
        return first.tags.filter { tag in tasks.allSatisfy { $0.tags.contains(tag) } }
    }

    /// Mixed selections retain their individual tags unless the user removes
    /// a tag shared by the whole group.
    mutating func setTags(_ selected: [String], for ids: Set<UUID>) {
        let common = Set(sharedTags(in: ids))
        for index in todos.indices where ids.contains(todos[index].id) {
            var item = todos[index]
            item.tags = item.tags.filter { !common.contains($0) } + selected
            item.tags = registeredTags(item.tags)
            todos[index] = item
        }
    }

    private mutating func registeredTags(_ input: [String]) -> [String] {
        var result: [String] = []
        for value in input {
            let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !clean.isEmpty else { continue }
            let canonical = tags.first { $0.caseInsensitiveCompare(clean) == .orderedSame } ?? clean
            if !tags.contains(canonical) { tags.append(canonical) }
            if !result.contains(canonical) { result.append(canonical) }
        }
        return result
    }
}

enum TaskDateRole: String, Equatable {
    case start = "Start date"
    case deadline = "Deadline"
    case both = "Start date and deadline"
}

extension Todo {
    func role(on date: Date, calendar: Calendar = .current) -> TaskDateRole? {
        let starts = start.map { calendar.isDate($0, inSameDayAs: date) } ?? false
        let due = deadline.map { calendar.isDate($0, inSameDayAs: date) } ?? false
        return switch (starts, due) {
        case (true, true): .both
        case (true, false): .start
        case (false, true): .deadline
        default: nil
        }
    }
}

extension TaskBook {
    /// A weekday chosen for a deadline follows the selected start, even if
    /// that start is already next week. Explicit dates remain independent.
    static func plannedDay(_ input: String, from today: Date, after start: Date? = nil,
                           calendar: Calendar = .current) -> Date? {
        let words = input.lowercased().split(whereSeparator: \.isWhitespace).map(String.init)
        let local = calendar.startOfDay(for: today)
        guard !words.isEmpty else { return nil }
        if words == ["today"] { return local }
        if words == ["tomorrow"] { return calendar.date(byAdding: .day, value: 1, to: local) }
        let anchor = max(local, start.map(calendar.startOfDay(for:)) ?? local)
        if words.count == 3, words[0] == "in", words[2] == "day" || words[2] == "days",
           let count = Int(words[1]), count >= 0 {
            return calendar.date(byAdding: .day, value: count, to: anchor)
        }
        guard words.count == 1 || (words.count == 2 && words[0] == "next"), let name = words.last else {
            return nil
        }
        for choices in [calendar.weekdaySymbols, calendar.shortWeekdaySymbols,
                        ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"],
                        ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]] {
            guard let index = choices.firstIndex(where: { $0.lowercased() == name }) else { continue }
            let span = (index + 1 - calendar.component(.weekday, from: anchor) + 7) % 7
            return calendar.date(byAdding: .day, value: span == 0 ? 7 : span, to: anchor)
        }
        return nil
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
