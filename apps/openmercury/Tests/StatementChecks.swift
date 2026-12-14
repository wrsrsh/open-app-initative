import Foundation

enum StatementChecks {
    static func run() {
        let today = LedgerWindow.day(0)
        let week = LedgerWindow.recent(days: 7)
        precondition(week.contains(-6) && !week.contains(-7) && week.days == 7)
        precondition(LedgerWindow.recent(days: .min) == today)
        precondition(LedgerWindow.recent(days: .max).days == 365)
        precondition(LedgerWindow(first: 1, last: -9) == .day(-9))
        var space = Workspace.studio
        let north = ActivityStatement(space: space, window: today)
        precondition(north.received == 0 && north.spent == 255 && north.closing == 199_945)
        precondition(north.records(matching: .outgoing).first?.name == "North Line")
        let held = ActivityStatement(space: space, window: .day(-1))
        precondition(held.entries.count == 1 && held.pendingOut == 3_750 && held.spent == 0)
        precondition(held.closing == held.opening && held.entries == held.records(matching: .pending))
        let empty = ActivityStatement(space: space, window: .day(-3))
        precondition(empty.entries.isEmpty && empty.reconciles)
        let transfer = Transfer(workspace: space.id, from: "main", to: "reserve", cents: 1275, note: "")
        precondition(space.post(transfer))
        let studio = ActivityStatement(space: space, window: week)
        precondition(studio.reconciles && studio.received == 0 && studio.spent == 255 && studio.netTransfers == 0)
        precondition(studio.records(matching: .transfers).count == 2)
        let source = ActivityStatement(space: space, window: today, account: "main")
        let destination = ActivityStatement(space: space, window: today, account: "reserve")
        precondition(source.netTransfers == -1275 && destination.netTransfers == 1275)
        precondition(source.reconciles && destination.reconciles)
        precondition(destination.records(matching: .incoming).isEmpty)
        space.activity.append(Activity(pocket: "main", name: "Pending credit", cents: 12345, day: -2, pending: true))
        space.activity.append(Activity(pocket: "reserve", name: "Next week", cents: 40000, day: 7))
        var points = 0
        for workspace in [space, Workspace.home] {
            for days in [Int.min, 1, 7, 30, 90, 365, Int.max] {
                let chart = BalanceTimeline(space: workspace, days: days)
                let window = LedgerWindow.recent(days: days)
                precondition(chart.amounts.count == window.days)
                precondition(chart.statement(at: nil) == window)
                precondition(chart.statement(at: Int.max) == window)
                precondition(chart.statement(at: -1) == window)
                precondition(chart.day(at: 0) == window.first && chart.day(at: nil) == 0)
                for i in chart.amounts.indices {
                    let day = window.first + i
                    precondition(chart.day(at: i) == day)
                    precondition(chart.statement(at: i) == .day(day))
                    precondition(chart.amounts[i] == workspace.balance(through: day))
                    points += 1
                }
            }
        }
        print("Reconciled \(points) selectable chart dates with exact statement closes")
        var count = 0
        for workspace in [space, Workspace.home] {
            for first in -90...0 {
                for last in first...0 {
                    let window = LedgerWindow(first: first, last: last)
                    let report = ActivityStatement(space: workspace, window: window)
                    precondition(report.reconciles)
                    precondition(report.entries.allSatisfy { window.contains($0.day) })
                    precondition(report.records(matching: .everything) == report.entries)
                    let subsets = ActivityStatement.Scope.allCases.dropFirst().flatMap { report.records(matching: $0) }
                    precondition(subsets.count == report.entries.count)
                    precondition(Set(subsets.map(\.id)) == Set(report.entries.map(\.id)))
                    let accounts = workspace.accounts.map { ActivityStatement(space: workspace, window: window, account: $0.id) }
                    precondition(accounts.allSatisfy(\.reconciles))
                    precondition(accounts.reduce(0) { $0 + $1.closing } == report.closing)
                    count += 1
                }
            }
        }
        print("Checked \(count) statement windows with account splits, transfers and pending items")
    }
}
