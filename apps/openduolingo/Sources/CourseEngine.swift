import Foundation

struct SetupAnswers: Codable, Equatable {
    enum Version: String, CaseIterable, Codable {
        case journey = "Guided", short = "Quick", classic = "Classic"
    }
    var version = Version.journey
    var language: StudyLanguage?
    var discovery: String?
    var knowledge: Int?
    var reasons = Set<String>()
    var goal: Int?
    var remind = false
    var route: Route?
    enum Route: String, Codable { case fresh, placement }

    mutating func choose(_ next: StudyLanguage) {
        if language != next {
            language = next
            knowledge = nil
            route = nil
        }
    }
    mutating func toggle(_ reason: String) {
        if version != .journey { reasons = [reason] }
        else if !reasons.insert(reason).inserted { reasons.remove(reason) }
    }
}

enum Challenge: String, Codable {
    case picture, translate, listen, write, arrange, hearAndArrange
}

extension Phrase {
    var kind: Challenge {
        switch id % 10 {
        case 0, 2: .picture
        case 1: .translate
        case 3: .listen
        case 4: .write
        case 5: .arrange
        default: .hearAndArrange
        }
    }
}

struct Round: Identifiable, Codable, Equatable {
    enum Mode: String, Codable { case path, replay, placement, review, recall }
    var id = UUID()
    var mode: Mode
    var unit: Int
    var queue: [Int]
    var cursor = 0
    var selection = ""
    var tiles = [Int]()
    var checked: Bool?
    var showText = false
    var usingLetters: Bool?
    var hintShown: Bool?
    // A resumed recall must use its initial direction, even if a different
    // activity has since updated this phrase's spacing.
    var recallTasks: [Int: Challenge]?
    var recallEligible: Set<Int>?
    var recallCredit: Int?
    var mistakes = Set<Int>()
    var correct = 0
    var activeSeconds = 0
    var retry: Bool { queue.prefix(cursor).contains(current) }
    var current: Int { queue[cursor] }
    var fill: Double { Double(correct) / Double(max(1, Set(queue).count)) }
    var isLast: Bool { cursor == queue.count - 1 }
    var nextAvailable: Bool { checked != nil }
    var recorded: Int { cursor + (checked == nil ? 0 : 1) }

    mutating func clearAnswer() {
        selection = ""
        tiles.removeAll()
        checked = nil
        showText = false
        usingLetters = nil
        hintShown = nil
    }
}

struct LessonReceipt: Identifiable, Equatable, Codable {
    let id: UUID
    let mode: Round.Mode
    let unit: Int
    let points: Int
    let correct: Int
    let total: Int
    let time: Int
    let unlocked: Int
}

struct CourseTrack: Codable, Equatable {
    var unlocked = 0
    var completed = Set<Int>()
    var points = 0
    var missed = Set<Int>()
    var attempt: Round?
    var receipt: LessonReceipt?
    var pending = [Int: Round]()
    var practice: Round?
    var placementAttempt: Round?
    var hasPlaced = false
    var notebook: [Int: RecallRecord]?
    var savedRecall: Round?
}

/// SwiftUI may finish laying out a disappearing answer after the course advances.
/// Keep its words and indices from the same question throughout that transition.
struct WordChoices: Equatable {
    struct Tile: Identifiable, Equatable {
        let id: Int
        let word: String
        let chosen: Bool
    }

    let bank: [Tile]
    let answer: [Tile]

    init(bank: [String], order: [Int]) {
        let selected = Set(order)
        let tiles = bank.enumerated().map { Tile(id: $0.offset, word: $0.element, chosen: selected.contains($0.offset)) }
        self.bank = tiles
        answer = order.compactMap { tiles.indices.contains($0) ? tiles[$0] : nil }
    }
}

struct Learner: Codable, Equatable {
    var profile = SetupAnswers()
    var started = false
    var courses = [StudyLanguage: CourseTrack]()
    var language = StudyLanguage.french
    var activeDays = Set<Date>()
    var secondsByDay = [Date: Int]()
    var bonusPoints = 0
    var activityScores = [String: Int]()
    var muted = false
    var classicMap = false

    var track: CourseTrack {
        get { courses[language] ?? CourseTrack() }
        set { courses[language] = newValue }
    }
    var units: [MiniUnit] { MiniUnit.lessons(for: language) }
    var round: Round? { track.attempt }
    var score: Int { courses.values.map(\.points).reduce(0, +) + bonusPoints }
    var phrase: Phrase? {
        guard let n = round?.current else { return nil }
        return units[n / 10].phrases[n % 10]
    }
    var goal: Int { profile.goal ?? 5 }
    func seconds(on day: Date, calendar: Calendar = .current) -> Int {
        secondsByDay[calendar.startOfDay(for: day), default: 0]
    }

    mutating func start(_ answers: SetupAnswers) {
        guard let selected = answers.language else { return }
        language = selected
        profile = answers
        started = true
        classicMap = answers.version == .short
        if answers.route == .placement { beginPlacement() }
    }
    mutating func switchTo(_ target: StudyLanguage) {
        language = target
        profile.choose(target)
    }
    mutating func archiveAttempt() {
        guard let round else { return }
        if round.mode == .path || round.mode == .replay { track.pending[round.unit] = round }
        else if round.mode == .placement { track.placementAttempt = round }
        else if round.mode == .recall { track.savedRecall = round }
        else { track.practice = round }
        track.attempt = nil
    }

    @discardableResult mutating func begin(_ unit: Int) -> Bool {
        guard units.indices.contains(unit), unit <= track.unlocked, track.receipt == nil else { return false }
        if let round, round.unit == unit, [.path, .replay].contains(round.mode) { return true }
        archiveAttempt()
        if let pending = track.pending.removeValue(forKey: unit) { track.attempt = pending }
        else {
            let mode: Round.Mode = track.completed.contains(unit) ? .replay : .path
            track.attempt = Round(mode: mode, unit: unit, queue: units[unit].phrases.map(\.id))
        }
        return true
    }
    @discardableResult mutating func beginReview() -> Bool {
        guard track.receipt == nil, !track.missed.isEmpty || round?.mode == .review || track.practice?.mode == .review else { return false }
        if round?.mode == .review { return true }
        archiveAttempt()
        if track.practice?.mode == .review {
            track.attempt = track.practice
            track.practice = nil
        } else { track.attempt = Round(mode: .review, unit: 0, queue: track.missed.sorted()) }
        return true
    }
    @discardableResult mutating func beginPlacement() -> Bool {
        guard !track.hasPlaced, track.receipt == nil else { return false }
        if round?.mode == .placement { return true }
        archiveAttempt()
        if let paused = track.placementAttempt {
            track.attempt = paused
            track.placementAttempt = nil
        } else { track.attempt = Round(mode: .placement, unit: 0, queue: [0, 5, 13, 24, 31]) }
        return true
    }
    var choices: [Phrase] {
        guard let round else { return [] }
        let set = units[round.current / 10].phrases
        let n = round.current % 10
        return (0..<4).map { set[(n + $0) % 5] }
            .sorted { (($0.id * 13 + round.cursor * 7 + 5) % 17) < (($1.id * 13 + round.cursor * 7 + 5) % 17) }
    }
    var bank: [String] {
        guard let phrase else { return [] }
        let extra = units[phrase.id / 10].phrases[4].local
        var output = [extra] + Array(phrase.tiles.reversed())
        if output.count > 3 { output.swapAt(1, 3) }
        return output
    }
    var expected: String {
        guard let phrase else { return "" }
        return task == .translate ? phrase.english : phrase.local
    }
    var canCheck: Bool {
        guard let round, !round.nextAvailable, let phrase else { return false }
        if [.arrange, .hearAndArrange].contains(round.recallTasks?[phrase.id] ?? phrase.kind) { return round.tiles.count == phrase.tiles.count }
        return !round.selection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    mutating func answer(_ text: String) {
        guard let round, !round.nextAvailable else { return }
        track.attempt?.selection = String(text.prefix(120))
    }

    mutating func toggleTile(_ index: Int) {
        guard let phrase, var round, !round.nextAvailable, bank.indices.contains(index),
              [.arrange, .hearAndArrange].contains(round.recallTasks?[phrase.id] ?? phrase.kind) else { return }
        if let i = round.tiles.firstIndex(of: index) { round.tiles.remove(at: i) }
        else if round.tiles.count < phrase.tiles.count { round.tiles.append(index) }
        round.selection = round.tiles.map { bank[$0] }.joined(separator: " ")
        track.attempt = round
    }

    @discardableResult mutating func check(date: Date = Date(), calendar: Calendar = .current) -> Bool? {
        guard canCheck, var round else { return nil }
        let result = language.grade(round.selection, expected: expected)
        round.checked = result
        observe(&round, correct: result, on: date, calendar: calendar)
        if result {
            round.correct += 1
            if round.mode == .review { track.missed.remove(round.current) }
        } else {
            // A scheduled retry is local to this recall session. The
            // separate mistake list is repaired only in its own review.
            if round.mode != .recall { track.missed.insert(round.current) }
            round.mistakes.insert(round.current)
            if round.mode != .placement { round.queue.append(round.current) }
        }
        track.attempt = round
        return result
    }

    mutating func tick(_ seconds: Int = 1, date: Date = Date(), calendar: Calendar = .current) {
        guard (1...60).contains(seconds), round != nil else { return }
        track.attempt?.activeSeconds += seconds
        secondsByDay[calendar.startOfDay(for: date), default: 0] += seconds
    }

    @discardableResult mutating func advance(date: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard var round, round.nextAvailable, track.receipt == nil else { return false }
        if !round.isLast {
            round.cursor += 1
            round.clearAnswer()
            track.attempt = round
            return true
        }
        let points: Int
        switch round.mode {
        case .placement:
            let suggested = round.correct >= 4 ? 2 : round.correct >= 3 ? 1 : 0
            track.unlocked = max(track.unlocked, suggested)
            track.hasPlaced = true
            points = round.correct * 2
        case .path:
            track.completed.insert(round.unit)
            track.unlocked = min(units.count - 1, max(track.unlocked, round.unit + 1))
            points = 10 + (round.mistakes.isEmpty ? 5 : 0)
        case .replay: points = 5
        case .review: points = 3 * round.correct
        case .recall: points = round.recallCredit ?? 0
        }
        if points > 0 || (round.mode == .recall && round.correct > 0) {
            activeDays.insert(calendar.startOfDay(for: date))
        }
        track.points += points
        track.receipt = LessonReceipt(id: round.id, mode: round.mode, unit: round.unit,
                                      points: points, correct: round.correct, total: round.recorded,
                                      time: round.activeSeconds, unlocked: track.unlocked)
        track.attempt = nil
        return true
    }
    mutating func claim() { track.receipt = nil }

    func streak(now: Date = Date(), calendar c: Calendar = .current) -> Int {
        var date = c.startOfDay(for: now)
        let days = Set(activeDays.map { c.startOfDay(for: $0) })
        if !days.contains(date), let yesterday = c.date(byAdding: .day, value: -1, to: date) { date = yesterday }
        var n = 0
        while days.contains(date), let earlier = c.date(byAdding: .day, value: -1, to: date), earlier < date {
            n += 1
            date = earlier
        }
        return n
    }

    mutating func completeActivity(_ name: String, correct: Int, date: Date = Date(), calendar: Calendar = .current) {
        guard (0...5).contains(correct) else { return }
        // A finished practice session can score zero. Only a positive score
        // contributes XP or extends the learner’s streak.
        activityScores[name] = max(correct, activityScores[name, default: 0])
        guard correct > 0 else { return }
        bonusPoints += correct
        activeDays.insert(calendar.startOfDay(for: date))
    }
}
