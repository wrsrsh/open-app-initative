import SwiftUI

struct TransactionList: View {
    let space: Workspace
    var accountID: String?
    @State private var query = ""
    @State private var scope = "All"
    private var records: [Activity] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return space.activity.filter { item in
            if let accountID, item.pocket != accountID { return false }
            if scope == "Pending" && !item.pending { return false }
            if scope == "Posted" && item.pending { return false }
            if scope == "Receipts" && !item.hasReceipt { return false }
            return search.isEmpty || [item.name,item.note,item.category].contains(where: { $0.localizedCaseInsensitiveContains(search) })
        }
    }
    var body: some View {
        List {
            if let id = accountID, let account = space.account(id) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(account.label).foregroundStyle(.secondary)
                    Text(Cash.string(space.balance(id))).font(.largeTitle.weight(.medium))
                    Text(Cash.string(space.available(id)) + " available after pending holds").font(.footnote)
                }.listRowSeparator(.hidden)
            }
            Picker("Status", selection: $scope) {
                ForEach(["All", "Posted", "Pending", "Receipts"], id: \.self) { Text($0) }
            }.pickerStyle(.segmented).listRowSeparator(.hidden)
            if records.isEmpty {
                ContentUnavailableView("No matches", systemImage: "text.magnifyingglass",
                                       description: Text("Try a different status or search term."))
            }
            ForEach(Set(records.map(\.day)).sorted(by: >), id: \.self) { day in
                Section(dateLabel(day)) {
                    ForEach(records.filter { $0.day == day }) { record in
                        NavigationLink(value: BankLink.activity(record.id)) { ActivityRow(record: record) }
                            .accessibilityIdentifier("activity." + record.name)
                    }
                }
            }
        }
        .listStyle(.plain)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search transactions")
        .navigationTitle(accountID == nil ? "Transactions" : "Account details")
    }
}

struct Receipt: View {
    @Binding var space: Workspace
    let id: UUID
    @State private var preview = false
    @FocusState private var editing: Bool
    @Environment(\.scenePhase) private var phase
    @State private var memo: String

    init(space: Binding<Workspace>, id: UUID) {
        self._space = space
        self.id = id
        _memo = State(initialValue: space.wrappedValue.activity.first(where: { $0.id == id })?.note ?? "")
    }

    private func saveMemo() {
        guard let i = space.activity.firstIndex(where: { $0.id == id }),
              space.activity[i].note != memo else { return }
        space.activity[i].note = memo
    }
    var body: some View {
        if let i = space.activity.firstIndex(where: { $0.id == id }) {
            let entry = space.activity[i]
            Form {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: entry.symbol).font(.title2).foregroundStyle(Color.iris)
                            .frame(width: 60, height: 60).background(Color.iris.opacity(0.12), in: .circle)
                        Text(entry.name).font(.headline)
                        Text(Cash.string(entry.cents, signed: true)).font(.largeTitle.weight(.medium)).monospacedDigit()
                        Text(entry.pending ? "Pending" : "Posted").font(.subheadline)
                            .foregroundStyle(entry.pending ? Color.orange : Color.gain)
                    }.frame(maxWidth: .infinity).listRowBackground(Color.clear)
                }
                Section {
                    LabeledContent("Date", value: dateLabel(entry.day))
                    LabeledContent("Account", value: space.account(entry.pocket)?.label ?? "Unavailable")
                    if let link = entry.link,
                       let other = space.activity.first(where: { $0.link == link && $0.id != id }) {
                        NavigationLink("View matching entry", value: BankLink.activity(other.id))
                    }
                    Picker("Category", selection: $space.activity[i].category) {
                        ForEach(["Business","Supplies","Income","Travel","Transfer","Food","Rent","Books","Other"], id: \.self) { Text($0) }
                    }.disabled(entry.link != nil)
                }
                Section {
                    TextField("Add a memo", text: $memo, axis: .vertical)
                        .autocorrectionDisabled()
                        .lineLimit(1...4).focused($editing).accessibilityIdentifier("memo")
                    if entry.hasReceipt {
                        Button("View receipt", systemImage: "doc.plaintext") { preview = true }
                            .accessibilityIdentifier("receipt.view")
                        Button("Remove receipt", role: .destructive) { space.activity[i].hasReceipt = false }
                            .accessibilityIdentifier("receipt.remove")
                    } else {
                        Button("Attach sample receipt", systemImage: "paperclip") {
                            editing = false
                            space.activity[i].hasReceipt = true
                            preview = true
                        }.accessibilityIdentifier("receipt.add")
                    }
                } header: { Text("Notes and receipts") } footer: { Text("Keep only fictional notes in the demo.") }
            }
            .navigationTitle("Transaction").navigationBarTitleDisplayMode(.inline)
            .onChange(of: editing) { _, editing in if !editing { saveMemo() } }
            .onChange(of: phase) { _, next in if next != .active { saveMemo() } }
            .onDisappear { saveMemo() }
            .task(id: memo) {
                do {
                    try await Task.sleep(for: .milliseconds(450))
                    if !Task.isCancelled { saveMemo() }
                } catch {}
            }
            .toolbar {
                if editing {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { editing = false }.accessibilityIdentifier("memo.done")
                    }
                }
            }
            .sheet(isPresented: $preview) {
                NavigationStack {
                    VStack(alignment: .leading, spacing: 19) {
                        Text("Sample receipt").font(.title2.bold())
                        Text(entry.name)
                        Text(dateLabel(entry.day))
                        Divider()
                        HStack { Text("Total"); Spacer(); Text(Cash.string(abs(entry.cents))) }
                        Divider()
                        Text("Demo only • " + String(entry.id.uuidString.prefix(8))).font(.caption)
                    }
                    .font(.body.monospaced()).padding(32)
                    .background(.background, in: .rect(cornerRadius: 6)).shadow(color: .black.opacity(0.08), radius: 16)
                    .padding(.horizontal, 36)
                    .toolbar {
                        Button("Done") { preview = false }.accessibilityIdentifier("receipt.close")
                    }
                }.presentationDetents([.medium])
            }
        } else {
            ContentUnavailableView("Transaction unavailable", systemImage: "doc")
        }
    }
}

struct Accounts: View {
    let space: Workspace
    let hide: Bool
    var body: some View {
        List {
            Section {
                Text(hide ? "••••••" : Cash.string(space.total)).font(.largeTitle.weight(.medium)).monospacedDigit()
                ForEach(space.accounts) { item in
                    NavigationLink(value: BankLink.account(item.id)) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text(item.label).font(.headline)
                            HStack {
                                Text(hide ? "••••" : Cash.string(space.balance(item.id)))
                                Spacer()
                                Text(hide ? "" : Cash.string(space.available(item.id)) + " available")
                                    .font(.caption).foregroundStyle(.secondary)
                            }.monospacedDigit()
                        }.padding(.vertical, 5)
                    }.accessibilityIdentifier("account." + item.id)
                }
            } header: { Text(space.title) } footer: {
                Text("The total includes posted activity. Pending holds reduce the amount available for a demo transfer.")
            }
            Section {
                NavigationLink("Balance allocation", value: BankLink.allocation).accessibilityIdentifier("allocation")
            }
        }.navigationTitle("Accounts")
    }
}

struct AllocationBar: View {
    let space: Workspace
    static let colors: [Color] = [Color.iris, .teal, .orange]
    var body: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(Array(space.accounts.enumerated()), id: \.element.id) { i, pocket in
                    Self.colors[i % Self.colors.count]
                        .frame(width: proxy.size.width * CGFloat(space.balance(pocket.id)) / CGFloat(max(1,space.total)))
                }
            }.clipShape(Capsule())
        }.frame(height: 15)
    }
}

struct Allocation: View {
    let space: Workspace
    var body: some View {
        List {
            Section {
                Text(Cash.string(space.total)).font(.title.weight(.medium))
                AllocationBar(space: space)
                ForEach(Array(space.accounts.enumerated()), id: \.element.id) { i, item in
                    let amount = space.balance(item.id)
                    HStack(spacing: 14) {
                        Circle().fill(AllocationBar.colors[i % 3]).frame(width: 11)
                        VStack(alignment: .leading) {
                            Text(item.title)
                            Text(Cash.string(amount)).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text((Double(amount) / Double(max(1,space.total))).formatted(.percent.precision(.fractionLength(1))))
                    }
                }
            } footer: {
                Text("Share of simulated posted balances in \(space.title). Every demo transfer updates these percentages.")
            }
        }
        .navigationTitle("Balance allocation")
    }
}
