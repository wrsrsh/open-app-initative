import Foundation

/// Limited to public catalog titles and integer progress. No file paths, notes or reader profiles.
struct ReadingWidgetModel: Codable, Equatable, Sendable {
    struct Item: Codable, Equatable, Identifiable, Sendable {
        let id: String
        let title: String
        let color: UInt32
        let audio: Bool
        let percent: Int
    }

    static let group = "group.org.openapps.OpenAppleBooks"
    static let kind = "OpenAppleBooks.Reading"
    static let storageKey = "reading-summary-v1"

    let date: Date
    let items: [Item]
    let minutes: Int
    let goal: Int
    let completed: [Date]

    static func sample(on date: Date = .now, calendar: Calendar = .current) -> Self {
        let days = (0...2).compactMap { calendar.date(byAdding: .day, value: -$0, to: calendar.startOfDay(for: date)) }
        return Self(date: calendar.startOfDay(for: date), items: [
            Item(id: "prideAudio", title: "Pride and Prejudice", color: 0x69B79C, audio: true, percent: 5),
            Item(id: "pride", title: "Pride and Prejudice", color: 0xEFA68D, audio: false, percent: 2)
        ], minutes: 7, goal: 5, completed: days)
    }

    func currentMinutes(at time: Date, calendar: Calendar = .current) -> Int {
        calendar.isDate(date, inSameDayAs: time) ? minutes : 0
    }

    func reached(on day: Date, calendar: Calendar = .current) -> Bool {
        completed.contains { calendar.isDate($0, inSameDayAs: day) }
    }

    static func week(at time: Date, calendar: Calendar = .current) -> [Date] {
        let start = calendar.dateInterval(of: .weekOfYear, for: time)?.start ?? calendar.startOfDay(for: time)
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    enum Route: Equatable {
        case home, resume(String)

        var url: URL {
            switch self {
            case .home: return URL(string: "openapplebooks://reading")!
            case .resume(let id):
                return URL(string: "openapplebooks://reading")!.appending(path: id)
            }
        }

        init?(url: URL) {
            guard let link = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  link.scheme == "openapplebooks", link.host == "reading",
                  link.port == nil, link.user == nil, link.password == nil, link.query == nil,
                  link.fragment == nil else { return nil }
            if link.percentEncodedPath.isEmpty {
                self = .home
                return
            }
            let token = link.percentEncodedPath.dropFirst()
            guard link.percentEncodedPath.first == "/", (1...42).contains(token.count),
                  token.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
            self = .resume(String(token))
        }

        func allowedID(in snapshot: ReadingWidgetModel?) -> String? {
            guard case let .resume(id) = self, snapshot?.items.contains(where: { $0.id == id }) == true else { return nil }
            return id
        }
    }

    #if os(iOS)
    static var storage: UserDefaults? {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil else { return nil }
        return UserDefaults(suiteName: group)
    }

    static func load() -> Self? {
        guard let data = storage?.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    @discardableResult
    static func save(_ summary: Self?) -> Bool {
        guard let storage else { return false }
        if let summary {
            if summary == load() { return false }
            guard let data = try? JSONEncoder().encode(summary) else { return false }
            storage.set(data, forKey: storageKey)
        } else {
            guard storage.object(forKey: storageKey) != nil else { return false }
            storage.removeObject(forKey: storageKey)
        }
        return true
    }
    #endif
}
