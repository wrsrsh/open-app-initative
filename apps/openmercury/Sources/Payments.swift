import SwiftUI

struct Payments: View {
    let space: Workspace
    let transfer: () -> Void
    var body: some View {
        List {
            Section {
                Button("Transfer between accounts", systemImage: "arrow.left.arrow.right", action: transfer)
                    .accessibilityIdentifier("transfer.start")
            } footer: {
                Text("Example workspace. This updates only the local ledger.")
            }
            Section("Needs approval · \(space.waiting)") {
                if space.waiting == 0 { Text("All caught up").foregroundStyle(.secondary) }
                ForEach(space.requests.filter { $0.state == .waiting }) { request in
                    NavigationLink(value: BankLink.request(request.id)) {
                        HStack {
                            Text(request.name)
                            Spacer()
                            Text(Cash.string(request.cents)).monospacedDigit()
                        }
                    }.accessibilityIdentifier("approval." + request.name)
                }
            }
            if space.requests.contains(where: { $0.state != .waiting }) {
                Section("Reviewed") {
                    ForEach(space.requests.filter { $0.state != .waiting }) { request in
                        NavigationLink(value: BankLink.request(request.id)) {
                            LabeledContent(request.name, value: request.state.rawValue)
                        }.accessibilityIdentifier("resolved." + request.name)
                    }
                }
            }
            let transfers = space.activity.filter { $0.link != nil && $0.cents < 0 }
            if !transfers.isEmpty {
                Section("Transfers") {
                    ForEach(transfers) { entry in
                        NavigationLink(value: BankLink.activity(entry.id)) { ActivityRow(record: entry) }
                            .accessibilityIdentifier("transfer.entry")
                    }
                }
            }
        }.navigationTitle("Move Money")
    }
}

struct TransferForm: View {
    @Binding var space: Workspace
    @Environment(\.dismiss) private var dismiss
    @State private var from: String
    @State private var destination: String
    @State private var amount = ""
    @State private var note = ""
    @State private var error: String?
    @State private var review: (draft: Transfer, after: Workspace)?
    @State private var receipt: Transfer?
    @FocusState private var entering: Bool

    init(space: Binding<Workspace>) {
        self._space = space
        let accounts = space.wrappedValue.accounts
        _from = State(initialValue: accounts[0].id)
        _destination = State(initialValue: accounts[1].id)
    }
    private var draft: Transfer {
        Transfer(workspace: space.id, from: from, to: destination, cents: Cash.parse(amount) ?? 0, note: note)
    }

    var body: some View {
        NavigationStack {
            if let item = receipt {
                VStack(spacing: 22) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 64)).foregroundStyle(Color.gain)
                    Text("Transfer recorded").font(.title2.weight(.medium)).accessibilityIdentifier("transfer.success")
                    Text(Cash.string(item.cents)).font(.largeTitle.weight(.medium))
                    Text("Moved to \(space.account(item.to)?.title ?? "your account") in this example. No money was sent.")
                        .font(.body).multilineTextAlignment(.center)
                    Text("Reference  \(String(item.id.uuidString.prefix(8)))").font(.caption.monospaced()).foregroundStyle(.secondary)
                    Button("Done") { dismiss() }.buttonStyle(PrimaryAction()).accessibilityIdentifier("transfer.done")
                }.padding(27)
            } else if let review {
                let draft = review.draft
                Form {
                    Section {
                        Text(Cash.string(draft.cents)).font(.largeTitle.weight(.medium)).monospacedDigit()
                        if !draft.note.isEmpty { LabeledContent("Memo", value: draft.note) }
                    } header: { Text("Demo transfer") }
                    Section {
                        projected("From", account: draft.from, after: review.after, id: "source")
                        projected("To", account: draft.to, after: review.after, id: "destination")
                        LabeledContent("Combined balance", value: Cash.string(review.after.total))
                            .font(.subheadline.weight(.medium)).monospacedDigit()
                    } header: { Text("After transfer") } footer: {
                        Text("Pending holds reduce the available amount. This example makes two local entries. The combined balance stays the same.")
                    }
                    if let error { Text(error).foregroundStyle(.red) }
                    Button("Record demo transfer") {
                        // A stale or repeated callback always uses the same review ID.
                        guard receipt == nil else { return }
                        if space.post(draft) {
                            receipt = draft
                            self.review = nil
                        } else { error = space.problem(draft) }
                    }.accessibilityIdentifier("transfer.confirm")
                }
                .navigationTitle("Review transfer").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Edit") { self.review = nil; error = nil }.accessibilityIdentifier("transfer.edit")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cancel") { dismiss() }.accessibilityIdentifier("transfer.cancel")
                    }
                }
            } else {
                Form {
                    Section {
                        Picker("From", selection: $from) {
                            ForEach(space.accounts) { item in Text(item.label).tag(item.id) }
                        }.pickerStyle(.menu).accessibilityIdentifier("transfer.from")
                        Picker("To", selection: $destination) {
                            ForEach(space.accounts) { item in Text(item.label).tag(item.id) }
                        }.pickerStyle(.menu).accessibilityIdentifier("transfer.to")
                        Button("Swap accounts", systemImage: "arrow.up.arrow.down") {
                            let previous = from
                            from = destination
                            destination = previous
                        }
                        .disabled(from == destination)
                        .accessibilityIdentifier("transfer.swap")
                    } footer: {
                        Text(Cash.string(space.available(from)) + " available after holds")
                    }
                    Section("Amount") {
                        HStack {
                            Text("$").foregroundStyle(.secondary)
                            TextField("0.00", text: $amount).keyboardType(.decimalPad)
                                .accessibilityIdentifier("transfer.amount")
                                .onChange(of: amount) { error = nil }
                        }.font(.title2.monospacedDigit()).focused($entering)
                        TextField("Optional memo", text: $note)
                    }
                    if let error {
                        Text(error).foregroundStyle(.red).font(.footnote).accessibilityIdentifier("transfer.error")
                    }
                    Button("Review transfer") {
                        entering = false
                        let value = draft
                        error = space.problem(value)
                        if error == nil, let after = space.preview(value) {
                            review = (value, after)
                        }
                    }.accessibilityIdentifier("transfer.review")
                    Text("This demonstration cannot send money to a bank or third party.")
                        .font(.footnote).foregroundStyle(.secondary).listRowBackground(Color.clear)
                }
                .navigationTitle("Transfer").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }.accessibilityIdentifier("transfer.cancel")
                    }
                    if entering {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { entering = false }.accessibilityIdentifier("amount.done")
                        }
                    }
                }
                .onChange(of: from) { error = nil }
                .onChange(of: destination) { error = nil }
            }
        }
    }

    private func projected(_ role: String, account: String, after: Workspace, id: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(role).foregroundStyle(.secondary)
                Spacer()
                Text(after.account(account)?.label ?? "").fontWeight(.medium)
            }
            projectionLine("Posted balance", amount: after.balance(account), id: id + ".posted")
            projectionLine("Available", amount: after.available(account), id: id + ".available")
        }
        .font(.subheadline).padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }

    private func projectionLine(_ label: String, amount: Int, id: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(Cash.string(amount)).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(Cash.string(amount))
        .accessibilityIdentifier("transfer." + id)
    }
}

struct RequestView: View {
    @Binding var space: Workspace
    let id: UUID
    @State private var note = ""
    @State private var decision: RequestItem.Resolution?
    @FocusState private var focused: Bool
    var body: some View {
        if let item = space.requests.first(where: { $0.id == id }) {
            Form {
                Section {
                    Text(item.name).font(.headline)
                    Text(Cash.string(item.cents)).font(.title)
                    LabeledContent("Status", value: item.state.rawValue)
                } footer: {
                    Text("Approval records a local decision. It does not create a transfer or send money.")
                }
                if item.state == .waiting {
                    TextField("Review note", text: $note).focused($focused).accessibilityIdentifier("request.note")
                    Button("Approve demo request") {
                        focused = false; decision = .accepted
                    }.accessibilityIdentifier("request.approve")
                    Button("Decline", role: .destructive) { focused = false; decision = .declined }
                } else {
                    Label(item.state.rawValue, systemImage: item.state == .accepted ? "checkmark.circle.fill" : "xmark.circle")
                        .accessibilityIdentifier("request.result")
                    if !item.note.isEmpty { Text(item.note) }
                }
            }
            .navigationTitle("Review request").navigationBarTitleDisplayMode(.inline)
            .alert("Save this decision?", isPresented: Binding(get: { decision != nil }, set: { if !$0 { decision = nil } }), presenting: decision) { value in
                Button("Confirm") { _ = space.resolve(id, as: value, note: note) }
                Button("Cancel", role: .cancel) {}
            } message: { value in Text("\(item.name) will be marked \(value.rawValue.lowercased()) in \(space.title).") }
        }
    }
}
