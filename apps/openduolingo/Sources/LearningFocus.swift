/// The raw text is the learner’s original local choice. Store the value, never a row index.
enum LearningFocus: String, CaseIterable {
    case fun = "Just for fun"
    case career = "Boost my career"
    case conversation = "Connect with people"
    case routine = "Spend time productively"
    case school = "Support my education"
    case travel = "Prepare for travel"
    case culture = "Culture"
    case memory = "Keep my mind sharp"
    case other = "Other"

    var shortTitle: String {
        switch self {
        case .career: "Job opportunities"
        case .conversation: "Friends and family"
        case .school: "School"
        case .memory: "Brain training"
        case .travel: "Travel"
        default: rawValue
        }
    }

    var icon: String {
        switch self {
        case .fun: "🎉"
        case .career: "💼"
        case .conversation: "💬"
        case .routine: "⏱️"
        case .school: "📚"
        case .travel: "✈️"
        case .culture: "🎨"
        case .memory: "🧠"
        case .other: "✨"
        }
    }

    var response: String {
        switch self {
        case .fun: "Let’s play with new words!"
        case .career: "Let’s practice introductions!"
        case .conversation: "Let’s get ready to chat!"
        case .routine: "A short lesson fits a busy day!"
        case .school: "Let’s build study habits!"
        case .travel: "Let’s get ready for a trip!"
        case .culture: "Let’s explore something new!"
        case .memory: "Let’s see what sticks!"
        case .other: "Let’s find what works for you!"
        }
    }

    /// A specific activity a learner can do with the vocabulary in every course.
    var tip: String {
        switch self {
        case .fun: "Pick a picture and say its name before you tap it."
        case .career: "Picture a café meeting at work. Practice ordering coffee for a colleague."
        case .conversation: "Listen to a sentence, then say it as if you were talking to a friend."
        case .routine: "Try a short review after breakfast or on your way to class."
        case .school: "Write a new word on paper, cover it, then spell it from memory."
        case .travel: "Imagine you’re in a café. Say what you’d like to order."
        case .culture: "Find a word from today’s lesson in a song or a story."
        case .memory: "Close your eyes after a lesson and recall three words."
        case .other: "Save a word that interests you and come back to it in Review."
        }
    }
}

extension SetupAnswers {
    var focusOptions: [LearningFocus] {
        switch version {
        case .journey: [.fun, .career, .routine, .conversation, .travel, .school, .other]
        case .classic: [.fun, .career, .conversation, .routine, .school, .travel, .other]
        case .short: [.career, .school, .culture, .memory, .travel, .conversation, .other]
        }
    }

    /// Prefer a concrete use over a general motivation. This also keeps the tip
    /// stable after a relaunch, independent of Set iteration or selection order.
    var focus: LearningFocus? {
        let order: [LearningFocus] = [.conversation, .travel, .career, .school, .culture, .routine, .memory, .fun, .other]
        return order.first { reasons.contains($0.rawValue) }
    }
}
