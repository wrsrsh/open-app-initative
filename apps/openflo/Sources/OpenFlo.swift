import SwiftUI
import UIKit

@main
struct OpenFloApp: App {
    @StateObject private var journal = Journal()
    @Environment(\.scenePhase) private var phase
    @State private var screenShield: UIWindow?
    var body: some Scene {
        WindowGroup {
            Group {
                if journal.blocked {
                    ContentUnavailableView {
                        Label("Journal unavailable",systemImage:"lock.doc")
                    } description: {
                        Text("The existing journal could not be opened. Unlock this iPhone to try again. Your original file is preserved.")
                    } actions: { Button("Try again",action:journal.retry) }
                } else if journal.prefs.signedOut==true {
                    SignedOutJournal()
                } else if journal.locked {
                    JournalLock()
                } else if journal.book.ready {
                    JournalTabs().id(journal.routeVersion)
                } else {
                    SetupJourney().id(journal.routeVersion)
                }
            }
            .tint(Color.rose)
            .preferredColorScheme(journal.scheme)
            .environmentObject(journal)
            .onOpenURL { url in
                guard url.scheme == "openflo", let route = url.host,
                      ["log","checkin","calendar"].contains(route), journal.book.ready else { return }
                journal.pendingShortcut = route
            }
            .alert("OpenFlo",isPresented: Binding(get:{journal.message != nil}, set:{ if !$0 { journal.message = nil } })) {
                Button("OK",role:.cancel) { journal.message = nil }
                if journal.message?.contains("save") == true || journal.message?.contains("memory") == true {
                    Button("Retry save",action:journal.retry)
                }
            } message: { Text(journal.message ?? "") }
            .onChange(of:phase) { _,state in
                if state == .active {
                    screenShield?.isHidden = true
                    screenShield = nil
                    journal.rollover()
                    if journal.book.ready && journal.prefs.signedOut != true { Task { await journal.reschedule() } }
                } else {
                    if journal.prefs.hideInSwitcher && screenShield == nil,
                       let scene = UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene}).first {
                        let cover = UIWindow(windowScene:scene)
                        cover.rootViewController = UIHostingController(rootView: PrivacyScreen())
                        cover.windowLevel = .alert + 1
                        cover.isUserInteractionEnabled = false
                        cover.isHidden = false
                        screenShield = cover
                    }
                    if state == .background { journal.closeJournal() }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.significantTimeChangeNotification)) { _ in
                journal.rollover()
            }
        }
    }
}

private struct PrivacyScreen: View {
    var body: some View {
        ZStack {
            Color.paper.ignoresSafeArea()
            Image(systemName:"lock.fill").font(.system(size:36,weight:.light)).foregroundStyle(.secondary)
        }
    }
}

enum FloTab: String, Identifiable, CaseIterable {
    case today = "Today"
    case discover = "Insights"
    case chats = "Secret Chats"
    case messages = "Messages"
    case partner = "Partner"
    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .today: "calendar"
        case .discover: "square.grid.2x2"
        case .chats: "bubble.left.and.bubble.right"
        case .messages: "message.circle"
        case .partner: "person.2"
        }
    }
}
enum FloPanel: Identifiable {
    case settings, calendar, period, logging(String), history, battery(Bool), phase, checkIn, sleep, graphs
    case story(String), chat(String), report, article(String), partner, reminders
    var id: String {
        switch self {
        case .settings:"settings"
        case .calendar:"calendar"
        case .period:"period"
        case .logging(let group):"log-"+group
        case .history:"history"
        case .battery(let chat):"battery-\(chat)"
        case .phase:"phase"
        case .checkIn:"check-in"
        case .sleep:"sleep"
        case .graphs:"graphs"
        case .story(let id):"story-"+id
        case .chat(let id):"chat-"+id
        case .report:"report"
        case .article(let id):"article-"+id
        case .partner:"partner"
        case .reminders:"reminders"
        }
    }
}

struct PanelContent: View {
    let panel: FloPanel
    var body: some View {
        switch panel {
        case .settings: FloSettings()
        case .calendar: CycleCalendar()
        case .period: PeriodEditor()
        case .logging(let group): EntryEditor(initialGroup:group)
        case .history: HistoryScreen()
        case .battery(let chat): BatteryScreen(chatFirst:chat)
        case .phase: CycleExplainer()
        case .checkIn: CheckInDeck()
        case .sleep: SleepScreen()
        case .graphs: GraphsScreen()
        case .story(let id): StoryViewer(storyID:id)
        case .article(let id): NavigationStack { ReadingRoom(articleID:id).toolbar { ToolbarItem(placement:.cancellationAction) { CloseFlo() } } }
        case .chat(let id): JournalConversation(topic:id)
        case .report: ReportScreen()
        case .partner: PartnerHome(isModal:true)
        case .reminders: NavigationStack { RemindersScreen().toolbar { ToolbarItem(placement:.cancellationAction) { CloseFlo() } } }
        }
    }
}

struct JournalTabs: View {
    @EnvironmentObject private var journal: Journal
    @State private var tab = FloTab.today
    @State private var panel: FloPanel?
    @State private var entryGroup: EntryTarget?
    @State private var returnTokens = [FloTab:Int]()
    @State private var checkedTabs: Set<FloTab> = [.today]
    private func present(_ panel: FloPanel) {
        if case .logging(let name) = panel { entryGroup = EntryTarget(name:name) }
        else { self.panel = panel }
    }
    @ViewBuilder private func destination(_ item:FloTab) -> some View {
        switch item {
        case .today: TodayScreen(present:present)
        case .discover: InsightsHome()
        case .chats: CommunityHome()
        case .messages: InboxScreen()
        case .partner: PartnerHome()
        }
    }
    var body: some View {
        VStack(spacing:0) {
            ZStack {
                ForEach(FloTab.allCases.filter {checkedTabs.contains($0)}) { item in
                    destination(item)
                        .id(item.rawValue + String(returnTokens[item] ?? 0))
                        // Retain each path and scroll position while keeping its UIKit
                        // navigation container behind the active tab's touch targets.
                        .zIndex(tab == item ? 1 : 0)
                        .opacity(tab==item ? 1:0)
                        .accessibilityHidden(tab != item)
                        .allowsHitTesting(tab==item)
                }
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            nav
        }
        .background(Color.cloud.ignoresSafeArea())
        .fullScreenCover(item:$panel) { panel in
            PanelContent(panel:panel).preferredColorScheme(journal.scheme)
        }
        .sheet(item:$entryGroup) { target in
            EntryEditor(initialGroup:target.name)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(22)
        }
        .onChange(of:journal.pendingShortcut,initial:true) { _,route in
            guard let route, !journal.locked, journal.prefs.signedOut != true else { return }
            journal.pendingShortcut = nil
            journal.selected = journal.today
            switch route {
            case "log": present(.logging(""))
            case "checkin": present(.checkIn)
            case "calendar": present(.calendar)
            default: tab = .today
            }
        }
    }
    private var nav: some View {
        HStack(spacing:0) {
            ForEach(FloTab.allCases) { item in
                let active = tab == item
                Button {
                    if tab == item {
                        returnTokens[item,default:0] += 1
                        if item == .today {journal.selected = journal.today}
                    }
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),to:nil,from:nil,for:nil)
                    tab = item
                    checkedTabs.insert(item)
                } label: {
                    VStack(spacing:4) {
                        Image(systemName:item.symbol)
                            .font(.system(size:21,weight:active ? .semibold : .regular))
                            .overlay(alignment:.topTrailing) {
                                if !checkedTabs.contains(item) && (item == .discover || item == .chats) {
                                    Circle().fill(Color.rose).frame(width:10,height:10).offset(x:5,y:-3)
                                }
                            }
                        Text(item.rawValue).font(.system(size:10.5,weight:active ? .bold:.medium))
                            .minimumScaleFactor(0.7).lineLimit(1)
                    }
                    .foregroundStyle(active ? Color.primary : Color.secondary)
                    .frame(maxWidth:.infinity,minHeight:54)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .selectedTrait(active)
                .accessibilityIdentifier("tab-"+item.rawValue)
            }
        }
        .padding(.horizontal,2)
        .background(.ultraThinMaterial,ignoresSafeAreaEdges:.bottom)
        .overlay(alignment:.top) { Divider() }
        .accessibilityElement(children:.contain)
    }
}

struct EntryTarget: Identifiable {
    let name: String
    var id: String { name }
}
struct JournalLock: View {
    @EnvironmentObject var journal: Journal
    @State private var code = ""
    var body: some View {
        VStack(spacing:24) {
            Spacer()
            SoftIcon(symbol:"lock.fill",size:72)
            Text("Unlock your journal").floHeading(26)
            if journal.prefs.codeHash != nil {
                PassDots(code:code)
                if let note = journal.lockNotice { Text(note).font(.subheadline).foregroundStyle(Color.raspberry) }
                PassKeys(code:$code) { value in
                    if journal.matchesCode(value) { journal.locked = false }
                    code = ""
                }
            }
            if journal.prefs.deviceLock {
                Button("Use device authentication") { Task { await journal.unlockWithDevice() } }
            }
            Spacer()
        }.padding().frame(maxWidth:.infinity).background(Color.paper).accessibilityIdentifier("locked-journal")
    }
}
struct PassDots: View {
    let code: String
    var body: some View {
        HStack(spacing:22) {
            ForEach(0..<4,id:\.self) { i in
                Circle().fill(code.count > i ? Color.rose : Color.quiet).frame(width:18,height:18)
            }
        }.accessibilityElement().accessibilityLabel("\(code.count) digits entered")
    }
}
struct PassKeys: View {
    @Binding var code: String
    let complete: (String) -> Void
    var body: some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:14) {
            ForEach([1,2,3,4,5,6,7,8,9,-1,0,-2],id:\.self) { n in
                if n == -1 { Color.clear.frame(width:64,height:64) }
                else {
                    Button {
                        if n == -2 {
                            if !code.isEmpty { code.removeLast() }
                        } else if code.count < 4 {
                            code.append(String(n))
                            if code.count == 4 { complete(code) }
                        }
                    } label: {
                        Group {
                            if n == -2 {Image(systemName:"delete.left")}
                            else {Text(String(n))}
                        }
                        .font(.title2).frame(width:64,height:64).background(Color.quiet,in:Circle())
                    }.buttonStyle(.plain).accessibilityLabel(n == -2 ? "Delete digit" : String(n))
                        .accessibilityIdentifier("digit-\(n)")
                }
            }
        }.frame(maxWidth:300)
    }
}
