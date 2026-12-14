import Foundation

/// Build the day from the same thread IDs used by chat and the journal.
/// Suggestions never quote a message and never reopen a private thread.
struct QuestionTrail {
    struct Step: Identifiable {
        enum State { case waiting, skipped, answered }
        let id: Int
        let thread: String
        let question: String
        let state: State
        let concealed: Bool
        let lastReply: Date?
    }

    let steps: [Step]
    var completed: Int { steps.filter { $0.state == .answered }.count }
    var level: Int { min(steps.count,completed + 1) }

    init(_ diary: SkyDiary, day: String) {
        steps = (0..<3).map { index in
            let thread = SkyDiary.prompt(day:day,index:index)
            let turns = diary.notes.filter { $0.thread == thread }
            let status: Step.State = !turns.isEmpty ? .answered
                : diary.skipped.contains(thread) ? .skipped : .waiting
            return Step(id:index,thread:thread,question:SkyDiary.label(thread),state:status,
                        concealed:turns.contains(where:\.isPrivate),lastReply:turns.last?.created)
        }
    }

    var suggestion: Step? {
        if let fresh = steps.first(where: { $0.state == .waiting }) { return fresh }
        if let skipped = steps.first(where: { $0.state == .skipped }) { return skipped }
        return steps.filter { !$0.concealed }.min {
            ($0.lastReply ?? .distantPast) < ($1.lastReply ?? .distantPast)
        }
    }
}
