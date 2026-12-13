import Foundation
import Combine
import UserNotifications
import LocalAuthentication

enum MainTab: String, CaseIterable {
    case today = "Today"
    case explore = "Explore"
    case ebb = "Ebb"
    case care = "Care"
    case profile = "Profile"
    var symbol: String {
        switch self {
        case .today: "house.fill"
        case .explore: "square.grid.2x2.fill"
        case .ebb: "message.fill"
        case .care: "heart.circle.fill"
        case .profile: "person.fill"
        }
    }
}

enum Shelf: String, CaseIterable {
    case favorites = "Favorites"
    case recent = "Recent"
    case downloads = "Downloads"
    case all = "All sessions"
    case courses = "Courses"

    var symbol: String {
        switch self {
        case .favorites: "heart"
        case .recent: "clock"
        case .downloads: "arrow.down.to.line"
        case .all: "square.grid.2x2"
        case .courses: "square.stack"
        }
    }
}

enum Route: Hashable {
    case search, settings, edit, goals, reminders, history, reflections, checkIn, care, about
    case shelf(Shelf), topic(Topic), detail(Practice), course(Pathway), conversation(UUID)
    case contact, checkInForm(String), account, notifications, bedtime, accessibility, device, offline, pass, language
    case pathway(Pathway), program(Pathway), podcasts, episodes, collection
    case careFlow(CareDestination)
}

struct Completion: Codable, Identifiable {
    let id: UUID
    let date: Date
    let practiceID: String
    let seconds: Int
    let courseID: String?
}

struct Reflection: Codable, Identifiable {
    let id: UUID
    let date: Date
    let mood: Int
    let note: String
    static let labels = ["Very low", "Low", "Okay", "Good", "Great"]
}

struct Conversation: Codable, Identifiable {
    var id = UUID()
    var feedback: Bool?
    var date = Date()
    var answers: [String] = []
    var recommendation: String = "break"
    static let prompts = [
        "What’s on your mind today?",
        "What do you notice when you give that a little space?",
        "What would you like to make time for next?"
    ]
    static func suggest(_ text: String) -> String {
        let cues = [
            ("unwind", ["sleep", "night", "rest", "tired", "bed"]),
            ("focus", ["focus", "work", "study", "read", "task", "busy"]),
            ("walk", ["walk", "move", "outdoor", "outside"]),
            ("breath", ["breath", "pause", "rush", "stress", "anxious"]),
            ("kindness", ["kind", "grateful", "friend", "happy", "love"]),
            ("weather", ["sad", "angry", "feel", "mood", "upset"])
        ]
        return cues.first { _, words in words.contains { text.localizedCaseInsensitiveContains($0) } }?.0 ?? "break"
    }
}

struct Reminder: Codable {
    var enabled = false
    var hour: Int
    var minute: Int

    var time: Date {
        get {
            Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: Date()) ?? Date()
        }
        set {
            hour = Calendar.current.component(.hour, from: newValue)
            minute = Calendar.current.component(.minute, from: newValue)
        }
    }
}

struct ResumePoint: Codable {
    let practiceID: String
    let courseID: String?
    let duration: Int
    let position: Double
    let guided: Bool
    let bed: Backing
    var alternate: Bool?
    var listened: Double?
}

struct Journal: Codable {
    var onboarded = false
    var localLabel: String?
    var profileLock: Bool?
    var guestPreview: Bool?
    var monthlyReview: Bool?
    var name = ""
    var lastName = ""
    var showStreak = true
    var ebbIntro = false
    var spokenPrompts = false
    var ebbVoice = 0
    var voiceHelpful: Bool?
    var firstReflection = true
    var exampleAccount = false
    var examplePass = false
    var languageCode = "en"
    var loggedOut = false
    var introAccepted = false
    var mealReminders = false
    var useHaptics = false
    var welcomeExercise = false
    var stressChecks: [PersonalCheck] = []
    var care = CareRecords()
    var avatar: String = SceneArt.sunrise.rawValue
    var goals: Set<Topic> = []
    var dailyMinutes = 5
    var lastMinutes: [String: Int] = [:]
    var favorites: [String] = []
    var pinned: [String] = []
    var recent: [String] = []
    var recentQueries: [String] = []
    var sessions: [Completion] = []
    var reflections: [Reflection] = []
    var conversations: [Conversation] = []
    var resumePoint: ResumePoint?
    var activeCourse: String?
    var captions = false
    var guided = true
    var alternate = false
    var ambientVolume: Double = 0.32
    var daily = Reminder(hour: 8, minute: 0)
    var bedtime = Reminder(hour: 23, minute: 0)
    var windDown = Reminder(hour: 22, minute: 30)
    var sleepNudges: Bool?
    var joined = Date()

    func translated(_ english: String) -> String {
        LocaleCopy.translated(english, languageCode)
    }

    var dayCount: Int {
        Set(sessions.map { Calendar.current.startOfDay(for: $0.date) }).count
    }

    var minutes: Int { sessions.reduce(0) { $0 + $1.seconds } / 60 }

    var streak: Int {
        let calendar = Calendar.current
        let days = Set(sessions.map { calendar.startOfDay(for: $0.date) })
        var day = calendar.startOfDay(for: Date())
        if !days.contains(day), let yesterday = calendar.date(byAdding: .day, value: -1, to: day) {
            day = yesterday
        }
        var total = 0
        while days.contains(day), let before = calendar.date(byAdding: .day, value: -1, to: day) {
            total += 1
            day = before
        }
        return total
    }

    func completedToday(_ id: String) -> Bool {
        sessions.contains { $0.practiceID == id && Calendar.current.isDateInToday($0.date) }
    }

    func completed(_ course: Pathway) -> Set<String> {
        Set(sessions.filter { $0.courseID == course.id }.map(\.practiceID)).intersection(course.sessions)
    }

    func next(_ course: Pathway) -> Practice {
        let done = completed(course)
        return course.practices.first { !done.contains($0.id) } ?? course.practices[0]
    }

    func length(for practice: Practice) -> Int {
        if let last = lastMinutes[practice.id], practice.minutes.contains(last) { return last }
        return practice.minutes.min(by: { abs($0 - dailyMinutes) < abs($1 - dailyMinutes) }) ?? 1
    }

    mutating func toggleFavorite(_ id: String) {
        if favorites.contains(id) { favorites.removeAll { $0 == id } }
        else { favorites.insert(id, at: 0) }
    }

    mutating func togglePin(_ id: String) {
        if pinned.contains(id) { pinned.removeAll { $0 == id } }
        else { pinned.insert(id, at: 0) }
    }

    mutating func rememberSearch(_ raw: String) {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        recentQueries.removeAll { $0.localizedCaseInsensitiveCompare(query) == .orderedSame }
        recentQueries.insert(query, at: 0)
        recentQueries = Array(recentQueries.prefix(6))
    }
}

@MainActor
final class PracticeStore: ObservableObject {
    @Published var tab: MainTab = .today
    @Published var path: [Route] = []
    @Published var journal: Journal { didSet { persist() } }
    @Published var saveIssue = false
    @Published var unreadable = false
    @Published var showingPlayer = false
    @Published private(set) var locked = false
    @Published private(set) var verifying = false
    @Published var lockNotice: String?
    private var authentication: LAContext?
    let player = PracticePlayer()
    private var file: URL
    let isTest: Bool
    private var reminderGeneration = UUID()
    private let reminderIDs = ["openheadspace.daily", "openheadspace.bedtime", "openheadspace.winddown"]

    init() {
        let args = ProcessInfo.processInfo.arguments
        #if DEBUG
        isTest = args.contains("-headspace-test")
        #else
        isTest = false
        #endif
        file = URL.applicationSupportDirectory.appending(path: isTest ? "UITestJournal.json" : "Journal.json")
        var initial = Journal()
        let reset = isTest && args.contains("-headspace-reset")
        var failedRead = false
        if !reset, FileManager.default.fileExists(atPath: file.path) {
            do { initial = try JSONDecoder().decode(Journal.self, from: Data(contentsOf: file)) }
            catch { failedRead = true }
        }
        if isTest && args.contains("-headspace-home") { initial.onboarded = true }
        journal = initial
        locked = initial.profileLock == true
        unreadable = failedRead
        if reset { persist() }
        player.onEnd = { [weak self] completion in
            guard let self else { return }
            journal.sessions.insert(completion, at: 0)
            journal.resumePoint = nil
            if let course = (Library.courses + Library.programs).first(where: { $0.id == completion.courseID }),
               journal.completed(course).count == course.sessions.count {
                journal.activeCourse = nil
            }
            showingPlayer = true
        }
        player.onProgress = { [weak self] point in self?.journal.resumePoint = point }
    }

    func persist() {
        guard !unreadable else { return }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(journal).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var flags = URLResourceValues()
            flags.isExcludedFromBackup = true
            try file.setResourceValues(flags)
            if saveIssue { saveIssue = false }
        } catch {
            saveIssue = true
        }
    }

    func choose(_ selection: MainTab) {
        path.removeAll()
        tab = selection
    }

    func protectProfile() {
        authentication?.invalidate()
        authentication = nil
        verifying = false
        lockNotice = nil
        guard journal.profileLock == true else { return }
        locked = true
        showingPlayer = false
        path = []
        tab = .today
    }

    private func authenticate(_ reason: String) async -> Bool {
        guard !verifying else { return false }
        lockNotice = nil
        let context = LAContext()
        var error: NSError?
        guard !isTest, context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            lockNotice = isTest ? "Device authentication is off in this example." :
                "Device authentication is unavailable. Check that your iPhone has a passcode."
            return false
        }
        authentication = context
        verifying = true
        let allowed = try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        guard authentication === context else { return false }
        authentication = nil
        verifying = false
        if allowed != true { lockNotice = "Your profile is unchanged. Try again when you’re ready." }
        return allowed == true
    }

    func configureLock() async {
        guard !locked, !journal.loggedOut else { return }
        let enable = journal.profileLock != true
        let reason = enable ? "Enable Profile Lock for this device" : "Turn off Profile Lock"
        guard await authenticate(reason) else { return }
        journal.profileLock = enable
    }

    func reopen() async {
        if journal.profileLock == true {
            guard await authenticate("Open your private practice profile") else { return }
        }
        locked = false
        journal.loggedOut = false
    }

    func open(_ route: Route) { path.append(route) }
    func back() { if !path.isEmpty { path.removeLast() } }

    func begin(_ practice: Practice, course: Pathway? = nil, resume: Bool = false,
               minutes: Int? = nil, guide: GuideChoice? = nil) {
        let saved = resume && journal.resumePoint?.practiceID == practice.id ? journal.resumePoint : nil
        let selected = minutes ?? journal.length(for: practice)
        let duration = saved?.duration ?? selected * 60
        var updated = journal
        if let guide, practice.kind.spoken {
            updated.guided = guide != .quiet
            if guide != .quiet { updated.alternate = guide == .norman }
        }
        updated.lastMinutes[practice.id] = duration / 60
        updated.recent.removeAll { $0 == practice.id }
        updated.recent.insert(practice.id, at: 0)
        if let course { updated.activeCourse = course.id }
        journal = updated
        player.start(practice, duration: duration, courseID: saved?.courseID ?? course?.id,
                     guided: guide == nil ? (saved?.guided ?? journal.guided) : journal.guided,
                     backing: saved?.bed ?? practice.bed, volume: journal.ambientVolume,
                     position: saved?.position ?? 0, alternate: guide == nil ? (saved?.alternate ?? journal.alternate) : journal.alternate,
                     listened: saved?.listened ?? 0)
        showingPlayer = true
    }

    private func stopReminders() {
        reminderGeneration = UUID()
        guard !isTest else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: reminderIDs)
        center.removeDeliveredNotifications(withIdentifiers: reminderIDs)
    }

    func logOut() {
        player.stop()
        protectProfile()
        showingPlayer = false
        stopReminders()
        choose(.today)
        var profile = journal
        profile.daily.enabled = false
        profile.bedtime.enabled = false
        profile.windDown.enabled = false
        profile.sleepNudges = false
        profile.loggedOut = true
        journal = profile
    }

    func resetProfile() {
        authentication?.invalidate()
        authentication = nil
        verifying = false
        locked = false
        lockNotice = nil
        player.stop()
        showingPlayer = false
        stopReminders()
        path = []
        tab = .today
        unreadable = false
        journal = Journal()
    }

    func schedule(_ value: Reminder, night: Bool, windDown: Bool = false, usingSleep: Bool = false) async throws -> Bool {
        guard !journal.loggedOut else { return false }
        let generation = reminderGeneration
        let center = UNUserNotificationCenter.current()
        let id = reminderIDs[windDown ? 2 : night ? 1 : 0]
        if value.enabled && !isTest {
            guard try await center.requestAuthorization(options: [.alert, .sound]),
                  reminderGeneration == generation else { return false }
            let content = UNMutableNotificationContent()
            content.title = "OpenHeadspace"
            content.body = windDown ? "Ready to wind down for the evening?" : night ? "It’s time to settle in for the night." : "A moment for yourself is waiting."
            content.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: value.hour, minute: value.minute), repeats: true)
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            guard reminderGeneration == generation else {
                center.removePendingNotificationRequests(withIdentifiers: [id])
                return false
            }
        } else if !isTest {
            center.removePendingNotificationRequests(withIdentifiers: [id])
            center.removeDeliveredNotifications(withIdentifiers: [id])
        }
        if windDown {
            var profile = journal
            profile.windDown = value
            profile.sleepNudges = usingSleep && value.enabled
            journal = profile
        } else if night {
            journal.bedtime = value
        } else {
            journal.daily = value
        }
        return true
    }
}
