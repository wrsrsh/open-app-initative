import SwiftUI

struct StatementView: View {
    let space: Workspace
    let window: LedgerWindow
    @State private var scope: ActivityStatement.Scope = .everything
    @State private var account: String?
    private var periodTitle: String {
        if window.days == 1 { return dateLabel(window.first) }
        return dateLabel(window.first) + " – " + dateLabel(window.last)
    }

    var body: some View {
        let report = ActivityStatement(space: space, window: window, account: account)
        List {
            Section {
                Picker("Account", selection: $account) {
                    Text("All accounts").tag(String?.none)
                    ForEach(space.accounts) { pocket in
                        Text(pocket.label).tag(Optional(pocket.id))
                    }
                }
                .accessibilityIdentifier("statement.account")
                line("Opening balance", report.opening)
                line("Money in", report.received, .gain)
                line("Money spent", -report.spent, .spend)
                if report.netTransfers != 0 {
                    line("Between accounts", report.netTransfers)
                }
                line("Closing balance", report.closing)
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("statement.close")
                if report.pendingOut > 0 {
                    line("Pending charges", -report.pendingOut, .secondary)
                        .accessibilityIdentifier("statement.holds")
                }
            } header: {
                Text(periodTitle).textCase(nil)
            } footer: {
                Text("Only posted entries change the closing balance. Transfers between these accounts are listed separately from income and spending.")
            }
            Section {
                Picker("Show entries", selection: $scope) {
                    ForEach(ActivityStatement.Scope.allCases, id: \.self) { value in
                        Text(value.rawValue).tag(value)
                    }
                }
                .pickerStyle(.segmented)
                .listRowInsets(EdgeInsets(top: 3, leading: 0, bottom: 3, trailing: 0))
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("statement.filter")
                let entries = report.records(matching: scope)
                if entries.isEmpty {
                    Text("No matching activity in this period.")
                        .font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("statement.empty")
                }
                ForEach(entries) { item in
                    NavigationLink(value: BankLink.activity(item.id)) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(dateLabel(item.day)).font(.caption).foregroundStyle(.secondary)
                            ActivityRow(record: item)
                        }
                    }.accessibilityIdentifier("statement." + item.name)
                }
            }
        }
        .navigationTitle("Balance details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func line(_ title: String, _ amount: Int, _ tint: Color = .primary) -> some View {
        LabeledContent(title) {
            Text(Cash.string(amount)).monospacedDigit().foregroundStyle(tint)
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}
