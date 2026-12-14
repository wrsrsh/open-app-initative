import SwiftUI

/// The example shows a suffix only. The line work and studio mark are
/// decorative and contain no number, magnetic data or payment network.
struct CardFace: View {
    let card: DemoCard
    var mock = false

    var body: some View {
        GeometryReader { frame in
            let unit = frame.size.width / 350
            ZStack {
                background
                if mock {
                    BrandMark(variant: 1).foregroundStyle(.secondary)
                        .frame(width: 47).position(x: 296, y: 49)
                    studioMark(outlined: true).position(x: 286, y: 169)
                    Text("Lunch").font(.system(size: 13, weight: .light))
                        .frame(width: 200, alignment: .leading).position(x: 126, y: 175)
                } else {
                    studioMark(outlined: false).position(x: 302, y: 43)
                    BrandMark(variant: 1).frame(width: 39).foregroundStyle(.tertiary)
                        .position(x: 312, y: 182)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(card.title).font(.system(size: 15, weight: .medium))
                        Text(verbatim: "•••• •••• •••• " + card.suffix)
                            .font(.system(size: 13, design: .monospaced))
                    }.lineLimit(1).frame(width: 230, alignment: .leading).position(x: 138, y: 180)
                }
                HStack(spacing: 7) {
                    Circle().fill(card.frozen ? Color.iris : Color.gain).frame(width: 7)
                    Text(card.frozen ? "FROZEN" : "ACTIVE")
                        .font(.system(size: 11, weight: .medium)).tracking(1)
                }
                .frame(width: 150, alignment: .leading).position(x: 99, y: 31)
                chip.position(x: 46, y: 91)
            }
            .foregroundStyle(Color(red: 0.18, green: 0.19, blue: 0.24))
            .frame(width: 350, height: 220)
            .scaleEffect(unit, anchor: .topLeading)
            .environment(\.colorScheme, .light)
        }
        .aspectRatio(350.0 / 220, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.title + " · Demo card ending in " + card.suffix)
        .accessibilityValue(card.frozen ? "Frozen" : "Active")
        .accessibilityIdentifier("card.face")
    }

    private var background: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(.linearGradient(colors: [
                .white, Color(red: 0.99, green: 0.99, blue: 1), Color(red: 0.965, green: 0.972, blue: 0.99)
            ], startPoint: .topTrailing, endPoint: .bottomLeading))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(.black.opacity(0.08), lineWidth: 1))
            .shadow(color: .black.opacity(0.045), radius: 2, y: 0.5)
    }

    private var chip: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5)
                .fill(.linearGradient(colors: [Color(white: 0.95), .white, Color(white: 0.95)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: 5).stroke(lineWidth: 0.9)
            Path { trace in
                for y in [CGFloat(10), 21] {
                    trace.move(to: CGPoint(x: 0, y: y))
                    trace.addLine(to: CGPoint(x: 15, y: y))
                    trace.move(to: CGPoint(x: 29, y: y))
                    trace.addLine(to: CGPoint(x: 44, y: y))
                }
                for x in [CGFloat(15), 29] {
                    trace.move(to: CGPoint(x: x, y: 0))
                    trace.addLine(to: CGPoint(x: x, y: 31))
                }
            }.stroke(lineWidth: 0.8)
            RoundedRectangle(cornerRadius: 4).fill(.white)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(lineWidth: 0.8)).frame(width: 15, height: 16)
        }
        .foregroundStyle(Color(red: 0.72, green: 0.76, blue: 0.8))
        .frame(width: 44, height: 31)
    }

    private func studioMark(outlined: Bool) -> some View {
        VStack(spacing: 4) {
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    let mark = RoundedRectangle(cornerRadius: 11)
                    mark.fill(outlined ? .clear : Color(white: 0.14 + Double(i) * 0.27).opacity(0.86))
                        .overlay(mark.stroke(Color(white: 0.44), lineWidth: outlined ? 0.8 : 0.25))
                        .frame(width: 29, height: 34)
                        .rotationEffect(.degrees(25)).offset(x: CGFloat(i - 1) * 13)
                }
            }.frame(width: 60, height: 38)
            if !outlined {
                Text("DEMO").font(.system(size: 8, weight: .medium)).tracking(1.8).foregroundStyle(.secondary)
            }
        }
    }
}

struct CardRow: View {
    let card: DemoCard
    var body: some View {
        HStack(spacing: 12) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 4).fill(Color.panel).frame(width: 36, height: 23)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(.quaternary))
                Image(systemName: card.frozen ? "snowflake" : "rectangle.roundedtop")
                    .font(.system(size: 8)).padding(4)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(card.title).lineLimit(1)
                    if card.favorite { Image(systemName: "star.fill").font(.caption).foregroundStyle(.yellow) }
                }
                Text("•• \(card.suffix)  ·  \(card.frozen ? "Frozen" : "Virtual Debit")")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
        }.frame(maxWidth: .infinity, minHeight: 43).contentShape(Rectangle())
    }
}

struct Cards: View {
    let space: Workspace
    let openCard: (String) -> Void
    var body: some View {
        List {
            Section("Virtual cards") {
                ForEach(space.cards.sorted { $0.favorite && !$1.favorite }) { card in
                    Button { openCard(card.id) } label: { CardRow(card: card) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("card." + card.id)
                }
            }
            Text("These cards are examples. They have no usable number or wallet connection.")
                .font(.footnote).foregroundStyle(.secondary).listRowBackground(Color.clear)
        }
        .navigationTitle("Cards")
    }
}

struct CardView: View {
    @Binding var space: Workspace
    let id: String
    @Environment(\.dismiss) private var dismiss
    @State private var checkingFreeze = false
    @State private var limit = false
    @State private var about: String?
    var body: some View {
        if let i = space.cards.firstIndex(where: { $0.id == id }) {
            let card = space.cards[i]
            let budget = CardBudget(card, space: space)
            ScrollView {
                VStack(spacing: 20) {
                    CardFace(card: card)
                    shortcuts(for: card)
                    VStack(spacing: 24) {
                        LabeledContent("Card type", value: "Virtual Debit")
                        if let account = space.account(card.pocket) {
                            NavigationLink(value: BankLink.account(card.pocket)) {
                                HStack { Text("Account").foregroundStyle(Color.primary); Spacer(); Text(account.label) }
                            }
                            .accessibilityIdentifier("card.account")
                        }
                    }.font(.callout).padding(.vertical, 9)
                    Divider().padding(.horizontal, -21)
                    CardBudgetPanel(budget: budget) { limit = true }
                    Text(explanation(for: card, budget: budget))
                        .font(.footnote).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier(card.frozen ? "frozen" : "active")
                }.padding(.horizontal, 21).padding(.vertical, 19)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close demo card", systemImage: "xmark") { dismiss() }
                        .foregroundStyle(.primary).accessibilityIdentifier("card.close")
                }.sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .topBarTrailing) {
                    Button(card.favorite ? "Unstar" : "Star", systemImage: card.favorite ? "star.fill" : "star") {
                        space.cards[i].favorite.toggle()
                    }
                    .foregroundStyle(card.favorite ? Color.iris : Color.primary)
                    .accessibilityIdentifier("card.star")
                    .accessibilityAddTraits(card.favorite ? .isSelected : [])
                }.sharedBackgroundVisibility(.hidden)
            }
            .alert(card.frozen ? "Unfreeze this demo card?" : "Freeze this demo card?", isPresented: $checkingFreeze) {
                Button(card.frozen ? "Unfreeze card" : "Freeze card") { space.cards[i].frozen.toggle() }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Demo card", isPresented: Binding(get: { about != nil }, set: { if !$0 { about = nil } })) {
                Button("OK") { about = nil }
            } message: { Text(about ?? "") }
            .sheet(isPresented: $limit) {
                LimitEditor(space: $space, id: id).presentationDetents([.medium])
            }
        }
    }
    private func shortcuts(for card: DemoCard) -> some View {
        HStack(spacing: 6) {
            Button("Number", systemImage: "creditcard") {
                about = "This example card only has a display suffix ending in \(card.suffix)."
            }.accessibilityIdentifier("card.number")
            Button("Wallet", systemImage: "wallet.bifold") {
                about = "Example cards cannot be added to a real wallet."
            }.accessibilityIdentifier("card.wallet")
            Button(card.frozen ? "Unfreeze" : "Freeze", systemImage: "snowflake") {
                checkingFreeze = true
            }.accessibilityIdentifier("card.freeze")
        }
        .buttonStyle(.bordered).buttonBorderShape(.capsule)
        .font(.subheadline).lineLimit(1).minimumScaleFactor(0.72)
    }

    private func explanation(for card: DemoCard, budget: CardBudget) -> String {
        if card.frozen { return "This demo card is frozen. Unfreeze to make the unused amount available." }
        if budget.excess > 0 {
            return "Today’s activity already exceeds the new limit by \(Cash.string(budget.excess)). Earlier purchases are unchanged."
        }
        return "This example uses the lower of the account’s available balance and the unused daily limit. Holds on the account reduce that balance."
    }
}

private struct CardBudgetPanel: View {
    let budget: CardBudget
    let edit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(Cash.string(budget.posted) + " spent today").font(.callout)
            usage
            VStack(alignment: .leading, spacing: 9) {
                Button(action: edit) {
                    HStack(spacing: 5) {
                        Text("Daily spending limit")
                        Spacer()
                        Text(Cash.string(budget.limit)).monospacedDigit()
                        Image(systemName: "chevron.forward").font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(minHeight: 30).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("card.limit")
                Divider()
                line("Posted", budget.posted, Color.iris, id: "posted")
                line("Pending", budget.pending, Color.iris.opacity(0.55), id: "pending")
                line("Unavailable", budget.restricted, .gray.opacity(0.32), id: "unavailable")
                line("Available to spend", budget.available, Color.gain, id: "available")
            }
            .font(.subheadline).padding(12)
            .background(Color.panel, in: .rect(cornerRadius: 10))
        }
    }

    private var usage: some View {
        GeometryReader { frame in
            let unit = frame.size.width / CGFloat(max(1, budget.limit))
            HStack(spacing: 0) {
                Rectangle().fill(Color.iris).frame(width: unit * CGFloat(budget.posted))
                Rectangle().fill(Color.iris.opacity(0.55)).frame(width: unit * CGFloat(budget.pending))
                Rectangle().fill(.gray.opacity(0.12)).frame(width: unit * CGFloat(budget.restricted))
            }
            .frame(width: frame.size.width, alignment: .leading)
            .clipShape(.rect(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(.tertiary))
        }
        .frame(height: 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Daily card activity including pending")
        .accessibilityValue(Cash.string(budget.used) + " of " + Cash.string(budget.limit))
    }

    private func line(_ title: String, _ amount: Int, _ tint: Color, id: String) -> some View {
        HStack(spacing: 7) {
            Circle().fill(tint).frame(width: 10, height: 10)
            Text(title)
            Spacer()
            Text(Cash.string(amount)).monospacedDigit()
                .foregroundStyle(tint == .gain ? Color.gain : Color.primary)
                .accessibilityIdentifier("card." + id)
        }
    }
}

struct LimitEditor: View {
    @Binding var space: Workspace
    let id: String
    @State private var text = ""
    @State private var error = false
    @Environment(\.dismiss) private var dismiss

    private var proposal: CardBudget? {
        var copy = space
        guard copy.setLimit(id, text: text), let card = copy.cards.first(where: { $0.id == id }) else {
            return nil
        }
        return CardBudget(card, space: copy)
    }

    var body: some View {
        NavigationStack {
            Form {
                if let card = space.cards.first(where: { $0.id == id }) {
                    Section {
                        LabeledContent("Current limit", value: Cash.string(card.limit))
                        HStack {
                            Text("$").foregroundStyle(.secondary)
                            TextField("New daily limit", text: $text).keyboardType(.decimalPad)
                                .accessibilityIdentifier("limit.amount")
                            if !text.isEmpty {
                                Button("Clear", systemImage: "xmark.circle.fill") {
                                    text = ""
                                }.labelStyle(.iconOnly).buttonStyle(.plain)
                                .accessibilityIdentifier("limit.clear")
                            }
                        }
                        if error {
                            Text("Enter an amount from $0.01 to $100,000.00, without commas.")
                                .font(.footnote).foregroundStyle(.red).accessibilityIdentifier("limit.error")
                        }
                    } header: { Text(card.title + " · Demo card") }
                    if let proposal {
                        Section {
                            LabeledContent("Available to spend") {
                                Text(Cash.string(proposal.available))
                                    .monospacedDigit().foregroundStyle(Color.gain)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Available to spend")
                            .accessibilityValue(Cash.string(proposal.available))
                            .accessibilityIdentifier("limit.preview")
                        } header: { Text("With this limit") } footer: {
                            if card.frozen {
                                Text("This card is frozen. Changing its limit won’t unfreeze it.")
                            } else if proposal.excess > 0 {
                                Text("Today’s activity is \(Cash.string(proposal.excess)) above this limit. Earlier purchases stay on the card.")
                            } else {
                                Text("Today’s purchases and account holds still apply.")
                            }
                        }
                    }
                }
            }
            .onChange(of: text) { error = false }
            .navigationTitle("Daily spending limit").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("limit.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if space.setLimit(id, text: text) { dismiss() } else { error = true }
                    }.accessibilityIdentifier("limit.save")
                }
            }
        }
    }
}
