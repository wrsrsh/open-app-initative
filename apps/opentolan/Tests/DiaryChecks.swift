import Foundation

@main
enum DiaryChecks {
    static func main() throws {
        var start = Arrival()
        precondition(start.forward() && start.forward())
        precondition(start.step == .name && !start.forward())
        start.name = "  Alex "
        precondition(start.displayName == "Alex" && start.forward())
        start.phone = "123"
        precondition(!start.valid)
        start.phone = "000-000-0000"
        precondition(!start.forward() && start.error != nil)
        start.phone = "(202) 555-0143"
        precondition(start.forward())
        start.code = "111"
        precondition(!start.forward())
        start.code = "111111"
        precondition(!start.forward() && start.error != nil)
        start.code = Arrival.verification
        precondition(start.forward())
        start.age = 17
        precondition(!start.valid && start.error != nil)
        start.age = 18
        start.back()
        precondition(start.step == .code && start.forward() && start.age == 18)
        start.age = 100
        precondition(start.forward() && start.step == .greeting)
        for _ in 0..<4 { precondition(start.forward()) }
        precondition(start.step == .ready && !start.forward())

        let now = Date(timeIntervalSince1970: 1_755_129_600)
        let today = SkyDiary.day(now)
        let next = SkyDiary.day(now.addingTimeInterval(86_400))
        var book = SkyDiary(name: start.displayName)
        precondition(book.send("   ") == nil)
        let id = book.send("  I walked in the park. ", at: now)!
        precondition(book.waiting == id && book.send("twice") == nil)
        book.interrupt()
        precondition(book.finish(id) == nil && book.retry(id) && !book.retry(id))
        precondition(book.finish(id)?.contains("sound") == true && book.finish(id) == nil)
        precondition(book.notes.count == 1 && book.notes[0].text == "I walked in the park.")
        precondition(book.remember(id, as: "Park") && book.remember(id, as: "Lake trail"))
        precondition(book.memories.count == 1 && book.memories[0].memory == "Lake trail")
        book.setPrivate(id, true)
        precondition(book.memories.isEmpty && !book.remember(id, as: "Park"))
        book.setPrivate(id, false)
        precondition(book.memories.isEmpty && book.remember(id, as: "Walking"))
        book.forget(id)
        precondition(book.memories.isEmpty)
        let thread = SkyDiary.prompt(day: today, index: 0)
        book.skip(thread)
        precondition(book.skipped.contains(thread) && !book.answered(thread))
        precondition(SkyDiary.label(thread) == SkyDiary.question(day: today, index: 0))
        let answer = book.send("A short conversation", to: thread, at: now)!
        book.skip(thread)
        precondition(book.skipped.isEmpty && book.answered(thread))
        precondition(!book.answered(SkyDiary.prompt(day: next, index: 0)))
        book.interrupt()
        precondition(book.retry(answer))
        book.interrupt()
        precondition(!book.retry(answer))
        book.setIntention("A long walk", day: next)
        book.setIntention("  A short walk   ", day: next)
        precondition(book.daily == [next, today] && book.intentions[next] == "A short walk")
        book.selectedDay = today
        book.habitat = .lagoon
        let encoded = try JSONEncoder().encode(book)
        precondition(!String(decoding: encoded, as: UTF8.self).contains(Arrival.verification))
        var restored = try JSONDecoder().decode(SkyDiary.self, from: encoded)
        precondition(restored == book)
        restored.remove(answer)
        restored.remove(id)
        precondition(restored.selectedDay == nil && restored.daily == [next])
        restored.clearHistory()
        precondition(restored.daily.isEmpty && restored.name == "Alex" && restored.habitat == .lagoon)
        print("Arrival, interrupted delivery, private memory, daily prompts and restoration passed")
    }
}
