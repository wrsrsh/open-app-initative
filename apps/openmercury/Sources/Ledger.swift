import Foundation

enum Cash {
    // The demo accepts plain US decimal input and never rounds user-entered amounts.
    static func parse(_ string: String) -> Int? {
        let digits = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = digits.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), (1...8).contains(parts[0].count),
              parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
              let dollars = Int(parts[0]) else { return nil }
        let fraction = parts.count == 2 ? String(parts[1]) : ""
        guard parts.count == 1 || (1...2).contains(fraction.count),
              let cents = Int((fraction + "00").prefix(2)) else { return nil }
        let result = dollars * 100 + cents
        return result > 0 ? result : nil
    }

    static func string(_ cents: Int, signed: Bool = false) -> String {
        let prefix = cents < 0 ? "−" : cents > 0 && signed ? "+" : ""
        let digits = String(cents.magnitude / 100)
        let amount = digits.enumerated().map { index, value in
            (index > 0 && (digits.count - index).isMultiple(of: 3) ? "," : "") + String(value)
        }.joined()
        let fraction = String(cents.magnitude % 100)
        return prefix + "$" + amount + "." + (fraction.count < 2 ? "0" : "") + fraction
    }
}

struct Pocket: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let suffix: String
    let opening: Int
    var label: String { title + " •• " + suffix }
}

struct Activity: Codable, Identifiable, Equatable {
    var id = UUID()
    let pocket: String
    let name: String
    let cents: Int
    let day: Int
    var pending = false
    var link: UUID?
    var category = "Business"
    var note = ""
    var hasReceipt = false
    var card: String?
    var symbol: String {
        if link != nil { return "arrow.left.arrow.right" }
        if pending { return "clock" }
        if cents > 0 { return "arrow.down.left" }
        return category == "Travel" ? "tram" : "bag"
    }
}

struct DemoCard: Codable, Identifiable, Equatable {
    let id: String
    var title: String
    let suffix: String
    let pocket: String
    var limit: Int
    var frozen = false
    var favorite = false
}

/// How much of a demonstration card's daily limit is tied up, and why.
/// An account hold from an earlier day still constrains the balance, but
/// it must not appear a second time in the card's daily pending amount.
struct CardBudget: Equatable {
    let limit: Int
    let posted: Int
    let pending: Int
    let available: Int
    var used: Int { posted + pending }
    var restricted: Int { max(0, limit - used - available) }
    var excess: Int { max(0, used - limit) }

    init(_ card: DemoCard, space: Workspace) {
        limit = card.limit
        posted = space.spent(card.id, pending: false)
        pending = space.spent(card.id, pending: true)
        let room = max(0, limit - posted - pending)
        available = card.frozen ? 0 : min(room, max(0, space.available(card.pocket)))
    }
}

struct RequestItem: Identifiable, Equatable, Codable {
    var id = UUID()
    let name: String
    let cents: Int
    var note = ""
    enum Resolution: String, Codable { case waiting = "Pending", accepted = "Approved", declined = "Declined" }
    var state: Resolution = .waiting
}

struct Transfer: Codable, Equatable, Identifiable {
    var id = UUID()
    let workspace: String
    let from: String
    let to: String
    let cents: Int
    let note: String
}

struct Workspace: Identifiable, Equatable, Codable {
    let id: String
    let title: String
    let personal: Bool
    let accounts: [Pocket]
    var cards: [DemoCard]
    var activity: [Activity]
    var requests: [RequestItem]
    var notifyIncoming = true
    var notifyOutgoing = false
    var notifyRequests = true
    var waiting: Int { requests.filter { $0.state == .waiting }.count }
    var total: Int { balance() }

    // Day zero is the end of the demo timeline. Pending credits never increase spending power.
    func balance(_ pocket: String? = nil, through day: Int = 0) -> Int {
        let opening = accounts.filter { pocket == nil || $0.id == pocket }.reduce(0) { $0 + $1.opening }
        return activity.reduce(opening) { sum, entry in
            sum + (!entry.pending && entry.day <= day && (pocket == nil || entry.pocket == pocket) ? entry.cents : 0)
        }
    }
    func available(_ pocket: String) -> Int {
        activity.filter { $0.pocket == pocket && $0.pending && $0.cents < 0 }
            .reduce(balance(pocket)) { $0 + $1.cents }
    }
    func spent(_ card: String, pending: Bool) -> Int {
        activity.filter { $0.card == card && $0.pending == pending && $0.day == 0 && $0.cents < 0 }
            .reduce(0) { $0 - $1.cents }
    }
    func spendable(_ card: DemoCard) -> Int {
        CardBudget(card, space: self).available
    }
    func summary(since day: Int) -> (credit: Int, debit: Int) {
        let items = activity.filter { !$0.pending && $0.link == nil && $0.day >= day }
        return (items.reduce(0) { $0 + max(0, $1.cents) }, items.reduce(0) { $0 - min(0, $1.cents) })
    }
    func account(_ id: String) -> Pocket? { accounts.first { $0.id == id } }
    func problem(_ draft: Transfer) -> String? {
        guard draft.workspace == id, account(draft.from) != nil, account(draft.to) != nil else {
            return "Choose accounts in the current workspace."
        }
        guard draft.from != draft.to else { return "Choose two different accounts." }
        guard draft.cents > 0 else { return "Enter a positive amount with up to two decimal places." }
        guard !activity.contains(where: { $0.link == draft.id }) else { return "This transfer has already been recorded." }
        guard draft.cents <= available(draft.from) else { return "This amount exceeds the available balance after pending holds." }
        return nil
    }
    /// Run the same validation and two-entry posting code against a value
    /// copy. This review snapshot never mutates the selected workspace.
    func preview(_ draft: Transfer) -> Workspace? {
        var copy = self
        guard copy.post(draft) else { return nil }
        return copy
    }

    @discardableResult mutating func post(_ draft: Transfer) -> Bool {
        guard problem(draft) == nil, let from = account(draft.from), let to = account(draft.to) else { return false }
        let pair = [
            Activity(pocket: from.id, name: "To " + to.title, cents: -draft.cents, day: 0,
                     link: draft.id, category: "Transfer", note: draft.note),
            Activity(pocket: to.id, name: "From " + from.title, cents: draft.cents, day: 0,
                     link: draft.id, category: "Transfer", note: draft.note)
        ]
        activity.insert(contentsOf: pair, at: 0)
        return true
    }
    mutating func resolve(_ id: UUID, as result: RequestItem.Resolution, note: String) -> Bool {
        guard result != .waiting, let i = requests.firstIndex(where: { $0.id == id }),
              requests[i].state == .waiting else { return false }
        requests[i].note = note
        requests[i].state = result
        return true
    }
    mutating func setLimit(_ id: String, text: String) -> Bool {
        guard let cents = Cash.parse(text), cents <= 10_000_000, let i = cards.firstIndex(where: { $0.id == id }) else { return false }
        cards[i].limit = cents
        return true
    }
}

struct Wallet: Codable, Equatable {
    enum Theme: String, CaseIterable, Codable { case light = "Light", dark = "Dark", auto = "Auto" }
    var theme: Theme = .auto
    var emblem = 0
    var welcomed = false
    // The original local archives have no amount-visibility preference.
    private var concealed: Bool?
    var hideOverviewAmounts: Bool {
        get { concealed ?? false }
        set { concealed = newValue }
    }
    private(set) var selected = "studio"
    private var spaces = [Workspace.studio, Workspace.home]
    var workspaces: [Workspace] { spaces }
    var current: Workspace {
        get { spaces.first { $0.id == selected } ?? spaces[0] }
        set {
            guard selected == newValue.id, let i = spaces.firstIndex(where: { $0.id == selected }) else { return }
            spaces[i] = newValue
        }
    }
    mutating func select(_ id: String) {
        if spaces.contains(where: { $0.id == id }) { selected = id }
    }
    static func restore(_ data: Data?) -> Wallet {
        guard let data, let wallet = try? JSONDecoder().decode(Self.self, from: data),
              wallet.spaces.map(\.id) == ["studio", "home"], wallet.spaces.contains(where: { $0.id == wallet.selected }),
              wallet.spaces.allSatisfy({ $0.accounts.count >= 2 && !$0.cards.isEmpty }),
              (0...3).contains(wallet.emblem) else { return Wallet() }
        return wallet
    }
}

extension Workspace {
    static var studio: Self {
        Self(id: "studio", title: "Morrow", personal: false,
             accounts: [Pocket(id: "main", title: "Checking", suffix: "0641", opening: 100_200),
                        Pocket(id: "reserve", title: "Savings", suffix: "9380", opening: 100_000)],
             cards: [DemoCard(id: "day", title: "Debit Card", suffix: "3142", pocket: "main", limit: 250_000),
                     DemoCard(id: "cloud", title: "Design Workspace", suffix: "0167", pocket: "main", limit: 15_000)],
             activity: [
                Activity(pocket: "main", name: "North Line", cents: -255, day: 0, category: "Travel", card: "day"),
                Activity(pocket: "main", name: "Willow Print Shop", cents: -3_750, day: -1, pending: true, category: "Supplies", card: "cloud"),
                Activity(pocket: "main", name: "Linden Works", cents: 48_000, day: -32),
                Activity(pocket: "main", name: "Arc Office", cents: -48_000, day: -39, category: "Rent")
             ], requests: [RequestItem(name: "Studio rental", cents: 24_000), RequestItem(name: "Display proofs", cents: 8_500)])
    }
    static var home: Self {
        Self(id: "home", title: "Alex’s Personal", personal: true,
             accounts: [Pocket(id: "everyday", title: "Checking", suffix: "9295", opening: 179_250),
                        Pocket(id: "safety", title: "Rainy Day", suffix: "6048", opening: 675_800),
                        Pocket(id: "trip", title: "Travel", suffix: "3178", opening: 124_415)],
             cards: [DemoCard(id: "physical", title: "Everyday", suffix: "7288", pocket: "everyday", limit: 75_000)],
             activity: [
                Activity(pocket: "everyday", name: "Central Market", cents: -8_120, day: 0, pending: true, category: "Food", card: "physical"),
                Activity(pocket: "everyday", name: "Café Palma", cents: -782, day: -1, category: "Food", card: "physical"),
                Activity(pocket: "everyday", name: "Payroll", cents: 153_920, day: -5, category: "Income"),
                Activity(pocket: "trip", name: "Sundown Hotel", cents: -29_000, day: -11, category: "Travel"),
                Activity(pocket: "everyday", name: "Paperbacks", cents: -3_245, day: -15, category: "Books"),
                Activity(pocket: "everyday", name: "Elm Street Grocer", cents: -6_582, day: -24, category: "Food")
             ], requests: [])
    }
}
