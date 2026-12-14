import Foundation

/// Gregorian civil days, independent of daylight savings and the current time zone.
/// The UTC representation is only an index. It is never used as a local instant.
struct JournalDay: Hashable, Codable, Comparable, Identifiable, Strideable {
    let ordinal: Int
    var id: Int { ordinal }
    static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .gmt
        c.locale = Locale(identifier: "en_US_POSIX")
        return c
    }()
    init(ordinal: Int) { self.ordinal = ordinal }
    init(_ date: Date, in zone: TimeZone = .current) {
        var local = Self.utc
        local.timeZone = zone
        let parts = local.dateComponents([.year, .month, .day], from: date)
        ordinal = Int((Self.utc.date(from: parts)!.timeIntervalSinceReferenceDate / 86400).rounded())
    }
    init(_ year: Int, _ month: Int, _ day: Int) {
        self.init(Self.utc.date(from: DateComponents(year: year, month: month, day: day))!, in: .gmt)
    }
    var instant: Date { Date(timeIntervalSinceReferenceDate: TimeInterval(ordinal) * 86400) }
    var localNoon: Date {
        var c = Self.utc
        c.timeZone = .current
        return c.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? instant
    }
    var day: Int { Self.utc.component(.day, from: instant) }
    var month: Int { Self.utc.component(.month, from: instant) }
    var year: Int { Self.utc.component(.year, from: instant) }
    var weekday: Int { Self.utc.component(.weekday, from: instant) - 1 }
    var monthStart: JournalDay { advanced(by: 1 - day) }
    var sunday: JournalDay { advanced(by: -weekday) }
    var lengthOfMonth: Int { Self.utc.range(of: .day, in: .month, for: instant)!.count }
    var days: [JournalDay] {
        let start = monthStart
        return (0..<lengthOfMonth).map { start.advanced(by: $0) }
    }
    var iso: String { String(format: "%04d-%02d-%02d", year, month, day) }
    func formatted(_ pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Self.utc
        f.timeZone = .gmt
        f.dateFormat = pattern
        return f.string(from: instant)
    }
    func addingMonths(_ n: Int) -> JournalDay {
        JournalDay(Self.utc.date(byAdding: .month, value: n, to: instant)!, in: .gmt)
    }
    func advanced(by n: Int) -> JournalDay { JournalDay(ordinal: ordinal + n) }
    func distance(to other: JournalDay) -> Int { other.ordinal - ordinal }
    static func < (lhs: JournalDay, rhs: JournalDay) -> Bool { lhs.ordinal < rhs.ordinal }
}

struct PeriodRun: Equatable, Identifiable {
    var start: JournalDay
    var last: JournalDay
    var id: Int { start.id }
    var count: Int { start.distance(to: last) + 1 }
}

struct CycleHistory {
    let runs: [PeriodRun]
    let today: JournalDay
    let preferredLength: Int
    let preferredDuration: Int
    let useHistory: Bool
    init(days: Set<Int>, today: JournalDay, length: Int = 28, duration: Int = 5, useHistory: Bool = true) {
        self.today = today
        preferredLength = max(1, length)
        preferredDuration = max(1, duration)
        self.useHistory = useHistory
        var periods = [PeriodRun]()
        for ordinal in days.sorted() where ordinal <= today.ordinal {
            let day = JournalDay(ordinal: ordinal)
            if let last = periods.last, last.last.distance(to: day) == 1 {
                periods[periods.count - 1].last = day
            } else {
                periods.append(PeriodRun(start: day, last: day))
            }
        }
        runs = periods
    }
    var lengths: [Int] { zip(runs, runs.dropFirst()).map { $0.start.distance(to: $1.start) } }
    static func median(_ sample: [Int]) -> Int? {
        guard !sample.isEmpty else { return nil }
        let values = sample.sorted()
        let n = values.count
        return (values[(n-1)/2] + values[n/2] + 1) / 2
    }
    var typical: Int {
        if useHistory, let median = Self.median(Array(lengths.suffix(6))) { return median }
        return preferredLength
    }
    var typicalDuration: Int {
        let complete = runs.filter { $0.last < today }.suffix(6).map(\.count)
        return (useHistory ? Self.median(complete) : nil) ?? preferredDuration
    }
    var recentVariation: Int? {
        let sample = lengths.suffix(6)
        guard sample.count > 1, let longer = sample.max(), let shorter = sample.min() else { return nil }
        return longer - shorter
    }
    var nextStart: JournalDay? {
        guard let run = runs.last, typical > run.count else { return nil }
        return run.start.advanced(by: typical)
    }
    func nthDay(_ date: JournalDay) -> Int? {
        guard date <= today, let run = runs.last(where: { $0.start <= date }) else { return nil }
        return run.start.distance(to: date) + 1
    }
    func bleedingDay(_ date: JournalDay) -> Int? {
        guard let run = runs.last(where: { $0.start <= date }), date <= run.last else { return nil }
        return run.start.distance(to: date) + 1
    }
    func estimated(_ date: JournalDay) -> Bool {
        guard let nextStart, nextStart >= today, date >= nextStart else { return false }
        let days = nextStart.distance(to: date)
        return days < typical * 3 && days % typical < min(typicalDuration, typical)
    }
    func duration(for run: PeriodRun) -> Int {
        let next = runs.first { $0.start > run.start }?.start ?? today.advanced(by: 1)
        return run.start.distance(to: next)
    }
}

enum JournalGoal: String, CaseIterable, Codable, Identifiable {
    case cycle = "Track my period"
    case planning = "Get pregnant"
    case pregnancy = "Track pregnancy"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .cycle: "calendar.badge.clock"
        case .planning: "heart.circle.fill"
        case .pregnancy: "figure.and.child.holdinghands"
        }
    }
}

struct DayEntry: Codable, Equatable {
    var tags = Set<String>()
    var note = ""
    var water = 0
    var sleep: Double?
    var energy: Int?
    var pounds: Double?
    var temperatureF: Double?
    var steps: Int?
    var checkIn = [String: Bool]()
    var tests = [TestReading]()
    var isEmpty: Bool { self == DayEntry() }
}
struct TestReading: Codable, Identifiable, Equatable {
    let id: UUID
    let device: String
    let reading: String
    let intensity: Double?
}
struct JournalReminder: Codable, Equatable, Identifiable {
    var id: String
    var label: String
    var enabled = false
    var hour = 9
    var minute = 0
    var endHour: Int?
    var endMinute: Int?
    var interval = 3
    var end: JournalDay?
    var icon = "bell.fill"
    var privateText = true
    var message = ""
    var additionalHours: [Int]?
    var times: [Int] {
        if let additionalHours { return Array(Set([hour]+additionalHours)).sorted() }
        guard let endHour else { return [hour] }
        let limit = endHour * 60 + (endMinute ?? minute)
        guard limit > hour * 60 + minute else { return [] }
        return Array(stride(from: hour, through: endHour, by: max(interval, 1)))
            .filter { $0 * 60 + minute <= limit }
    }
    var display: String {
        let parts = DateComponents(hour: hour, minute: minute)
        return (Calendar.current.date(from: parts) ?? .now).formatted(date: .omitted, time: .shortened)
    }
    var endDisplay: String? {
        guard let endHour else { return nil }
        let parts = DateComponents(hour:endHour,minute:endMinute ?? minute)
        return Calendar.current.date(from:parts)?.formatted(date:.omitted,time:.shortened)
    }
    static let defaults: [JournalReminder] = [
        .init(id:"period",label:"Period reminder",hour:10,icon:"drop.fill"),
        .init(id:"daily",label:"Log symptoms",hour:20,icon:"list.clipboard"),
        .init(id:"water",label:"Drink water",hour:9,endHour:18,icon:"drop.circle.fill"),
        .init(id:"pill",label:"Pill reminder",hour:8,icon:"pills.fill"),
        .init(id:"oral",label:"Oral contraceptive",hour:8,icon:"circle.fill"),
        .init(id:"sleep",label:"Sleep journal",hour:8,minute:30,icon:"moon.stars.fill")
    ]
}
/// Search the existing article text in place. Match locations stay tied to
/// catalog section indices even when a local question filter hides other rows.
struct ReadingQuery {
    enum Field: Int { case title, heading, body, summary, topic }

    struct Match: Equatable {
        let field: Field
        let section: Int?
    }

    private let phrase: String
    var isEmpty: Bool { phrase.isEmpty }

    init(_ text: String) {
        phrase = Self.collapsed(text)
    }

    private static func collapsed(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    private func contains(_ field: String) -> Bool {
        !isEmpty && Self.collapsed(field).range(of: phrase, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    func matchingSections(in sections: [(String, String)]) -> [Int] {
        sections.indices.filter { index in
            isEmpty || contains(sections[index].0) || contains(sections[index].1)
        }
    }

    /// Return one destination per article. Prefer an exact location in the
    /// reading over a match in the short description or topic category.
    func match(title: String, summary: String, topic: String, sections: [(String, String)]) -> Match? {
        guard !isEmpty else { return nil }
        if contains(title) { return Match(field: .title, section: nil) }
        if let index = sections.firstIndex(where: { contains($0.0) }) {
            return Match(field: .heading, section: index)
        }
        if let index = sections.firstIndex(where: { contains($0.1) }) {
            return Match(field: .body, section: index)
        }
        if contains(summary) { return Match(field: .summary, section: nil) }
        if contains(topic) { return Match(field: .topic, section: nil) }
        return nil
    }
}

/// Each locally authored clip gives the same amount of time to each card.
/// Captions, transcript links and the saved position share this time base.
struct LessonTimeline {
    let seconds: Int
    let sectionCount: Int

    init(seconds: Int, sectionCount: Int) {
        self.seconds = max(0, seconds)
        self.sectionCount = max(0, sectionCount)
    }

    var duration: Double { Double(seconds) }

    func clamp(_ time: Double) -> Double {
        guard time.isFinite else { return 0 }
        return min(max(0, time), duration)
    }

    func start(of section: Int) -> Double? {
        guard seconds > 0, (0..<sectionCount).contains(section) else { return nil }
        return Double(section) * duration / Double(sectionCount)
    }

    func section(at time: Double) -> Int? {
        guard seconds > 0, sectionCount > 0, time.isFinite else { return nil }
        let fraction = clamp(time) / duration
        guard fraction < 1 else { return sectionCount - 1 }
        return min(sectionCount - 1, Int(fraction * Double(sectionCount)))
    }

    func clock(_ time: Double) -> String {
        let clamped = clamp(time)
        let total = clamped == duration ? seconds : Int(clamped)
        return String(format: "%02lld:%02lld", Int64(total / 60), Int64(total % 60))
    }
}

struct LessonBookmark: Equatable {
    let position: Double
    let watched: Bool

    func label(in timeline: LessonTimeline) -> String {
        if position > 0 {
            let time = timeline.clock(position)
            return watched ? "Watched · Resume from \(time)" : "Resume from \(time)"
        }
        return watched ? "Watched" : "Not started"
    }
}

extension JournalPreferences {
    func lessonBookmark(_ id: String, in timeline: LessonTimeline) -> LessonBookmark {
        let saved = timeline.clamp(lessonProgress?[id] ?? 0)
        let resume = saved >= 1 && saved < timeline.duration - 0.06 ? saved : 0
        return LessonBookmark(position: resume, watched: finished.contains(id))
    }

    mutating func rememberLesson(_ id: String, in timeline: LessonTimeline,
                                 time: Double, completed: Bool) {
        guard time.isFinite, timeline.seconds > 0 else { return }
        let position = timeline.clamp(time)
        if completed { finished.insert(id) }
        if !completed, position >= 1, position < timeline.duration - 0.06 {
            if lessonProgress == nil { lessonProgress = [:] }
            lessonProgress?[id] = position
        } else {
            lessonProgress?.removeValue(forKey: id)
        }
    }
}

struct JournalPreferences: Codable {
    var name = ""
    var year: Int?
    var goal = JournalGoal.cycle
    var reasons = Set<String>()
    var features = Set<String>()
    var relationship = ""
    var height: Int?
    var sleepTarget: Double?
    var desiredDay: JournalDay?
    var style = "System"
    var language = "English"
    var metric = false
    var waterTarget = 72
    var glass = 8
    var preferredLength = 28
    var preferredDuration = 5
    var adapt = true
    var forecasts = true
    var suggestedCategories = true
    var categories = ["Intimacy", "Mood", "Symptoms", "Discharge", "Digestion", "Pregnancy test",
                      "Ovulation test", "Other", "Activity", "Contraceptives", "Pills", "Water", "Weight",
                      "Temperature", "Sleep", "Notes"]
    var avatar = 0
    var backdrop: Int?
    var useSequence:Bool?
    var signedOut:Bool?
    var exampleAccount:String?
    var pregnancyWeek:Int?
    var pregnancyAnchor:JournalDay?
    var planName:String?
    var notificationDemo:Bool?
    var healthPreference:Bool?
    func week(on date:JournalDay) -> Int {
        let count=(pregnancyAnchor?.distance(to:date) ?? 0)
        return max(1,min(42,(pregnancyWeek ?? 1)+Int(floor(Double(count)/7))))
    }
    var alias = "Quiet meadow"
    var communityAvatar: Int?
    var communityBackground: Int?
    var communityTags: [String]?
    var communityProfileActive: Bool?
    var bio = ""
    var pronouns = ""
    var location = ""
    var saved = Set<String>()
    var read = Set<String>()
    var finished = Set<String>()
    var lessonProgress:[String:Double]?
    var reminders = JournalReminder.defaults
    var askedForProfile = false
    var hideInSwitcher = true
    var deviceLock = false
    var codeSalt: Data?
    var codeHash: Data?
    var lastFailedCode: Date?
    var failedCodes = 0
    var goals: [String:String] = [:]
    var privateMode = true
    var showExamplePartner = false
    var exampleInvite: ExampleInvite?
    var partnerTopics: Set<String> = ["Cycle day"]
    var nickname: String { name.isEmpty ? "there" : name }
}
/// A pair of local demonstration profiles, with no delivery or server endpoint.
/// Only these example values can be shown to the simulated second profile.
struct ExampleInvite:Codable,Equatable {
    enum Phase:String,Codable {case ready,pending,linked,expired}
    let id:UUID
    let code:String
    var expires:Date
    var phase:Phase
    init(now:Date=Date()) {
        id=UUID()
        code=String((0..<6).map{_ in "ABCDEFGHJKLMNPQRSTUVWXYZ23456789".randomElement()!})
        expires=now.addingTimeInterval(900)
        phase = .ready
    }
    mutating func refresh(at now:Date) {
        if expires<=now && phase != .linked {phase = .expired}
    }
    mutating func invite(at now:Date) {
        refresh(at:now)
        if phase == .ready {phase = .pending}
    }
    mutating func pair(token:UUID,typed:String,now:Date) -> Bool {
        refresh(at:now)
        guard phase == .pending,id==token,typed==code else{return false}
        phase = .linked
        return true
    }
    func preview(_ selected:Set<String>)->[String] {
        guard phase == .linked else{return []}
        var values=[String]()
        if selected.contains("Cycle day") {values.append("Day 1")}
        if selected.contains("Reminders") {values.append("Example reminder")}
        return values
    }
}
struct LocalDraft:Codable,Equatable {
    var text = ""
    var hasPoll = false
    var question = ""
    var options = ["",""]
    var topic = ""
    var illustration: String?
    var body:String { text.trimmingCharacters(in:.whitespacesAndNewlines) }
    var responses:[String] {options.map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}}
    var valid:Bool {
        guard !body.isEmpty else{return false}
        if !hasPoll {return true}
        let folded=responses.map{$0.folding(options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"en_US_POSIX"))}
        return !question.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && (2...6).contains(options.count)
            && !folded.contains("") && Set(folded).count==options.count
    }
    func newPost(author:String,day:JournalDay)->LocalPost? {
        guard valid,!topic.isEmpty else{return nil}
        return LocalPost(id:UUID().uuidString,topic:topic,author:author,title:body,text:"",
            options:hasPoll ? responses:[],votes:hasPoll ? Array(repeating:0,count:options.count):[],
            date:day,question:hasPoll ? question:nil,own:true,illustration:illustration)
    }
}
struct LocalPost: Codable, Identifiable, Equatable {
    var id: String
    var topic: String
    var author: String
    var title: String
    var text: String
    var options = [String]()
    var votes = [Int]()
    var choice: Int?
    var likes = 0
    var liked = false
    var comments = [LocalReply]()
    var saved = false
    var date: JournalDay?
    var question: String?
    var own: Bool?
    var archived: Bool?
    var illustration: String?
    mutating func vote(_ index:Int) {
        guard archived != true,options.indices.contains(index),options.count==votes.count else{return}
        if let old=choice,votes.indices.contains(old) {votes[old]=max(0,votes[old]-1)}
        if choice==index {choice=nil} else {choice=index;votes[index]+=1}
    }
    var count:Int {votes.reduce(0,+)}
}
struct LocalReply: Codable, Identifiable, Equatable {
    var id = UUID()
    var author: String
    var text: String
    var liked = false
    var likes = 0
    var hidden = false
    var parent: UUID?
    var own: Bool?
}
// Normalization is shared by suggestions and local discussion results. Matching
// one field at a time avoids hits that span the end of a title and the body.
struct ConversationTerm {
    private let key: String
    init(_ query: String) { key = Self.normalized(query) }
    var isEmpty: Bool { key.isEmpty }
    func matches(_ value: String) -> Bool {
        !key.isEmpty && Self.normalized(value).contains(key)
    }
    private static func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .filter { $0.isLetter || $0.isNumber }
    }
}

struct ConversationMatch: Identifiable {
    let post: LocalPost
    let visibleCount: Int
    let matchingReplies: [LocalReply]
    var id: String { post.id }
}

extension LocalPost {
    /// Derive the same two-level thread for previews, reply links and counts.
    /// Keep the stored ancestry intact. If a parent is unavailable, an otherwise
    /// visible reply stands on its own until that parent becomes visible again.
    func visibleReplies(muting names: Set<String>?) -> [LocalReply] {
        let shown = comments.filter { !$0.hidden && names?.contains($0.author) != true }
        let rows = Dictionary(shown.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return shown.map { row in
            guard var next = row.parent else { return row }
            var projected = row
            projected.parent = nil
            var visited: Set<UUID> = [row.id]
            while let parent = rows[next], visited.insert(next).inserted {
                projected.parent = next
                guard let ancestor = parent.parent else { return projected }
                next = ancestor
            }
            // A malformed cycle has no navigable root.
            if visited.contains(next) { projected.parent = nil }
            return projected
        }
    }
}

extension CycleBook {
    var communityFeed: [LocalPost] {
        posts.filter { !muted.contains($0.topic) && mutedAuthors?.contains($0.author) != true }
    }

    func conversations(matching term: ConversationTerm) -> [ConversationMatch] {
        guard !term.isEmpty else { return [] }
        return communityFeed.compactMap { item in
            guard localHideReasons[item.id] == nil else { return nil }
            let replies = item.visibleReplies(muting: mutedAuthors)
            let matches = replies.filter { term.matches($0.text) }
            guard !matches.isEmpty || term.matches(item.topic) || term.matches(item.title)
                || term.matches(item.text) || term.matches(item.question ?? "") else { return nil }
            return ConversationMatch(post: item, visibleCount: replies.count, matchingReplies: matches)
        }
    }
}

struct ChatLine: Codable, Identifiable, Equatable {
    var id = UUID()
    var isMine: Bool
    var text: String
    var topic: String?
}
struct CycleBook: Codable {
    var version = 1
    var ready = false
    var sample = false
    var profile = JournalPreferences()
    var entries: [Int: DayEntry] = [:]
    var periods = Set<Int>()
    var following: Set<String> = ["Periods", "Relationships"]
    var muted = Set<String>()
    var posts = [LocalPost]()
    var localHideReasons = [String: String]()
    var mutedAuthors: Set<String>?
    var postDraft: LocalDraft?
    var chats = [String: [ChatLine]]()
    func answer(_ date: JournalDay) -> DayEntry { entries[date.ordinal] ?? DayEntry() }
    mutating func set(_ value: DayEntry, on date: JournalDay) {
        if value.isEmpty { entries.removeValue(forKey: date.ordinal) }
        else { entries[date.ordinal] = value }
    }
    func history(on today: JournalDay) -> CycleHistory {
        CycleHistory(days: periods, today: today, length: profile.preferredLength,
                     duration: profile.preferredDuration, useHistory: profile.adapt)
    }
    static func examples(today: JournalDay, midCycle: Bool = false) -> CycleBook {
        var book = CycleBook()
        book.ready = true
        book.sample = true
        book.profile.name = "Sam"
        book.profile.year = 1995
        book.profile.height = 66
        book.profile.sleepTarget = 8.5
        let starts = midCycle ? [-98,-70,-42,-14] : [-121,-90,-59,-27]
        for delta in starts {
            for j in 0..<(midCycle ? 7 : 5) {
                book.periods.insert(today.ordinal + delta + j)
            }
        }
        for i in 0..<38 {
            var entry = DayEntry()
            entry.sleep = [8.12,7.25,8.00,6.9,7.5,8.0][i % 6]
            entry.energy = [56,47,62,67,58,45,61][i % 7]
            entry.steps = [3684,2535,6403,5546,7120,8640][i % 6]
            if i % 6 == 3 { entry.tags.insert("Calm") }
            if i % 8 == 1 { entry.tags.insert("Headache") }
            if i % 5 == 2 { entry.tags.insert("Fatigue") }
            if i % 2 == 1 && i < 14 {
                entry.pounds = [131.3,132.0,131.6,132.3,132.6,132.9,132.2][i / 2]
                entry.temperatureF = [97.52,97.62,97.03,97.12,97.20,97.5,97.4][i / 2]
            }
            if i == 0 && !midCycle { entry.tags = ["Fatigue"] }
            book.entries[today.ordinal-i] = entry
        }
        return book
    }
}
