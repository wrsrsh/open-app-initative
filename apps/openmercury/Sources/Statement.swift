import Foundation

/// The simulated ledger uses integer cents and day zero for today. A statement
/// includes both its endpoints. The balance at the start of the first day
/// belongs to the previous day's close.
struct LedgerWindow: Hashable {
    let first: Int
    let last: Int

    init(first: Int, last: Int = 0) {
        let upper = min(0, max(-365, last))
        self.first = min(upper, max(-365, first))
        self.last = upper
    }

    static func recent(days: Int) -> Self {
        Self(first: 1 - max(1, min(days, 365)))
    }

    static func day(_ value: Int) -> Self { Self(first: value, last: value) }

    var days: Int { last - first + 1 }
    func contains(_ day: Int) -> Bool { (first...last).contains(day) }
}

/// The graph exposes one closing point per statement day. The previous
/// day's close is the opening balance, not a selectable date.
struct BalanceTimeline {
    let window: LedgerWindow
    let amounts: [Int]

    init(space: Workspace, days: Int) {
        let period = LedgerWindow.recent(days: days)
        window = period
        var deltas = [Int](repeating: 0, count: period.days)
        for entry in space.activity where !entry.pending && period.contains(entry.day) {
            deltas[entry.day - period.first] += entry.cents
        }
        var amount = space.balance(through: period.first - 1)
        amounts = deltas.map { change in
            amount += change
            return amount
        }
    }

    func day(at index: Int?) -> Int {
        guard let index, amounts.indices.contains(index) else { return window.last }
        return window.first + index
    }

    func statement(at index: Int?) -> LedgerWindow {
        guard let index, amounts.indices.contains(index) else { return window }
        return .day(day(at: index))
    }
}

struct ActivityStatement {
    enum Scope: String, CaseIterable {
        case everything = "All"
        case incoming = "In"
        case outgoing = "Out"
        case pending = "Pending"
        case transfers = "Transfers"
    }

    let window: LedgerWindow
    let opening: Int
    let closing: Int
    let entries: [Activity]
    let received: Int
    let spent: Int
    let pendingOut: Int
    let netTransfers: Int

    init(space: Workspace, window: LedgerWindow, account: String? = nil) {
        self.window = window
        opening = space.balance(account, through: window.first - 1)
        closing = space.balance(account, through: window.last)
        let included = space.activity.filter {
            window.contains($0.day) && (account == nil || account == $0.pocket)
        }
        entries = included.sorted { $0.day > $1.day }
        var incoming = 0, outgoing = 0, held = 0, transferred = 0
        for record in included {
            if record.pending { held += max(0, -record.cents) }
            else if record.link != nil { transferred += record.cents }
            else if record.cents > 0 { incoming += record.cents }
            else { outgoing -= record.cents }
        }
        received = incoming
        spent = outgoing
        pendingOut = held
        netTransfers = transferred
    }

    func records(matching scope: Scope) -> [Activity] {
        entries.filter { item in
            switch scope {
            case .everything: true
            case .incoming: !item.pending && item.link == nil && item.cents > 0
            case .outgoing: !item.pending && item.link == nil && item.cents < 0
            case .pending: item.pending
            case .transfers: !item.pending && item.link != nil
            }
        }
    }

    var reconciles: Bool { opening + received - spent + netTransfers == closing }
}
