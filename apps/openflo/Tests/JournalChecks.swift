import Foundation

@main
enum JournalChecks {
    static func main() throws {
        try datesAndReminders()
        history()
        try draftAndPrivacy()
        try conversationVisibility()
        try lessonTimingAndBookmarks()
        readingSearch()
        print("Passed title, section, body and topic matching with stable section indices")
        print("Passed transcript boundaries, independent lesson positions and replay checks")
        print("Passed reply targeting, blocked profiles, filtered counts and restoration")
        print("Passed journal date boundaries, sample history, private previews and local edits")
    }

    private static func readingSearch() {
        let sections = [
            ("Opening a notebook", "Find the blue pencil in the drawer."),
            ("Where to start", "Write about an evening at a café with a blue door."),
            ("A blank page", "Look for the date in the corner.")
        ]
        func match(_ text: String) -> ReadingQuery.Match? {
            ReadingQuery(text).match(title: "A quiet afternoon", summary: "Notes in the garden",
                                     topic: "Drawing", sections: sections)
        }
        precondition(match(" quiet ") == .init(field: .title, section: nil))
        precondition(match("notebook") == .init(field: .heading, section: 0))
        precondition(match("  CAFE \n with  ") == .init(field: .body, section: 1))
        precondition(match("date in") == .init(field: .body, section: 2))
        precondition(match("garden") == .init(field: .summary, section: nil))
        precondition(match("drawing") == .init(field: .topic, section: nil))
        precondition(match("afternoon notes") == nil && match("page look") == nil)
        precondition(match("\n  ") == nil && match("unlisted") == nil)
        precondition(ReadingQuery("blue").matchingSections(in: sections) == [0, 1])
        precondition(ReadingQuery("a blank").matchingSections(in: sections) == [2])
        precondition(ReadingQuery("").matchingSections(in: sections) == [0, 1, 2])
        precondition(ReadingQuery("blue").matchingSections(in: []).isEmpty)
    }

    private static func lessonTimingAndBookmarks() throws {
        let clip = LessonTimeline(seconds: 24, sectionCount: 3)
        precondition(clip.start(of: 0) == 0 && clip.start(of: 1) == 8 && clip.start(of: 2) == 16)
        precondition(clip.start(of: -1) == nil && clip.start(of: 3) == nil)
        precondition(clip.section(at: 7.999) == 0 && clip.section(at: 8) == 1)
        precondition(clip.section(at: 15.999) == 1 && clip.section(at: 16) == 2)
        precondition(clip.section(at: 24) == 2 && clip.section(at: 27) == 2)
        precondition(clip.section(at: -1) == 0 && clip.section(at: .nan) == nil)
        precondition(clip.clock(8) == "00:08" && clip.clock(24.1) == "00:24")
        precondition(clip.clock(.infinity) == "00:00")
        let empty = LessonTimeline(seconds: 0, sectionCount: 0)
        precondition(empty.section(at: 0) == nil && empty.start(of: 0) == nil)

        var profile = JournalPreferences()
        precondition(profile.lessonBookmark("A", in: clip).label(in: clip) == "Not started")
        profile.rememberLesson("A", in: clip, time: 8, completed: false)
        profile.rememberLesson("B", in: clip, time: 15.75, completed: false)
        let data = try JSONEncoder().encode(profile)
        profile = try JSONDecoder().decode(JournalPreferences.self, from: data)
        let other = profile.lessonBookmark("B", in: clip)
        precondition(other.position == 15.75 && !other.watched)
        precondition(profile.lessonBookmark("A", in: clip).label(in: clip) == "Resume from 00:08")
        profile.rememberLesson("A", in: clip, time: .nan, completed: false)
        precondition(profile.lessonBookmark("A", in: clip).position == 8)
        profile.rememberLesson("A", in: clip, time: 24, completed: true)
        precondition(profile.lessonBookmark("A", in: clip) == LessonBookmark(position: 0, watched: true))
        precondition(profile.lessonProgress?["A"] == nil && profile.finished == ["A"])
        profile.rememberLesson("A", in: clip, time: 16, completed: false)
        precondition(profile.lessonBookmark("A", in: clip).label(in: clip) == "Watched · Resume from 00:16")
        profile.rememberLesson("A", in: clip, time: 0.25, completed: false)
        precondition(profile.lessonBookmark("A", in: clip).label(in: clip) == "Watched")
        precondition(profile.lessonBookmark("B", in: clip) == other)
        profile.lessonProgress?["A"] = 90
        precondition(profile.lessonBookmark("A", in: clip).position == 0)
    }

    private static func conversationVisibility() throws {
        let first = LocalReply(author: "Maple", text: "Café table")
        let child = LocalReply(author: "Oak", text: "Blue bookmark", parent: first.id, own: true)
        let leaf = LocalReply(author: "Elm", text: "Red marker", parent: child.id)
        let hidden = LocalReply(author: "Birch", text: "Hidden notebook", hidden: true)
        let other = LocalReply(author: "Pine", text: "Notebook", parent: UUID())
        let post = LocalPost(id: "reading", topic: "Books", author: "Aster", title: "Cafe table",
                             text: "Morning stories", comments: [first, child, leaf, hidden, other])
        var book = CycleBook()
        book.posts = [post]
        func hits(_ value: String) -> [ConversationMatch] { book.conversations(matching: ConversationTerm(value)) }

        precondition(hits(" ... ").isEmpty && hits("hidden").isEmpty)
        precondition(hits("table morning").isEmpty, "Search must not join words across fields")
        let unfiltered = post.visibleReplies(muting: nil)
        precondition(unfiltered.map(\.id) == [first.id, child.id, leaf.id, other.id])
        precondition(unfiltered[2].parent == first.id && unfiltered.last?.parent == nil)
        precondition(hits("cafe-table").first?.matchingReplies.map(\.id) == [first.id])
        precondition(hits("book mark").first?.matchingReplies.map(\.id) == [child.id])
        precondition(hits("notebook").first?.matchingReplies.map(\.id) == [other.id])
        precondition(hits("Books").first?.visibleCount == 4)

        book.mutedAuthors = [first.author]
        let onlyTitle = hits("CAFE table")
        precondition(onlyTitle.first?.matchingReplies.isEmpty == true && onlyTitle.first?.visibleCount == 3)
        let orphan = hits("Blue bookmark").first?.matchingReplies.first
        precondition(orphan?.id == child.id && orphan?.parent == nil)
        precondition(hits("red marker").first?.matchingReplies.first?.parent == child.id)
        precondition(book.posts == [post], "Blocking must leave saved relationships untouched")
        let bytes = try JSONEncoder().encode(book)
        book = try JSONDecoder().decode(CycleBook.self, from: bytes)
        precondition(hits("cafe").first?.matchingReplies.isEmpty == true)
        book.mutedAuthors?.remove(first.author)
        precondition(hits("blue").first?.matchingReplies.first?.parent == first.id)
        book.localHideReasons[post.id] = "Hidden"
        precondition(hits("books").isEmpty)
        book.localHideReasons.removeValue(forKey: post.id)
        book.muted.insert(post.topic)
        precondition(hits("Blue bookmark").isEmpty)
        book.muted.remove(post.topic)
        book.mutedAuthors = [post.author]
        precondition(hits("Blue bookmark").isEmpty)
        book.mutedAuthors = nil
        precondition(hits("Blue bookmark").first?.id == post.id)

        var broken = post
        broken.comments[0].parent = child.id
        precondition(broken.visibleReplies(muting: nil).allSatisfy { $0.parent == nil })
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
