import Foundation

@main
struct CourseChecks {
    static func main() throws {
        ContentChecks.check()
        PictureChecks.check()
        try TeachingChecks.run()
        try RecallChecks.run()
        try FocusChecks.run()
        BonusChecks.check()
        var transition = Learner()
        transition.language = .french
        precondition(transition.beginPlacement())
        transition.answer(transition.expected)
        precondition(transition.check() == true && transition.advance())
        precondition(transition.phrase?.id == 5)
        for index in [5, 4, 1, 2, 3] { transition.toggleTile(index) }
        precondition(transition.check() == true)
        let leaving = WordChoices(bank: transition.bank, order: transition.round!.tiles)
        let sentence = transition.round!.selection
        precondition(transition.advance() && transition.phrase?.id == 13)
        let arriving = WordChoices(bank: transition.bank, order: transition.round!.tiles)
        precondition(arriving.answer.isEmpty && arriving.bank.count < leaving.bank.count)
        precondition(leaving.answer.map(\.word).joined(separator: " ") == sentence)
        precondition(leaving.answer.map(\.id) == [5, 4, 1, 2, 3])
        precondition(leaving.bank.filter(\.chosen).count == 5)
        let repeats = WordChoices(bank: ["a", "b", "a"], order: [2, 1, 0, 3, -1])
        precondition(repeats.answer.map(\.id) == [2, 1, 0])
        var profile = SetupAnswers()
        profile.choose(.french)
        profile.knowledge = 1
        profile.goal = 10
        profile.toggle("Travel")
        profile.toggle("For fun")
        profile.toggle("Travel")
        precondition(profile.reasons == ["For fun"])
        profile.choose(.german)
        precondition(profile.knowledge == nil && profile.goal == 10)
        profile.choose(.french)
        profile.route = .fresh
        var app = Learner()
        app.start(profile)
        precondition(app.started && app.language == .french && !app.begin(1))
        let c = Calendar(identifier: .gregorian)
        let day = Date(timeIntervalSince1970: 1_774_587_200)
        let nextDay = c.date(byAdding: .day, value: 1, to: day)!
        let later = c.date(byAdding: .day, value: 4, to: day)!
        precondition(app.begin(0))
        let first = app.round!.id
        precondition(app.check() == nil && !app.advance())
        app.answer("incorrect")
        precondition(app.check() == false && app.check() == nil)
        precondition(app.track.missed == [0])
        app.answer("café")
        precondition(app.round?.selection == "incorrect")
        precondition(app.advance(date: day))
        app.tick(8, date: day)
        app.switchTo(.japanese)
        precondition(app.round == nil && app.track.unlocked == 0)
        app.switchTo(.french)
        precondition(app.round?.id == first && app.round?.cursor == 1)
        app = try copy(app)
        clear(&app, day: day)
        precondition(app.track.receipt?.id == first && app.track.receipt?.total == 8)
        precondition(app.score == 10 && app.track.unlocked == 1 && app.streak(now: day) == 1)
        precondition(app.seconds(on: day) == 8)
        precondition(!app.advance(date: day))
        app = try copy(app)
        precondition(!app.begin(1) && app.track.receipt?.points == 10)
        app.claim()
        app.claim()
        precondition(app.begin(0) && app.round?.mode == .replay)
        let lastID = app.round!.id
        app.answer(app.expected)
        precondition(app.check() == true && app.advance(date: day))
        precondition(app.beginReview())
        let reviewID = app.round!.id
        app.answer(app.expected)
        precondition(app.check() == true && app.track.missed.isEmpty)
        app = try copy(app)
        precondition(app.beginReview() && app.round?.checked == true)
        precondition(app.beginPlacement())
        let placementID = app.round!.id
        precondition(app.begin(0) && app.round?.id == lastID)
        precondition(app.beginReview() && app.round?.id == reviewID)
        precondition(app.advance(date: nextDay))
        precondition(app.track.missed.isEmpty && app.track.receipt?.points == 3 && app.streak(now: nextDay) == 2)
        app.claim()
        precondition(!app.beginReview() && app.begin(0))
        precondition(app.round?.id == lastID && app.round?.cursor == 1)
        clear(&app, day: nextDay)
        precondition(app.track.receipt?.points == 5 && app.score == 18)
        precondition(app.streak(now: later) == 0)
        app.claim()
        precondition(app.beginPlacement() && app.round?.id == placementID)
        clear(&app, day: later)
        precondition(app.track.unlocked == 2 && app.streak(now: later) == 1)
        app.claim()
        precondition(!app.beginPlacement())
        for language in StudyLanguage.allCases {
            app.switchTo(language)
            for unit in app.units {
                precondition(app.begin(unit.id))
                clear(&app, day: later)
                app.claim()
            }
            precondition(app.track.completed.count == app.units.count)
            precondition(app.track.unlocked == 5 && !app.begin(6))
        }
        let restored = try copy(app)
        precondition(restored == app && app.courses.count == 7)
        let xp = app.score
        app.completeActivity("Math", correct: 0, date: later)
        app.completeActivity("Math", correct: 6, date: later)
        precondition(app.score == xp)
        app.completeActivity("Math", correct: 5, date: later)
        precondition(app.score == xp + 5 && app.activityScores["Math"] == 5)
        print("All 42 lessons, retries, review, partial saves, XP, placement and streak checks passed")
    }
    static func copy(_ app: Learner) throws -> Learner {
        try JSONDecoder().decode(Learner.self, from: JSONEncoder().encode(app))
    }
    static func clear(_ app: inout Learner, day: Date) {
        var guardCount = 0
        while let round = app.round {
            guardCount += 1
            precondition(guardCount < 15)
            let prompt = app.phrase!
            let id = round.current
            if [.arrange, .hearAndArrange].contains(prompt.kind) {
                app.toggleTile(0)
                precondition(!app.canCheck)
                app.toggleTile(0)
                for text in prompt.tiles {
                    let i = app.bank.indices.first { app.bank[$0] == text && !app.round!.tiles.contains($0) }!
                    app.toggleTile(i)
                }
            } else {
                precondition(app.choices.contains { $0.id == id })
                app.answer(app.expected)
            }
            precondition(app.canCheck)
            precondition(app.check() == true && app.check() == nil)
            precondition(app.advance(date: day) && !app.advance(date: day))
        }
    }
}
