import Foundation

@main
enum JournalChecks {
    static func main() throws {
        try datesAndReminders()
        history()
        try draftAndPrivacy()
        print("Passed journal date boundaries, sample history, private previews and local edits")
    }

    private static func datesAndReminders() throws {
        let leap = JournalDay(2024, 2, 29)
        precondition(leap.iso == "2024-02-29")
        precondition(leap.monthStart.days.count == 29 && leap.days.last == leap)
        precondition(leap.addingMonths(12).iso == "2025-02-28")
        precondition(JournalDay(2026, 12, 31).advanced(by: 1).iso == "2027-01-01")
        precondition(JournalDay(2024, 3, 1).sunday.iso == "2024-02-25")
        for identifier in ["America/New_York", "Pacific/Kiritimati", "Asia/Kolkata", "Pacific/Pago_Pago"] {
            var calendar = JournalDay.utc
            calendar.timeZone = TimeZone(identifier: identifier)!
            for day in [JournalDay(2024, 3, 10), JournalDay(2024, 11, 3), leap] {
                for hour in [0, 1, 3, 23] {
                    let local = DateComponents(year: day.year, month: day.month, day: day.day, hour: hour, minute: 59)
                    let instant = calendar.date(from: local)!
                    precondition(JournalDay(instant, in: calendar.timeZone) == day)
                    let tomorrow = calendar.date(byAdding: .day, value: 1, to: instant)!
                    precondition(JournalDay(tomorrow, in: calendar.timeZone) == day.advanced(by: 1))
                }
            }
        }
        var reminder = JournalReminder(id: "sample", label: "Example", hour: 7, minute: 30,
                                       endHour: 16, endMinute: 29, interval: 3)
        precondition(reminder.times == [7, 10, 13] && reminder.privateText && !reminder.enabled)
        reminder.endMinute = 30
        precondition(reminder.times == [7, 10, 13, 16])
        reminder.endHour = 7
        precondition(reminder.times.isEmpty)
        reminder.additionalHours = [23, 7, 5, 7]
        precondition(reminder.times == [5, 7, 23])
        var book = CycleBook()
        let day = DayEntry(tags: ["Calm"], note: "Synthetic entry", water: 3)
        book.set(day, on: leap)
        let bytes = try JSONEncoder().encode(book)
        var reopened = try JSONDecoder().decode(CycleBook.self, from: bytes)
        precondition(reopened.answer(leap) == day && reopened.answer(leap.advanced(by: 1)).isEmpty)
        reopened.set(DayEntry(), on: leap)
        precondition(reopened.entries.isEmpty)
    }

    private static func history() {
        let today = JournalDay(2026, 1, 3)
        let empty = CycleHistory(days: [], today: today)
        precondition(empty.runs.isEmpty && empty.nextStart == nil && !empty.estimated(today))
        precondition(empty.nthDay(today) == nil)
        var sample = CycleBook.examples(today: today)
        sample.periods.insert(today.ordinal + 1)
        let history = sample.history(on: today)
        precondition(history.lengths == [31, 31, 32])
        precondition(history.typical == 31 && history.typicalDuration == 5)
        precondition(history.recentVariation == 1 && history.nthDay(today) == 28)
        precondition(history.bleedingDay(today.advanced(by: -23)) == 5)
        precondition(history.bleedingDay(today.advanced(by: -22)) == nil)
        precondition(history.bleedingDay(today.advanced(by: 1)) == nil)
        precondition(history.nthDay(today.advanced(by: 1)) == nil)
        precondition(history.nextStart == today.advanced(by: 4))
        for offset in -1...110 {
            let date = today.advanced(by: offset)
            let inWindow = [4, 35, 66].contains { start in (start..<(start + 5)).contains(offset) }
            precondition(history.estimated(date) == inWindow)
        }
        sample.profile.adapt = false
        sample.profile.preferredLength = 26
        sample.profile.preferredDuration = 4
        let manual = sample.history(on: today)
        precondition(manual.typical == 26 && manual.typicalDuration == 4)
        precondition(!manual.estimated(today))
        precondition(CycleHistory.median([]) == nil && CycleHistory.median([32, 29]) == 31)
        let current = CycleHistory(days: [today.ordinal, today.ordinal - 1], today: today)
        precondition(current.runs.count == 1 && current.runs[0].count == 2 && current.typicalDuration == 5)
    }

    private static func draftAndPrivacy() throws {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        var invite = ExampleInvite(now: now)
        let fields: Set<String> = ["Cycle day", "Notes", "Reminders", "Location"]
        precondition(invite.preview(fields).isEmpty)
        precondition(!invite.pair(token: invite.id, typed: invite.code, now: now))
        invite.invite(at: now)
        var expired = invite
        precondition(!expired.pair(token: invite.id, typed: invite.code, now: invite.expires))
        precondition(expired.phase == .expired && expired.preview(fields).isEmpty)
        precondition(!invite.pair(token: UUID(), typed: invite.code, now: now))
        precondition(!invite.pair(token: invite.id, typed: "invalid", now: now))
        precondition(invite.pair(token: invite.id, typed: invite.code, now: now))
        precondition(invite.preview(fields) == ["Day 1", "Example reminder"])
        precondition(invite.preview(["Notes", "Location"]).isEmpty)

        var draft = LocalDraft(text: " A quiet morning ", hasPoll: true, question: "Which place?",
                               options: ["Café", " cafe "], topic: "General")
        precondition(!draft.valid)
        draft.options = ["Park", "  "]
        precondition(!draft.valid)
        draft.options = ["Park", " Café "]
        guard var post = draft.newPost(author: "Sample", day: JournalDay(2026, 1, 3)) else {
            preconditionFailure("Valid draft was rejected")
        }
        precondition(post.title == "A quiet morning" && post.options == ["Park", "Café"])
        post.vote(-1)
        post.vote(2)
        precondition(post.count == 0)
        post.vote(0)
        post.vote(1)
        precondition(post.votes == [0, 1] && post.choice == 1)
        post.vote(1)
        precondition(post.choice == nil && post.count == 0)
        post.archived = true
        post.vote(0)
        precondition(post.count == 0)
        let copy = try JSONDecoder().decode(LocalPost.self, from: JSONEncoder().encode(post))
        precondition(copy == post)
    }
}
