import Foundation

enum SetupStep: String, Codable, CaseIterable, Sendable {
    case welcome, address, handle, age, identity, region, topics, arranging, preferences, home
    var order: Int { SetupStep.allCases.firstIndex(of:self) ?? 0 }
    var back: Self {
        switch self {
        case .welcome, .address: .welcome
        case .handle: .address
        case .age: .handle
        case .identity: .age
        case .region: .identity
        case .topics: .region
        case .arranging, .preferences: .topics
        case .home: .home
        }
    }
}

struct DiscoverySetup: Codable, Equatable, Sendable {
    var step = SetupStep.welcome
    var address = ""
    var handle = ""
    var age = ""
    var identity = ""
    var country = "US"
    var topics: [String] = []
    var suggestedFromActivity = false
    var includeReminders = false

    static let domains = ["example.com","example.org","example.net"]
    static let topicMinimum = 5

    var validExampleAddress: Bool {
        let parts = address.lowercased().split(separator:"@",omittingEmptySubsequences:false)
        guard parts.count == 2, Self.domains.contains(String(parts[1])),
              (2...40).contains(parts[0].count), parts[0].first != ".", parts[0].last != ".",
              !parts[0].contains("..") else { return false }
        return parts[0].allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }
    }

    var validHandle: Bool {
        let name = handle.trimmingCharacters(in:.whitespacesAndNewlines)
        return (2...24).contains(name.count) && name.contains(where:\.isLetter) &&
            name.allSatisfy { $0.isLetter || $0.isNumber || "_- ".contains($0) }
    }

    var validAge: Bool {
        guard let n = Int(age), age.count <= 3 else { return false }
        return (18...120).contains(n)
    }

    var canContinue: Bool {
        switch step {
        case .welcome, .identity, .arranging, .preferences: true
        case .address: validExampleAddress
        case .handle: validHandle
        case .age: validAge
        case .region: Locale.Region.isoRegions.contains(Locale.Region(country))
        case .topics: topics.count >= Self.topicMinimum
        case .home: false
        }
    }

    mutating func toggle(_ topic: String) {
        if let index = topics.firstIndex(of:topic) { topics.remove(at:index) }
        else { topics.append(topic) }
    }

    mutating func next() {
        guard canContinue,step != .home else { return }
        step = SetupStep.allCases[step.order+1]
    }

    var draft: DiscoverySetup {
        var safe = self
        if !validExampleAddress { safe.address = "" }
        if !validHandle { safe.handle = "" }
        if !validAge { safe.age = "" }
        return safe
    }

    static func guest(topics: [String]) -> Self {
        var sample = Self()
        sample.step = .home
        sample.address = "sage@example.com"
        sample.handle = "Sage West"
        sample.age = "27"
        sample.topics = Array(topics.prefix(topicMinimum))
        return sample
    }
}
