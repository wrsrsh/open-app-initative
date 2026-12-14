import SwiftUI

@main
struct OpenMercury: App {
    @State private var book: Wallet
    private let storage: UserDefaults

    init() {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-study") {
            storage = UserDefaults(suiteName: "OpenMercury.Examples")!
            if args.contains("-reset") { storage.removeObject(forKey: "ledger") }
        } else { storage = .standard }
        _book = State(initialValue: Wallet.restore(storage.data(forKey: "ledger")))
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if book.welcomed { BankShell(book: $book) }
                else { Introduction(book: $book) }
            }
            .tint(Color.iris)
            .preferredColorScheme(book.theme == .auto ? nil : book.theme == .dark ? .dark : .light)
            .onChange(of: book) {
                if let value = try? JSONEncoder().encode(book) { storage.set(value, forKey: "ledger") }
            }
        }
    }
}

extension Color {
    static let iris = Color(red: 0.32, green: 0.39, blue: 0.91)
    static let gain = Color(red: 0.06, green: 0.59, blue: 0.46)
    static let spend = Color(red: 0.86, green: 0.3, blue: 0.51)
    static let panel = Color(uiColor: .secondarySystemBackground)
}

struct BrandMark: View {
    var variant = 0
    var body: some View {
        ZStack {
            Circle().stroke(lineWidth: 0.8)
            ForEach(0..<(8 + variant * 2), id: \.self) { n in
                Ellipse().inset(by: 2).scale(x: 0.43 + 0.045 * CGFloat(variant), y: 1)
                    .stroke(lineWidth: 0.7)
                    .rotationEffect(.degrees(Double(n) * 180 / Double(8 + variant * 2)))
            }
            Circle().fill().scaleEffect(0.18)
        }
        .aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
    }
}

struct PrimaryAction: ButtonStyle {
    var secondary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.medium))
            .foregroundStyle(secondary ? Color.iris : Color.white)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(secondary ? Color(uiColor: .systemBackground) : Color.iris, in: Capsule())
            .shadow(color: Color.black.opacity(0.055), radius: 10, y: 2)
            .opacity(configuration.isPressed ? 0.63 : 1)
    }
}

struct Introduction: View {
    @Binding var book: Wallet
    @State private var page = 0
    @State private var explain = false
    private let copy = [
        ("Smart, intuitive\nbusiness banking* for\n$0/month", "Explore a simulated business account.", "Demo"),
        ("Scale with confidence", "Issue virtual cards with custom limits for everyone on your team.", "Cards"),
        ("See where it goes", "Track purchases with notes and receipts, all in one place.", "Spending"),
        ("Move money with clarity", "Review both accounts together before saving a transfer.", "Transfers"),
        ("An inbox for your team", "Review and resolve requests as they arrive.", "Review"),
        ("Business and personal", "Keep your studio and savings separate in the same app.", "Spaces")
    ]
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                BrandMark().frame(width: 28)
                Text("MERCURY").font(.footnote.weight(.medium)).tracking(3)
                Spacer()
                Button("About this demo", systemImage: "qrcode") { explain = true }
                    .labelStyle(.iconOnly).foregroundStyle(.primary).frame(width: 44, height: 44)
                    .background(.background, in: Circle()).shadow(color: .black.opacity(0.08), radius: 6)
                    .accessibilityIdentifier("demo.info")
            }.padding(.horizontal, 21).padding(.bottom, 16)
            TabView(selection: $page) {
                ForEach(copy.indices, id: \.self) { i in
                    VStack(alignment: .leading, spacing: 12) {
                        Text(copy[i].0)
                            .font(.system(size: i == 0 ? 32 : 29, weight: .medium))
                            .tracking(-0.85).lineLimit(3).minimumScaleFactor(0.73)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("intro.\(i)")
                        if i != 0 { Text(copy[i].1).font(.body).lineLimit(3, reservesSpace: true).minimumScaleFactor(0.82) }
                        DemoArtwork(page: i).frame(maxHeight: .infinity).clipShape(.rect(cornerRadius: 23))
                            .padding(.top, 11)
                    }
                    .padding(.horizontal, 21).tag(i)
                }
            }.tabViewStyle(.page(indexDisplayMode: .never))
            HStack(spacing: 0) {
                ForEach(copy.indices, id: \.self) { index in
                    Button {
                        withAnimation { page = index }
                    } label: {
                        Capsule().fill(.primary.opacity(page == index ? 0.28 : 0.12))
                            .frame(width: page == index ? 11 : 7, height: 7)
                            .frame(width: 19, height: 40).contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityLabel(copy[index].2)
                    .accessibilityValue("Page \(index + 1) of \(copy.count)")
                    .accessibilityAddTraits(index == page ? .isSelected : [])
                    .accessibilityIdentifier("intro.page.\(index)")
                }
            }.frame(height: 40)
            VStack(spacing: 10) {
                Button("Open demo account") { book.welcomed = true }
                    .buttonStyle(PrimaryAction()).accessibilityIdentifier("demo.start")
                Button("About this demo") { explain = true }.buttonStyle(PrimaryAction(secondary: true))
                Text("* Fictional accounts on this device. No banking service.").font(.caption2).foregroundStyle(.secondary)
            }.padding(.horizontal, 21).padding(.bottom, 6)
        }
        .sheet(isPresented: $explain) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 17) {
                    BrandMark().frame(width: 48)
                    Text("Explore the example").font(.title.bold())
                    Text("All balances, cards, transfers and fees belong to an offline example. No account is opened. No money moves. Don’t enter personal or financial information.")
                    Button("Return to introduction") { explain = false }.buttonStyle(PrimaryAction())
                }.padding(25)
            }.presentationDetents([.medium])
        }
    }
}

struct DemoArtwork: View {
    let page: Int
    var body: some View {
        GeometryReader { proxy in
            let fit = min(proxy.size.width / 350, proxy.size.height / 380)
            ZStack {
                LinearGradient(colors: page == 0 ? [.init(red: 0.58, green: 0.65, blue: 0.83), .init(red: 0.89, green: 0.85, blue: 0.9)] : [.init(red: 0.8, green: 0.81, blue: 0.92), .init(red: 0.92, green: 0.94, blue: 1)], startPoint: .topLeading, endPoint: .bottomTrailing)
                if page == 0 {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(LinearGradient(colors: [Color(red: 0.8, green: 0.74, blue: 0.72), .white],
                                             startPoint: .bottomLeading, endPoint: .topTrailing))
                        .frame(width: 292*fit, height: 21*fit).offset(x: -9*fit, y: 181*fit)
                    Capsule().fill(Color(red: 0.29, green: 0.16, blue: 0.13))
                        .frame(width: 6*fit, height: 251*fit).rotationEffect(.degrees(4))
                        .offset(x: 123*fit, y: -83*fit)
                    ForEach(0..<4, id: \.self) { i in
                        Ellipse()
                            .fill(.linearGradient(colors: [Color(red: 0.73, green: 0.32, blue: 0.26),
                                                           Color(red: 0.35, green: 0.10, blue: 0.17)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 62*fit, height: 109*fit)
                            .rotationEffect(.degrees(Double(i) * 18 - 34))
                            .offset(x: (130 + CGFloat(i)*13)*fit, y: (-114 - CGFloat(i)*8)*fit)
                    }
                    RoundedRectangle(cornerRadius: 34)
                        .fill(.linearGradient(colors: [Color(red: 0.99, green: 0.96, blue: 0.89),
                                                       Color(red: 0.78, green: 0.7, blue: 0.61)],
                                              startPoint: .top, endPoint: .bottomTrailing))
                        .frame(width: 218*fit, height: 190*fit).rotationEffect(.degrees(-6))
                        .offset(x: 144*fit, y: 155*fit)
                    VStack(alignment: .leading, spacing: 13) {
                        Capsule().fill(.black).frame(width: 54, height: 13).frame(maxWidth: .infinity)
                        Text("Morrow   ⌄").font(.caption)
                        Text("Mercury balance").font(.caption2)
                        Text("$12,875.00").font(.title3.weight(.medium)).monospacedDigit()
                        BalanceGraph(values: [1,4,5,3,9,16,12,14,21,20,24,16,19,26,30,28,33], selected: .constant(nil))
                        Text("Accounts  ›").font(.caption.weight(.semibold))
                        Label("Checking    •• 0641", systemImage: "building.columns").font(.caption2)
                        Spacer()
                        Image(systemName: "house").frame(maxWidth: .infinity)
                    }
                    .foregroundStyle(.black).padding(11).frame(width: 165, height: 325).background(.white, in: .rect(cornerRadius: 22))
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(.black, lineWidth: 6))
                    .shadow(color: .black.opacity(0.26), radius: 10, x: 7, y: 12)
                    .rotationEffect(.degrees(-1)).scaleEffect(fit * 0.9).offset(x: -16*fit, y: 21*fit)
                } else if page == 1 {
                    ForEach(-1...1, id: \.self) { n in
                        CardFace(card: Workspace.studio.cards[0], mock: true)
                            .frame(width: 250).blur(radius: n == 0 ? 0 : 3).opacity(n == 0 ? 1 : 0.23)
                            .shadow(color: .black.opacity(0.13), radius: 12, y: 7)
                            .offset(y: CGFloat(n) * 186).scaleEffect(fit)
                    }
                } else {
                    WelcomeStudy(page: page).scaleEffect(fit)
                }
            }.frame(width: proxy.size.width, height: proxy.size.height).clipped().allowsHitTesting(false)
        }.accessibilityHidden(true)
    }
}

enum BankLink: Hashable {
    case statement(LedgerWindow), activity(UUID), account(String), request(UUID), accounts, allocation
}

enum BankSheet: Identifiable {
    case spaces, move, profile, card(String)
    var id: String {
        switch self {
        case .spaces: "spaces"
        case .move: "move"
        case .profile: "profile"
        case .card(let id): "card." + id
        }
    }
}

struct BankShell: View {
    @Binding var book: Wallet
    @State private var tab = 0
    @State private var overlay: BankSheet?
    private var hide: Bool { book.hideOverviewAmounts }

    var body: some View {
        TabView(selection: $tab) {
            Tab("Home", systemImage: "house", value: 0) { page(0) }
            Tab("Activity", systemImage: "list.bullet", value: 1) { page(1) }
            Tab("Move Money", systemImage: "arrow.left.arrow.right", value: 2) { page(2) }
            Tab("Accounts", systemImage: "building.columns", value: 3) { page(3) }
            Tab("Cards", systemImage: "creditcard", value: 4) { page(4) }
        }
        .id(book.selected).sheet(item: $overlay) { sheet in
            switch sheet {
            case .spaces: Switcher(book: $book).presentationDetents([.medium])
            case .move: TransferForm(space: $book.current)
            case .profile: Profile(book: $book)
            case .card(let id):
                NavigationStack {
                    CardView(space: $book.current, id: id)
                        .navigationDestination(for: BankLink.self) { destination($0) }
                }
                .presentationDragIndicator(.hidden)
            }
        }
    }

    private func page(_ section: Int) -> some View {
        NavigationStack {
            Group {
                switch section {
                case 0:
                    Overview(space: book.current, hidden: hide, showCards: { tab = 4 }) {
                        overlay = .card($0)
                    }
                case 1: TransactionList(space: book.current)
                case 2: Payments(space: book.current) { overlay = .move }
                case 3: Accounts(space: book.current, hide: hide)
                default: Cards(space: book.current) { overlay = .card($0) }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { overlay = .spaces } label: {
                        HStack(spacing: 9) {
                            Text(String(book.current.title.prefix(1))).font(.caption.bold())
                                .frame(width: 30, height: 30).background(Color.iris.opacity(0.14), in: .rect(cornerRadius: 8))
                            Text(book.current.title).font(.subheadline.weight(.medium))
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }.foregroundStyle(.primary).accessibilityIdentifier("workspace.switch")
                }.sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .topBarTrailing) {
                    Button { overlay = .profile } label: {
                        HStack(spacing: 7) {
                            Text("Demo").font(.caption.weight(.medium))
                            BrandMark(variant: book.emblem).frame(width: 23, height: 23)
                                .padding(5).background(Color.iris.opacity(0.11), in: Circle())
                        }
                    }.accessibilityLabel("Demo settings").accessibilityIdentifier("profile")
                }.sharedBackgroundVisibility(.hidden)
            }
            .navigationDestination(for: BankLink.self) { destination($0) }
        }
    }

    @ViewBuilder private func destination(_ route: BankLink) -> some View {
        switch route {
        case .statement(let window): StatementView(space: book.current, window: window)
        case .activity(let id): Receipt(space: $book.current, id: id)
        case .request(let id): RequestView(space: $book.current, id: id)
        case .account(let id): TransactionList(space: book.current, accountID: id)
        case .accounts: Accounts(space: book.current, hide: hide)
        case .allocation: Allocation(space: book.current)
        }
    }
}
