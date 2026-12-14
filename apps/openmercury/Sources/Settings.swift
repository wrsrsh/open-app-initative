import SwiftUI

struct Switcher: View {
    @Binding var book: Wallet
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(book.workspaces) { space in
                        Button {
                            book.select(space.id)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: space.personal ? "person" : "building.2")
                                    .frame(width: 39, height: 39)
                                    .background(Color.iris.opacity(0.12), in: .rect(cornerRadius: 10))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(space.title).foregroundStyle(Color.primary)
                                    Text(space.personal ? "Personal example" : "Business example")
                                        .font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if space.id == book.selected { Image(systemName: "checkmark") }
                            }
                        }.accessibilityIdentifier("workspace." + space.id)
                    }
                } footer: { Text("Each example has its own accounts, spending limits and transaction history.") }
            }
            .navigationTitle("Switch accounts").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Close", systemImage: "xmark") { dismiss() } }
        }
    }
}

struct Profile: View {
    @Binding var book: Wallet
    @Environment(\.dismiss) private var dismiss
    @State private var confirm = false
    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        BrandMark(variant: book.emblem).frame(width: 46).foregroundStyle(Color.iris)
                        VStack(alignment: .leading) {
                            Text(book.current.title).font(.headline)
                            Text("Demo on this device").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                Section {
                    NavigationLink { Appearance(book: $book) } label: {
                        Label("Appearance", systemImage: "circle.lefthalf.filled")
                    }.accessibilityIdentifier("settings.appearance")
                    NavigationLink { NoticePreferences(space: $book.current) } label: {
                        Label("Notifications", systemImage: "bell")
                    }.accessibilityIdentifier("settings.notices")
                    Toggle("Hide overview amounts", isOn: $book.hideOverviewAmounts)
                        .accessibilityIdentifier("settings.hide")
                }
                Section {
                    Button("View introduction") { dismiss(); book.welcomed = false }
                    Button("Reset example data", role: .destructive) { confirm = true }
                } footer: {
                    Text("Demo only. No banking, wallet or investment services. Local examples and your edits are erased when you reset.")
                }
            }.navigationTitle("Settings")
            .toolbar {
                Button("Close", systemImage: "xmark") { dismiss() }.accessibilityIdentifier("profile.close")
            }
            .confirmationDialog("Reset both example accounts?", isPresented: $confirm) {
                Button("Reset examples", role: .destructive) { dismiss(); book = Wallet() }
            }
        }
    }
}

struct NoticePreferences: View {
    @Binding var space: Workspace
    var body: some View {
        Form {
            Section {
                Toggle("Incoming transactions", isOn: $space.notifyIncoming)
                Toggle("Outgoing transactions", isOn: $space.notifyOutgoing).accessibilityIdentifier("notify.outgoing")
                Toggle("Requests to review", isOn: $space.notifyRequests)
            } header: { Text(space.title) } footer: {
                Text("These preferences stay in the local example. No push notifications are sent.")
            }
        }.navigationTitle("Notifications").navigationBarTitleDisplayMode(.inline)
    }
}

struct Appearance: View {
    @Binding var book: Wallet
    private let colors: [Color] = [.white, Color(white: 0.97),
                                   Color(red: 0.31, green: 0.31, blue: 0.46),
                                   Color(red: 0.81, green: 0.8, blue: 0.98)]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                Text("Appearance").font(.system(size: 27, weight: .medium)).tracking(-0.35)
                    .padding(.bottom, 17).accessibilityAddTraits(.isHeader)
                Text("Theme").font(.title3.weight(.medium))
                HStack(spacing: 21) {
                    ForEach(Wallet.Theme.allCases, id: \.self) { choice in
                        Button {
                            book.theme = choice
                        } label: {
                            VStack(spacing: 10) {
                                ThemeTile(style: choice).frame(maxHeight: 136)
                                Text(choice.rawValue).font(.subheadline.weight(.medium)).foregroundStyle(Color.primary)
                                indicator(book.theme == choice)
                            }
                        }
                        .accessibilityIdentifier("theme." + choice.rawValue)
                        .accessibilityAddTraits(book.theme == choice ? .isSelected : [])
                    }
                }.padding(20).background(Color.panel, in: .rect(cornerRadius: 12))
                Text("Profile mark").font(.title3.weight(.medium)).padding(.top, 19)
                HStack(spacing: 16) {
                    ForEach(0..<4) { index in
                        Button {
                            book.emblem = index
                        } label: {
                            VStack {
                                BrandMark(variant: index).padding(7)
                                    .foregroundStyle(index == 2 ? Color.white : Color(red: 0.2, green: 0.2, blue: 0.31))
                                    .background(colors[index], in: .rect(cornerRadius: 13))
                                    .frame(maxWidth: 60, maxHeight: 60)
                                indicator(book.emblem == index)
                            }
                        }
                        .accessibilityLabel("Profile mark \(index+1)")
                        .accessibilityIdentifier("emblem.\(index)")
                        .accessibilityAddTraits(book.emblem == index ? .isSelected : [])
                    }
                }.padding(20).background(Color.panel, in: .rect(cornerRadius: 12))
            }.padding(.horizontal, 23).padding(.top, 13).padding(.bottom, 28)
        }
        .navigationBarTitleDisplayMode(.inline)
    }
    private func indicator(_ selected: Bool) -> some View {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(selected ? Color.iris : Color.secondary.opacity(0.25)).font(.title2)
    }
}

struct ThemeTile: View {
    let style: Wallet.Theme
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if style != .dark { sample(false) }
                if style != .light {
                    sample(true).mask(alignment: .trailing) {
                        Rectangle().frame(width: style == .auto ? proxy.size.width / 2 : proxy.size.width)
                    }
                }
            }.clipShape(.rect(cornerRadius: 7))
        }.aspectRatio(0.6, contentMode: .fit).allowsHitTesting(false).accessibilityHidden(true)
    }
    private func sample(_ dark: Bool) -> some View {
        let tint = dark ? Color.white : Color.indigo
        return VStack(alignment: .leading, spacing: 10) {
            Capsule().fill(tint.opacity(0.4)).frame(width: 35, height: 5)
            BalanceGraph(values: [3, 6, 9, 7, 5, 6, 10, 14, 13], selected: .constant(nil))
                .opacity(dark ? 0.42 : 0.64)
            Capsule().fill(tint.opacity(0.16)).frame(height: 6)
            Capsule().fill(tint.opacity(0.3)).frame(width: 28, height: 5)
        }.padding(9).background(dark ? Color(red: 0.11, green: 0.11, blue: 0.18) : .white)
    }
}
