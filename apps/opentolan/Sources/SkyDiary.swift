import Foundation

enum Habitat: String, Codable, CaseIterable, Identifiable {
    case meadow = "Sunlit meadow", lagoon = "Blue lagoon", dusk = "Lavender dusk"
    var id: Self { self }
}

struct Arrival {
    enum Step: Int, CaseIterable {
        case launch, orbit, name, phone, code, age, greeting, gathering, unveiling, prism, ready
    }
    static let example = "2025550143"
    static let verification = "471209"
    var step = Step.launch
    var name = ""
    var phone = ""
    var code = ""
    var age = 21
    var tried = false

    var displayName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var digits: String { String(phone.filter { $0.isASCII && $0.isNumber }.prefix(10)) }
    // Keep the entry transient. Paste accepts a country prefix, while deleting
    // a digit returns to ordinary editing without trapping the cursor in punctuation.
    var exampleField: String {
        get {
            let value = digits
            guard value.count == 10 else { return value }
            return "+1 (\(value.prefix(3))) \(value.dropFirst(3).prefix(3))-\(value.suffix(4))"
        }
        set {
            let raw = newValue.filter { $0.isASCII && $0.isNumber }
            let prefixed = newValue.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("+1")
            let domestic = prefixed || (raw.count == 11 && raw.first == "1")
            phone = String(raw.dropFirst(domestic ? 1 : 0).prefix(10))
            tried = false
        }
    }

    var valid: Bool {
        switch step {
        case .name: return (1...28).contains(displayName.count)
        case .phone: return digits.count == 10
        case .code: return code.count == 6
        case .age: return (18...100).contains(age)
        default: return true
        }
    }
    var error: String? {
        if step == .name && displayName.count > 28 { return "Use a nickname of 28 characters or fewer." }
        if step == .age && !valid { return "Choose an age from 18 to 100 for this practice profile." }
        guard tried else { return nil }
        if step == .phone && digits != Self.example { return "Use the example number (202) 555-0143." }
        if step == .code && code != Self.verification { return "Try the practice code 471209." }
        return nil
    }

    @discardableResult mutating func forward() -> Bool {
        tried = true
        guard valid, error == nil, let next = Step(rawValue: step.rawValue + 1) else { return false }
        tried = false
        step = next
        return true
    }
    mutating func back() {
        guard let earlier = Step(rawValue: step.rawValue - 1) else { return }
        if step == .code { code = "" }
        tried = false
        step = earlier
    }
}

/// Measured inside the active safe area, including when a keyboard is visible.
struct ArrivalLayout {
    let width: Double
    let height: Double
    var largeText = false
    var editing = false

    var compact: Bool { width < 360 || height < 454 || largeText }
    var compactChoices: Bool { width < 390 || height < 684 || largeText }
    var continueSide: Double { compact ? 58 : 78 }
    var bottomGap: Double { compact ? 10 : editing ? 32 : 40 }
    var formHeight: Double { max(0, height - bottomGap - continueSide) }
    var wheelHeight: Double { min(216, max(146, formHeight * 0.40)) }
    var headingGap: Double { compact ? 2 : 13 }
    var inset: Double { compact ? 18 : 33 }
    func fieldGap(for step: Arrival.Step) -> Double {
        if compact { return 10 }
        return step == .code ? 64 : 49
    }
}

struct OrbitNote: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var thread: String
    var day: String
    var created = Date()
    var state = Delivery.waiting
    var reply = ""
    var retries = 0
    var isPrivate = false
    var memory: String?

    enum Delivery: String, Codable { case waiting, interrupted, done }
    var canRetry: Bool { state == .interrupted && retries == 0 }
}

struct SkyDiary: Codable, Equatable {
    static let questions = [
        "What made you smile today?",
        "What would you love to learn?",
        "What did you notice outside?",
        "Who would you like to thank?",
        "Which small win would you keep?",
        "What song fits your day?",
        "Where would you go on a free afternoon?"
    ]
    static func day(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        let p = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", p.year!, p.month!, p.day!)
    }
    static func prompt(day: String, index: Int) -> String {
        "prompt/\(day)/\(index)"
    }
    static func question(day: String, index: Int) -> String {
        let n = Int(day.replacingOccurrences(of: "-", with: "")) ?? 0
        return questions[(n + index) % questions.count]
    }
    static func label(_ thread: String) -> String {
        let parts = thread.split(separator: "/")
        if parts.count == 3, parts[0] == "prompt", let index = Int(parts[2]), index >= 0 {
            return question(day: String(parts[1]), index: index)
        }
        return "Chat with Mica"
    }

    var name: String
    var habitat = Habitat.meadow
    var notes = [OrbitNote]()
    var skipped = Set<String>()
    var intentions = [String: String]()
    var voiceReplies = true
    var selectedDay: String?
    var daily: [String] {
        Array(Set(notes.map(\.day)).union(intentions.keys)).sorted(by: >)
    }
    var memories: [OrbitNote] { notes.reversed().filter { !$0.isPrivate && $0.memory != nil } }
    var waiting: UUID? { notes.last(where: { $0.state == .waiting })?.id }
    func note(_ id: UUID) -> OrbitNote? { notes.first(where: { $0.id == id }) }
    func answered(_ thread: String) -> Bool { notes.contains { $0.thread == thread } }

    @discardableResult
    mutating func send(_ input: String, to thread: String = "chat", at date: Date = Date()) -> UUID? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 1800, waiting == nil else { return nil }
        let note = OrbitNote(text: text, thread: thread, day: Self.day(date), created: date)
        skipped.remove(thread)
        notes.append(note)
        return note.id
    }

    mutating func skip(_ thread: String) {
        if !answered(thread) { skipped.insert(thread) }
    }
    mutating func setIntention(_ input: String, day: String) {
        let clean = input.trimmingCharacters(in: .whitespacesAndNewlines)
        intentions[day] = clean.isEmpty ? nil : String(clean.prefix(140))
    }

    mutating func interrupt() {
        for i in notes.indices where notes[i].state == .waiting { notes[i].state = .interrupted }
    }
    @discardableResult mutating func retry(_ id: UUID) -> Bool {
        guard waiting == nil, let i = notes.firstIndex(where: { $0.id == id }), notes[i].canRetry else { return false }
        notes[i].retries += 1
        notes[i].state = .waiting
        return true
    }
    @discardableResult mutating func finish(_ id: UUID) -> String? {
        guard let i = notes.firstIndex(where: { $0.id == id }), notes[i].state == .waiting else { return nil }
        let note = notes[i]
        let reply = respond(to: note, index: i)
        notes[i].reply = reply
        notes[i].state = .done
        return reply
    }

    // These local prompts never embed a saved memory in another thread.
    func respond(to note: OrbitNote, index: Int) -> String {
        let words = Set(note.text.lowercased().split { !$0.isLetter }.map(String.init))
        if !words.isDisjoint(with: ["hi", "hello", "hey"]) {
            return "Hi, \(name)! I’m glad you stopped by. What’s been on your mind?"
        }
        if !words.isDisjoint(with: ["tired", "busy", "exhausted", "long", "stressful"]) {
            return "That sounds like a lot for one day. What’s one thing you’d like to put down for a while?"
        }
        if !words.isDisjoint(with: ["excited", "proud", "happy", "won", "celebrate"]) {
            return "A tiny celebration is in order! Who would you like to tell first?"
        }
        if !words.isDisjoint(with: ["hike", "walk", "trees", "garden", "park", "rain", "outside"]) {
            return "I’m picturing that place. What sound would I hear if I stood beside you?"
        }
        if !words.isDisjoint(with: ["book", "music", "read", "reading", "song", "painting"]) {
            return "Which part stayed with you after you were done?"
        }
        let replies = [
            "What do you want to remember about that moment?",
            "If you could change one little thing, what would it be?",
            "What happened just before that?",
            "What would you like tomorrow to feel like?",
            "Which detail would you tell a friend first?"
        ]
        return replies[index % replies.count]
    }

    @discardableResult mutating func remember(_ id: UUID, as text: String) -> Bool {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let i = notes.firstIndex(where: { $0.id == id }), !notes[i].isPrivate,
              !value.isEmpty, value.count <= 280 else { return false }
        notes[i].memory = value
        return true
    }

    mutating func forget(_ id: UUID) {
        if let i = notes.firstIndex(where: { $0.id == id }) { notes[i].memory = nil }
    }
    mutating func setPrivate(_ id: UUID, _ flag: Bool) {
        if let i = notes.firstIndex(where: { $0.id == id }) {
            notes[i].isPrivate = flag
            if flag { notes[i].memory = nil }
        }
    }
    mutating func remove(_ id: UUID) {
        notes.removeAll { $0.id == id }
        if let day = selectedDay, !daily.contains(day) { selectedDay = nil }
    }
    mutating func clearHistory() {
        notes.removeAll()
        skipped.removeAll()
        intentions.removeAll()
        selectedDay = nil
    }
}
