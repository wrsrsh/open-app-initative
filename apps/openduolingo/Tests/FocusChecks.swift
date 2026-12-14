import Foundation

enum FocusChecks {
    static func run() throws {
        let guided = SetupAnswers().focusOptions
        precondition(guided == [.fun, .career, .routine, .conversation, .travel, .school, .other])
        for version in SetupAnswers.Version.allCases {
            var answers = SetupAnswers(version: version)
            let options = answers.focusOptions
            precondition(answers.focus == nil)
            precondition(Set(options).count == 7)
            for option in options {
                answers.toggle(option.rawValue)
                precondition(answers.focus == option)
                precondition(!option.tip.isEmpty && !option.icon.isEmpty)
                answers.toggle(option.rawValue)
                if version == .journey {
                    precondition(answers.focus == nil && answers.reasons.isEmpty)
                } else {
                    precondition(answers.reasons == [option.rawValue])
                }
            }
        }

        for mask in 0..<(1 << guided.count) {
            var forward = SetupAnswers()
            var reverse = SetupAnswers()
            let picks = guided.indices.filter { mask & (1 << $0) != 0 }.map { guided[$0] }
            for focus in picks { forward.toggle(focus.rawValue) }
            for focus in picks.reversed() { reverse.toggle(focus.rawValue) }
            precondition(forward.focus == reverse.focus)
            precondition((forward.focus == nil) == picks.isEmpty)
            if let selected = forward.focus { precondition(picks.contains(selected)) }
            let data = try JSONEncoder().encode(forward)
            let decoded = try JSONDecoder().decode(SetupAnswers.self, from: data)
            precondition(decoded == reverse && decoded.focus == reverse.focus)
        }
        var previous = SetupAnswers()
        previous.reasons = ["Keep my mind sharp"]
        precondition(previous.focus == .memory)
        previous.toggle("Connect with people")
        precondition(previous.focus == .conversation)
        previous.toggle("Connect with people")
        precondition(previous.focus == .memory)
        print("All three introduction styles and 128 guided choices passed local storage checks.")
    }
}
