import Foundation

@main enum LedgerChecks {
    static func checkBudgetAndVisibility() throws {
        var wallet = Wallet()
        let old = try JSONEncoder().encode(wallet)
        precondition(!String(decoding: old, as: UTF8.self).contains("concealed"))
        precondition(!Wallet.restore(old).hideOverviewAmounts)
        wallet.hideOverviewAmounts = true
        wallet.select("home")
        let saved = try JSONEncoder().encode(wallet)
        precondition(Wallet.restore(saved).hideOverviewAmounts)
        var restored = Wallet.restore(saved)
        restored.select("studio")
        precondition(restored.hideOverviewAmounts)
        restored.hideOverviewAmounts = false
        let visible = try JSONEncoder().encode(restored)
        precondition(!Wallet.restore(visible).hideOverviewAmounts)

        var studio = Workspace.studio
        let first = CardBudget(studio.cards[0], space: studio)
        precondition(first.posted == 255 && first.pending == 0 && first.available == 96_195)
        precondition(first.restricted == 153_550 && first.excess == 0)
        let other = studio.cards[1]
        studio.activity.append(Activity(pocket: "main", name: "Sample lunch", cents: -500,
                                         day: 0, pending: true, card: "day"))
        var cases = 0
        for frozen in [false, true] {
            studio.cards[0].frozen = frozen
            for cents in Array(1...1_000) + [96_194, 96_195, 96_196, 10_000_000] {
                studio.cards[0].limit = cents
                let daily = CardBudget(studio.cards[0], space: studio)
                precondition(daily.used == 755 && daily.pending == 500)
                precondition(daily.used + daily.restricted + daily.available == cents + daily.excess)
                precondition(daily.excess == max(0, 755 - cents))
                precondition(daily.available == (frozen ? 0 : max(0, min(95_695, cents - 755))))
                precondition(studio.cards[1] == other && studio.spendable(other) == 15_000)
                cases += 1
            }
        }
        print("Verified \(cases) card budgets, older holds, excess spend and amount-visibility migration")
    }

    static func main() throws {
        StatementChecks.run()
        try checkBudgetAndVisibility()
        for invalid in ["", " ", "-1", "1.", ".01", "0.00", "0", "1.222", "5 3", "+1", "1e3", "4,25", "NaN", "$3", "1.١", "100000000"] {
            precondition(Cash.parse(invalid) == nil, invalid)
        }
        precondition(Cash.parse("0.01") == 1 && Cash.parse(" 12.3 ") == 1_230)
        precondition(Cash.string(-1) == "−$0.01" && Cash.string(928_999) == "$9,289.99")
        var wallet = Wallet()
        let home = wallet.workspaces[1]
        var business = wallet.current
        precondition(business.total == 199_945)
        precondition(business.available("main") == 96_195)
        precondition(business.balance(through: -1) == 200_200)
        precondition(business.summary(since: -30).debit == 255)
        func draft(_ cents: Int, to account: String = "reserve") -> Transfer {
            Transfer(workspace: "studio", from: "main", to: account, cents: cents, note: "Supplies")
        }
        for invalid in [draft(0), draft(-1), draft(96_196), draft(10, to: "main"), draft(20, to: "everyday")] {
            precondition(business.preview(invalid) == nil)
            precondition(!business.post(invalid) && business == wallet.current)
        }
        let transfer = draft(12_345)
        precondition(business.problem(transfer) == nil && business == wallet.current)
        let forecast = business.preview(transfer)!
        precondition(business == wallet.current)
        precondition(forecast.total == business.total && forecast.balance("main") == 87_600)
        precondition(forecast.available("main") == 83_850 && forecast.available("reserve") == 112_345)
        precondition(business.post(transfer))
        precondition(business.preview(transfer) == nil)
        for account in business.accounts {
            precondition(business.available(account.id) == forecast.available(account.id))
            precondition(business.balance(account.id) == forecast.balance(account.id))
        }
        precondition(!business.post(transfer))
        let entries = business.activity.filter { $0.link == transfer.id }
        precondition(entries.count == 2 && entries.map(\.cents).reduce(0,+) == 0)
        precondition(business.total == wallet.current.total && business.balance("reserve") == 112_345)
        precondition(business.summary(since: -30).debit == 255)
        precondition(business.spendable(business.cards[0]) == 83_850)
        precondition(!business.setLimit("day", text: "-10") && !business.setLimit("day", text: "100001"))
        precondition(business.setLimit("day", text: "100.57"))
        precondition(business.spendable(business.cards[0]) == 9_802)
        business.cards[0].frozen = true
        precondition(business.spendable(business.cards[0]) == 0)
        let pending = business.requests[0].id
        precondition(business.resolve(pending, as: .accepted, note: "Confirmed"))
        precondition(!business.resolve(pending, as: .declined, note: "Duplicate") && business.waiting == 1)
        business.activity[1].note = "Copy"
        business.activity[1].hasReceipt = true
        wallet.current = business
        wallet.select("home")
        precondition(wallet.current == home && !wallet.current.post(transfer))
        wallet.current = business
        precondition(wallet.current == home)
        wallet.theme = .dark
        let payload = try JSONEncoder().encode(wallet)
        var saved = Wallet.restore(payload)
        precondition(saved == wallet && !saved.current.cards[0].frozen)
        saved.select("wrong")
        precondition(saved.current == home)
        saved.select("studio")
        precondition(saved.current == business && !saved.current.post(transfer))
        precondition(saved.current.cards[0].frozen && saved.current.requests[0].note == "Confirmed")
        precondition(Wallet.restore(Data(payload.dropLast())).current.total == 199_945)
        print("Passed amount parsing, paired entries, holds, cancellation, limits, requests, isolation and recovery")
    }
}
