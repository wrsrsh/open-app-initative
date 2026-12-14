import Foundation

enum RecallChecks {
    private static func calendar(_ zone: String) -> Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = TimeZone(identifier: zone)!
        return result
    }

    static func run() throws {
        try schedule()
        try savedLesson()
        try archives()
        try allCourses()
    }

    private static func schedule() throws {
        let local = calendar("Asia/Tokyo")
        for flags in [[], ["-study-day", "1"], ["-study", "-study-day"], ["-study", "-study-day", "-1"],
                      ["-study", "-study-day", "366"], ["-study", "-study-day", "not a day"]] {
            precondition(StudyDay.sample(flags, calendar: local) == nil)
        }
        let early = StudyDay.sample(["-study", "-study-day", "0"], calendar: local)!
        let late = StudyDay.sample(["-study", "-study-day", "1"], calendar: local)!
        precondition(local.dateComponents([.day], from: early, to: late).day == 1)
        var count = 0
        for zone in ["UTC", "America/New_York", "Europe/Berlin", "Asia/Kolkata", "Australia/Sydney"] {
            let c = calendar(zone)
            for year in [2024, 2026] {
                let newYear = c.date(from: DateComponents(year: year, month: 1, day: 1, hour: 23, minute: 58))!
                for offset in stride(from: 0, to: 365, by: 3) {
                    var card = RecallRecord()
                    var day = c.date(byAdding: .day, value: offset, to: newYear)!
                    for (step, distance) in [1, 3, 7, 14, 30, 30].enumerated() {
                        let awarded = card.record(correct: true, eligible: step > 0, on: day, calendar: c)
                        precondition(awarded == (step > 0))
                        precondition(card.stage == min(step + 1, 5))
                        precondition(card.daysToReview(on: day, calendar: c) == distance)
                        let before = c.date(byAdding: .day, value: distance-1, to: day)!
                        let next = c.date(byAdding: .day, value: distance, to: day)!
                        let due = c.startOfDay(for: next)
                        precondition(card.nextDay == due)
                        precondition(card.daysToReview(on: before, calendar: c) == 1)
                        precondition(!card.record(correct: true, eligible: true, on: before, calendar: c))
                        precondition(card.nextDay == due && card.daysToReview(on: due, calendar: c) == 0)
                        day = next
                        count += 1
                    }
                    precondition(card.record(correct: true, eligible: true, on: day, calendar: c))
                    precondition(!card.record(correct: false, eligible: false, on: day, calendar: c))
                    precondition(card.stage == 0 && card.daysToReview(on: day, calendar: c) == 0)
                    precondition(!card.record(correct: true, eligible: true, on: day, calendar: c))
                    let tomorrow = card.nextDay
                    precondition(!card.record(correct: false, eligible: false, on: newYear, calendar: c))
                    precondition(card.nextDay == tomorrow)
                }
            }
        }
        print("Checked \(count) spacing intervals across leap years, local midnights, daylight saving transitions and repeat credit")
    }

    private static func savedLesson() throws {
        let c = calendar("Europe/Paris")
        let day = c.date(from: DateComponents(year: 2026, month: 10, day: 24, hour: 12))!
        let next = c.date(byAdding: .day, value: 1, to: day)!
        var learner = Learner()
        learner.language = .french
        precondition(!learner.beginRecall(on: day, calendar: c))
        precondition(learner.begin(0))
        for answer in ["café", "bread"] {
            learner.answer(answer)
            precondition(learner.check(date: day, calendar: c) == true)
            precondition(learner.check(date: day, calendar: c) == nil)
            precondition(learner.advance(date: day, calendar: c))
        }
        learner.answer("eau")
        let lesson = learner.round!
        precondition(learner.library(on: day, calendar: c).map(\.id) == [0, 1])
        precondition(learner.library(query: " CAFE ", on: day, calendar: c).map(\.id) == [0])
        precondition(learner.library(query: "bread", on: day, calendar: c).map(\.id) == [1])
        precondition(learner.library(query: "coffee", on: day, calendar: c).map(\.id) == [0])
        precondition(learner.library(.due, on: day, calendar: c).isEmpty)
        precondition(!learner.toggleSaved(6, in: .french))
        precondition(!learner.toggleSaved(0, in: .spanish))
        precondition(learner.toggleSaved(0, in: .french))
        precondition(learner.library(.saved, on: day, calendar: c).map(\.id) == [0])
        let originalDate = learner.track.words[0]!.nextDay
        learner = try CourseChecks.copy(learner)
        learner.switchTo(.german)
        precondition(learner.library(on: day).isEmpty && !learner.toggleSaved(0, in: .french))
        learner.switchTo(.french)

        precondition(learner.beginRecall(.saved, on: day, calendar: c))
        precondition(learner.task == .translate && learner.expected == "coffee")
        learner.answer("coffee")
        precondition(learner.check(date: day, calendar: c) == true)
        precondition(learner.advance(date: day, calendar: c))
        precondition(learner.streak(now: day, calendar: c) == 1)
        precondition(learner.track.receipt?.points == 0 && learner.track.words[0]?.nextDay == originalDate)
        precondition(!learner.beginRecall(on: next, calendar: c))
        learner.claim()
        precondition(learner.begin(0) && learner.round == lesson)

        precondition(learner.beginRecall(on: next, calendar: c) && learner.round?.queue == [0, 1])
        learner.answer("bread")
        precondition(learner.check(date: next, calendar: c) == false)
        let suspended = learner.round!
        precondition(learner.begin(0) && learner.round == lesson)
        learner = try CourseChecks.copy(learner)
        precondition(learner.beginRecall(.saved, on: next, calendar: c) && learner.round == suspended)
        precondition(learner.advance(date: next, calendar: c))
        precondition(learner.task == .picture && learner.expected == "pain")
        learner.answer("pain")
        precondition(learner.check(date: next, calendar: c) == true)
        precondition(learner.advance(date: next, calendar: c) && learner.round!.retry)
        learner.answer("coffee")
        precondition(learner.check(date: next, calendar: c) == true)
        precondition(learner.advance(date: next, calendar: c))
        let result = learner.track.receipt!
        precondition(result.correct == 2 && result.total == 3 && result.points == 2)
        learner = try CourseChecks.copy(learner)
        precondition(learner.track.receipt == result && !learner.advance(date: next, calendar: c))
        learner.claim()
        precondition(learner.streak(now: next, calendar: c) == 2)
        precondition(learner.score == 2 && learner.track.completed.isEmpty && learner.track.unlocked == 0)
        precondition(learner.library(.due, on: next, calendar: c).isEmpty)
        precondition(learner.library(on: next, calendar: c).map(\.days) == [1, 3])
        precondition(learner.begin(0) && learner.round == lesson && learner.round?.selection == "eau")
        precondition(learner.toggleSaved(0, in: .french) && learner.library(.saved, on: next).isEmpty)
        print("Verified search, bookmarks, course isolation, retained lesson, retry, early practice, receipt and single award")
    }

    private static func archives() throws {
        var old = Learner()
        old.track.completed = [0,1]
        old.track.missed = [24]
        var partial = Round(mode: .path, unit: 3, queue: [30, 31, 32])
        partial.checked = true
        old.track.pending[3] = partial
        let data = try JSONEncoder().encode(old)
        precondition(!String(decoding: data, as: UTF8.self).contains("notebook"))
        var app = try JSONDecoder().decode(Learner.self, from: data)
        let day = Date()
        let recovered = app.library(on: day)
        precondition(recovered.count == 16 && recovered.contains { $0.id == 30 } && !recovered.contains { $0.id == 31 })
        precondition(recovered.allSatisfy { $0.record.attempts == 0 && $0.record.lastSeen == nil })
        precondition(app.beginReview())
        let missed = app.round
        precondition(app.beginRecall(on: day))
        let memory = app.round
        precondition(app.beginPlacement())
        let placement = app.round
        app = try CourseChecks.copy(app)
        precondition(app.beginRecall(on: day) && app.round == memory)
        precondition(app.beginReview() && app.round == missed)
        precondition(app.beginPlacement() && app.round == placement)
        precondition(app.track.pending[3] == partial)
    }

    private static func allCourses() throws {
        let c = calendar("UTC")
        var prompts = 0
        for language in StudyLanguage.allCases {
            var app = Learner()
            app.switchTo(language)
            app.track.completed = Set(0..<6)
            var date = Date(timeIntervalSince1970: 1_774_587_200)
            for wait in [0, 1, 3, 7] {
                date = c.date(byAdding: .day, value: wait, to: date)!
                var seen = Set<Int>()
                while app.beginRecall(on: date, calendar: c) {
                    precondition(app.round!.queue.count <= Learner.recallLength)
                    while let attempt = app.round {
                        precondition(seen.insert(attempt.current).inserted)
                        if [.arrange, .hearAndArrange].contains(app.task!) {
                            for token in app.phrase!.tiles {
                                let index = app.bank.indices.first { app.bank[$0] == token && !app.round!.tiles.contains($0) }!
                                app.toggleTile(index)
                            }
                        } else {
                            if app.task != .write { precondition(app.choices.contains { $0.id == attempt.current }) }
                            app.answer(app.expected)
                        }
                        precondition(app.check(date: date, calendar: c) == true)
                        precondition(app.advance(date: date, calendar: c))
                        prompts += 1
                    }
                    app.claim()
                }
                precondition(seen.count == 42 && app.library(.due, on: date, calendar: c).isEmpty)
                app = try CourseChecks.copy(app)
            }
            precondition(app.score == 42 * 4 * 2)
        }
        print("Completed \(prompts) scheduled prompts across seven courses, including listening, spelling and ordered sentences")
    }
}
