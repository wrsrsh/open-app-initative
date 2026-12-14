import SwiftUI

struct CardFace: View {
    let card: DemoCard
    var mock = false
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(.linearGradient(colors: [.white, Color(red: 0.93, green: 0.94, blue: 0.98)], startPoint: .topTrailing, endPoint: .bottomLeading))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(.black.opacity(0.075), lineWidth: 1))
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    HStack(spacing: 5) {
                        Circle().fill(card.frozen ? Color.iris : Color.gain).frame(width: 7)
                        Text(card.frozen ? "FROZEN" : "ACTIVE").font(.caption2).tracking(1)
                    }
                    Spacer()
                    BrandMark().frame(width: 35)
                }
                Spacer()
                Image(systemName: "simcard").font(.system(size: 26, weight: .light))
                    .rotationEffect(.degrees(90)).foregroundStyle(.secondary)
                Spacer()
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(mock ? "Lunch" : card.title).font(.footnote.weight(.medium))
                        if !mock {
                            Text("••••  ••••  ••••  " + card.suffix).font(.caption.monospaced())
                        }
                    }
                    Spacer()
                    ZStack {
                        Circle().fill(.black.opacity(0.55)).offset(x: -8)
                        Circle().fill(.black.opacity(0.25)).offset(x: 8)
                    }.frame(width: 30, height: 30).padding(.trailing, 6)
                }
            }
            .foregroundStyle(Color(white: 0.2)).padding(19)
        }.aspectRatio(1.59, contentMode: .fit)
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
    var body: some View {
        List {
            Section("Virtual cards") {
                ForEach(space.cards.sorted { $0.favorite && !$1.favorite }) { card in
                    NavigationLink(value: BankLink.card(card.id)) { CardRow(card: card) }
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
    @State private var checkingFreeze = false
    @State private var limit = false
    @State private var about: String?
    var body: some View {
        if let i = space.cards.firstIndex(where: { $0.id == id }) {
            let card = space.cards[i]
            let spent = space.spent(id, pending: false)
            let pending = space.spent(id, pending: true)
            let room = space.spendable(card)
            let excluded = max(0, card.limit - spent - pending - room)
            ScrollView {
                VStack(spacing: 20) {
                    CardFace(card: card)
                    HStack(spacing: 6) {
                        Button("Number", systemImage: "creditcard") {
                            about = "This example card only has a display suffix ending in \(card.suffix)."
                        }
                        Button("Wallet", systemImage: "wallet.bifold") {
                            about = "Example cards cannot be added to a real wallet."
                        }
                        Button(card.frozen ? "Unfreeze" : "Freeze", systemImage: "snowflake") {
                            checkingFreeze = true
                        }.accessibilityIdentifier("card.freeze")
                    }
                    .buttonStyle(.bordered).font(.subheadline).lineLimit(1).minimumScaleFactor(0.7)
                    VStack(spacing: 15) {
                        LabeledContent("Card type", value: "Virtual Debit")
                        if let account = space.account(card.pocket) {
                            NavigationLink(value: BankLink.account(card.pocket)) {
                                HStack { Text("Account").foregroundStyle(Color.primary); Spacer(); Text(account.label) }
                            }
                        }
                    }.font(.subheadline)
                    Divider()
                    VStack(alignment: .leading, spacing: 10) {
                        Text(Cash.string(spent) + " spent today").font(.subheadline)
                        ProgressView(value: Double(min(card.limit, spent + pending)), total: Double(card.limit))
                            .tint(Color.iris).scaleEffect(x: 1, y: 2.3).padding(.vertical, 7)
                        VStack(alignment: .leading, spacing: 9) {
                            Button {
                                limit = true
                            } label: {
                                HStack {
                                    Text("Daily spending limit")
                                    Spacer()
                                    Text(Cash.string(card.limit)).monospacedDigit()
                                    Image(systemName: "chevron.forward").font(.caption)
                                }
                            }.accessibilityIdentifier("card.limit")
                            Divider()
                            line("Posted", spent, Color.iris)
                            line("Pending", pending, Color.iris.opacity(0.55))
                            line("Unavailable", excluded, .gray.opacity(0.32))
                            line("Available to spend", room, Color.gain)
                        }.font(.subheadline).padding(12).background(Color.panel, in: .rect(cornerRadius: 10))
                    }
                    Text(card.frozen ? "Frozen cards have no available spend." : "The smaller of the available account balance and unused limit determines what’s available.")
                        .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier(card.frozen ? "frozen" : "active")
                }.padding(21)
            }
            .navigationTitle("Demo card").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button(card.favorite ? "Unstar" : "Star", systemImage: card.favorite ? "star.fill" : "star") {
                    space.cards[i].favorite.toggle()
                }
            }
            .confirmationDialog(card.frozen ? "Unfreeze this demo card?" : "Freeze this demo card?", isPresented: $checkingFreeze, titleVisibility: .visible) {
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
    private func line(_ title: String, _ amount: Int, _ tint: Color) -> some View {
        HStack(spacing: 7) {
            Circle().fill(tint).frame(width: 10, height: 10)
            Text(title)
            Spacer()
            Text(Cash.string(amount)).monospacedDigit()
                .foregroundStyle(tint == .gain ? Color.gain : Color.primary)
        }
    }
}

struct LimitEditor: View {
    @Binding var space: Workspace
    let id: String
    @State private var text = ""
    @State private var error = false
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                TextField("New daily limit", text: $text).keyboardType(.decimalPad)
                    .accessibilityIdentifier("limit.amount")
                if error {
                    Text("Enter an amount from $0.01 to $100,000.00, without commas.").foregroundStyle(.red)
                }
            }.navigationTitle("Daily spending limit").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if space.setLimit(id, text: text) { dismiss() } else { error = true }
                    }.accessibilityIdentifier("limit.save")
                }
            }
        }
    }
}
