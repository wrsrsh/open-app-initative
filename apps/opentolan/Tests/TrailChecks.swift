import Foundation

@main
enum TrailChecks {
    static func main() throws {
        let now = Date(timeIntervalSince1970:1_755_129_600)
        let day = SkyDiary.day(now)
        let tomorrow = SkyDiary.day(now.addingTimeInterval(86_400))
        var diary = SkyDiary(name:"Alex")
        func trail() -> QuestionTrail { QuestionTrail(diary,day:day) }

        precondition(trail().completed == 0 && trail().suggestion?.id == 0)
        let start = trail()
        diary.skip(start.steps[0].thread)
        precondition(trail().suggestion?.id == 1)
        let first = diary.send("Lanterns",to:start.steps[1].thread,at:now)!
        diary.finish(first)
        let detail = diary.send("And stars",to:start.steps[1].thread,at:now.addingTimeInterval(1))!
        diary.finish(detail)
        precondition(trail().completed == 1 && trail().suggestion?.id == 2)
        let second = diary.send("A late walk",to:start.steps[2].thread,at:now.addingTimeInterval(2))!
        diary.finish(second)
        precondition(trail().suggestion?.state == .skipped)
        let last = diary.send("A song",to:start.steps[0].thread,at:now.addingTimeInterval(3))!
        diary.finish(last)
        precondition(trail().completed == 3 && trail().suggestion?.id == 1)
        diary.setPrivate(first,true)
        precondition(trail().steps[1].concealed && trail().suggestion?.id == 2)
        diary.setPrivate(second,true)
        precondition(trail().suggestion?.id == 0)
        diary.setPrivate(last,true)
        precondition(trail().suggestion == nil)
        diary.remove(first)
        precondition(!trail().steps[1].concealed && trail().suggestion?.id == 1)
        diary.remove(detail)
        precondition(trail().completed == 2 && trail().suggestion?.state == .waiting)
        diary.skip(start.steps[1].thread)
        let save = try JSONEncoder().encode(diary)
        let copy = try JSONDecoder().decode(SkyDiary.self,from:save)
        let closed = QuestionTrail(copy,day:day)
        precondition(closed.completed == 2 && closed.suggestion?.state == .skipped)
        let fresh = QuestionTrail(copy,day:tomorrow)
        precondition(fresh.completed == 0 && fresh.steps.allSatisfy { $0.state == .waiting })
        precondition(Set(fresh.steps.map(\.thread)).isDisjoint(with:start.steps.map(\.thread)))
        diary.clearHistory()
        precondition(trail().completed == 0 && trail().level == 1)
        print("Daily trail passed distinct threads, skip order, privacy, removal, reloading and next day.")
    }
}
