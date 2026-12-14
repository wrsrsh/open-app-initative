import Foundation

/// Each interval starts on the local calendar day of a successful, due
/// answer. Seeing the same card again before then doesn't advance its stage.
struct RecallRecord: Codable, Equatable {
    static let intervals = [1, 3, 7, 14, 30]
    private(set) var stage = 0
    private(set) var attempts = 0
    private(set) var correct = 0
    private(set) var lastSeen: Date?
    private(set) var nextDay: Date?
    private(set) var lastReward: Date?
    var saved = false

    func daysToReview(on date: Date, calendar: Calendar = .current) -> Int {
        guard let nextDay else { return 0 }
        let today = calendar.startOfDay(for: date)
        let target = calendar.startOfDay(for: nextDay)
        return max(0, calendar.dateComponents([.day], from: today, to: target).day ?? 0)
    }

    /// Return whether this first-try recall earned credit. Wrong answers
    /// reset the spacing, but they can't erase an earlier award on that day.
    mutating func record(correct passed: Bool, eligible: Bool, on date: Date, calendar: Calendar) -> Bool {
        attempts += 1
        if passed { correct += 1 }
        let day = calendar.startOfDay(for: date)
        // A clock rollback cannot replay a previously credited date.
        if let lastSeen, day < calendar.startOfDay(for: lastSeen) { return false }
        lastSeen = day
        if !passed {
            stage = 0
            nextDay = day
            return false
        }
        guard daysToReview(on: day, calendar: calendar) == 0 else { return false }
        stage = min(Self.intervals.count, max(1, stage + 1))
        nextDay = calendar.date(byAdding: .day, value: Self.intervals[stage - 1], to: day)
        guard eligible else { return false }
        if let lastReward, calendar.startOfDay(for: lastReward) >= day { return false }
        lastReward = day
        return true
    }

    func task(for phrase: Phrase) -> Challenge {
        if phrase.tiles.count > 1 && phrase.id % 10 >= 5 {
            return stage >= 2 ? .hearAndArrange : .arrange
        }
        if stage >= 3 { return .write }
        if stage == 2 { return .listen }
        return phrase.kind == .translate ? .picture : .translate
    }
}

enum WordScope: String, CaseIterable, Identifiable {
    case all = "All"
    case due = "Due"
    case saved = "Saved"
    var id: Self { self }
}

struct WordCard: Identifiable {
    let phrase: Phrase
    let record: RecallRecord
    let days: Int
    var id: Int { phrase.id }
    var dueText: String {
        switch days {
        case 0: "Due today"
        case 1: "Tomorrow"
        default: "In \(days) days"
        }
    }
}

extension CourseTrack {
    /// Older local profiles only identify completed, missed and answered
    /// prompts. Make these available without inventing their grades or dates.
    var words: [Int: RecallRecord] {
        get {
            if let notebook { return notebook }
            var ids = missed
            for unit in completed where (0..<6).contains(unit) {
                for offset in 0...6 { ids.insert(unit * 10 + offset) }
            }
            let paused = [attempt, practice, placementAttempt].compactMap { $0 } + Array(pending.values)
            for run in paused {
                ids.formUnion(run.queue.prefix(max(0, run.recorded)))
            }
            return Dictionary(uniqueKeysWithValues: ids.map { ($0, RecallRecord()) })
        }
        set { notebook = newValue }
    }

    var hasRecall: Bool { attempt?.mode == .recall || savedRecall != nil }
}

extension Learner {
    static let recallLength = 5

    var task: Challenge? {
        guard let round, let phrase else { return nil }
        return round.recallTasks?[round.current] ?? phrase.kind
    }

    func library(_ scope: WordScope = .all, query: String = "", on date: Date,
                 calendar: Calendar = .current) -> [WordCard] {
        let records = track.words
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        var cards: [WordCard] = []
        for unit in units {
            for phrase in unit.phrases {
                guard let record = records[phrase.id] else { continue }
                let days = record.daysToReview(on: date, calendar: calendar)
                if scope == .saved && !record.saved { continue }
                if scope == .due && days > 0 { continue }
                if !search.isEmpty && ![phrase.english, phrase.display, unit.title].contains(where: {
                    $0.range(of: search, options: [.caseInsensitive, .diacriticInsensitive]) != nil
                }) { continue }
                cards.append(WordCard(phrase: phrase, record: record, days: days))
            }
        }
        // Oldest due first, then less secure items. Ties remain in course order.
        return cards.sorted { left, right in
            let a = left.record.nextDay ?? .distantPast
            let b = right.record.nextDay ?? .distantPast
            if a != b { return a < b }
            if left.record.stage != right.record.stage { return left.record.stage < right.record.stage }
            if left.days > 0, left.record.attempts != right.record.attempts {
                return left.record.attempts < right.record.attempts
            }
            return left.id < right.id
        }
    }

    @discardableResult mutating func toggleSaved(_ id: Int, in course: StudyLanguage) -> Bool {
        guard course == language, var record = track.words[id] else { return false }
        record.saved.toggle()
        track.words[id] = record
        return true
    }

    @discardableResult mutating func beginRecall(_ scope: WordScope = .due, query: String = "",
                                                 on date: Date, calendar: Calendar = .current) -> Bool {
        guard track.receipt == nil else { return false }
        if round?.mode == .recall { return true }
        if let saved = track.savedRecall {
            archiveAttempt()
            track.attempt = saved
            track.savedRecall = nil
            return true
        }
        let chosen = library(scope, query: query, on: date, calendar: calendar).prefix(Self.recallLength)
        guard !chosen.isEmpty else { return false }
        var study = Round(mode: .recall, unit: chosen[0].id / 10, queue: chosen.map(\.id))
        study.recallEligible = Set(chosen.filter { $0.days == 0 }.map(\.id))
        study.recallTasks = Dictionary(uniqueKeysWithValues: chosen.map { ($0.id, $0.record.task(for: $0.phrase)) })
        study.recallCredit = 0
        archiveAttempt()
        track.attempt = study
        return true
    }

    mutating func observe(_ run: inout Round, correct: Bool, on date: Date, calendar: Calendar) {
        let id = run.current
        var record = track.words[id] ?? RecallRecord()
        let eligible = run.mode == .recall && run.recallEligible?.remove(id) != nil
        let earned = record.record(correct: correct, eligible: eligible, on: date, calendar: calendar)
        if earned { run.recallCredit = (run.recallCredit ?? 0) + 2 }
        track.words[id] = record
    }
}

/// Optional clock for the existing isolated study profile. The ordinary
/// course uses the device clock, and no app code changes system settings.
enum StudyDay {
    static func sample(_ arguments: [String], calendar: Calendar = .current) -> Date? {
        guard arguments.contains("-study"),
              let i = arguments.firstIndex(of: "-study-day"),
              arguments.indices.contains(i + 1),
              let day = Int(arguments[i + 1]), (0...365).contains(day),
              let start = calendar.date(from: DateComponents(year: 2026, month: 1, day: 15, hour: 12))
        else { return nil }
        return calendar.date(byAdding: .day, value: day, to: start)
    }
}
