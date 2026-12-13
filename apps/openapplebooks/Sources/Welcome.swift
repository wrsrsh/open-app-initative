import SwiftUI
import UserNotifications

struct ReaderAlerts: Codable {
    var enabled = false
    var goalCompletion = true
    var coaching = false
    var recommendations = false
    var bookClub = false

    static func ask() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) == true
    }

    func schedule() {
        guard !Bookshelf.isStudying else { return }
        let service = UNUserNotificationCenter.current()
        let entries: [(String, Bool, Int?, Int, String)] = [
            ("coaching", coaching, nil, 20, "Make time for a few pages today."),
            ("recommendations", recommendations, 7, 10, "Looking for a weekend read? Visit your recommendations in Home."),
            ("bookClub", bookClub, 1, 10, "Choose a classic to share with your reading group.")
        ]
        service.removePendingNotificationRequests(withIdentifiers: entries.map(\.0))
        for (id, active, day, hour, message) in entries where active && enabled {
            let content = UNMutableNotificationContent()
            content.title = "OpenAppleBooks"
            content.body = message
            content.sound = .default
            let date = DateComponents(hour: hour, minute: 0, weekday: day)
            let trigger = UNCalendarNotificationTrigger(dateMatching: date, repeats: true)
            service.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }

    func congratulate(minutes: Int) {
        guard !Bookshelf.isStudying, enabled && goalCompletion else { return }
        let content = UNMutableNotificationContent()
        content.title = "Daily Goal Achieved"
        content.body = "You’ve reached your \(minutes)-minute reading goal."
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "reading-goal", content: content, trigger: nil))
    }
}

struct NotificationsView: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @State private var denied = false
    @State private var example = false
    var body: some View {
        @Bindable var shelf = shelf
        Form {
            if !shelf.data.alerts.enabled {
                Section {
                    Button("Allow Notifications on This iPhone") {
                        if Bookshelf.isStudying { example = true; return }
                        Task {
                            let granted = await ReaderAlerts.ask()
                            shelf.data.alerts.enabled = granted
                            denied = !granted
                        }
                    }.accessibilityIdentifier("notifications.enable")
                    if denied && !Bookshelf.isStudying {
                        Button("Open Settings") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
                    }
                } footer: { Text("To get updates from OpenAppleBooks, allow notifications on this iPhone.") }
            }
            Section("Store") {
                choice("Recommendations", "Get a weekly reminder to explore titles based on your reading.", $shelf.data.alerts.recommendations)
                choice("Book Club", "Receive a Sunday reminder to choose a book together.", $shelf.data.alerts.bookClub)
            }.disabled(!shelf.data.alerts.enabled)
            Section("Reading Goals") {
                choice("Goal Completion", "Celebrate as you reach your daily goal.", $shelf.data.alerts.goalCompletion)
                choice("Coaching", "Receive an evening reminder to read.", $shelf.data.alerts.coaching)
            }.disabled(!shelf.data.alerts.enabled)
        }
        .navigationTitle("Notifications").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Close", systemImage: "xmark") { shelf.accountVisible = false } } }
        .alert("Preview reading notifications?", isPresented: $example) {
            Button("Allow Preview") { shelf.data.alerts.enabled = true; denied = false }
            Button("Not Now", role: .cancel) { denied = true }
        } message: {
            Text("Try these controls in the sample library. No notifications will be sent.")
        }
        .task(id: phase) {
            guard phase == .active && !Bookshelf.isStudying else { return }
            let permission = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            let enabled = permission == .authorized || permission == .provisional || permission == .ephemeral
            denied = permission == .denied
            if enabled != shelf.data.alerts.enabled { shelf.data.alerts.enabled = enabled }
        }
        .onDisappear { shelf.data.alerts.schedule() }
    }
    private func choice(_ title: String, _ description: String, _ binding: Binding<Bool>) -> some View {
        Toggle(isOn: binding) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                Text(description).font(.subheadline).foregroundStyle(.secondary)
            }.padding(.vertical, 7)
        }.tint(.green).accessibilityIdentifier("notifications." + title)
    }
}

struct Welcome: View {
    @Environment(Bookshelf.self) private var shelf
    @State private var next = false
    @State private var policy = false
    @State private var waiting = false
    @State private var example = false
    var body: some View {
        Group {
            if next { notificationIntro }
            else {
                VStack(alignment: .leading, spacing: 0) {
                    BookMarkIcon(size: 81).frame(maxWidth: .infinity).padding(.top, 73).padding(.bottom, 41)
                    Text("Welcome to OpenAppleBooks").font(.system(size: 21, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
                    Text("Find books and audiobooks to read or listen to wherever you are, right on your iPhone.")
                        .font(.system(size: 22)).lineSpacing(2).foregroundStyle(.secondary)
                    Text("A collection of free editions.").font(.subheadline).foregroundStyle(.secondary).padding(.top, 19)
                    Spacer(minLength: 10)
                    Image(systemName: "person.2.fill").font(.title2).padding(.bottom, 13)
                    Text("Your books, imported files, reading activity, bookmarks and notes stay on this device. This independent app uses open editions and recordings. Playing a chapter that isn’t on your device downloads it from the Internet Archive.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button { policy = true } label: { Text("Learn how your data is used").underline().font(.caption) }
                    Button { withAnimation { next = true } } label: { action("Get Started") }
                        .accessibilityIdentifier("welcome.start")
                        .padding(.top, 19)
                }.padding(.horizontal, 38).padding(.bottom, 10)
            }
        }
        .interactiveDismissDisabled()
        .alert("Preview reading notifications?", isPresented: $example) {
            Button("Allow Preview") { finish(true) }
            Button("Not Now", role: .cancel) { finish(false) }
        } message: {
            Text("The sample library lets you explore reminders without sending a notification.")
        }
        .sheet(isPresented: $policy) {
            NavigationStack {
                ScrollView {
                    Text("A reading profile is stored locally. Removing an imported book deletes its in-app copy, progress, notes and bookmarks. The original stays where you saved it. Search history can be cleared from Search. Notifications are optional and scheduled locally. No Apple Account is required. The Internet Archive receives a network request when you open an uncached chapter.")
                        .padding()
                }.navigationTitle("Your Data")
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
            }.presentationDetents([.medium])
        }
    }

    private func finish(_ granted: Bool) {
        shelf.data.alerts.enabled = granted
        shelf.data.alerts.recommendations = granted
        shelf.data.alerts.schedule()
        shelf.data.welcomed = true
    }

    private var notificationIntro: some View {
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(colors: [.clear, Color(.secondarySystemBackground)], startPoint: .top, endPoint: .bottom)
                RoundedRectangle(cornerRadius: 48)
                    .fill(LinearGradient(colors: [.clear, Color.gray.opacity(0.35)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 261, height: 266)
                    .overlay(alignment: .bottom) {
                        VStack(spacing: 38) {
                            HStack {
                                BookMarkIcon(size: 35)
                                VStack(alignment: .leading, spacing: 5) {
                                    Capsule().frame(width: 66, height: 10)
                                    Capsule().frame(height: 6)
                                    Capsule().frame(height: 6)
                                }.foregroundStyle(.tertiary)
                            }.padding(10).frame(width: 231).background(Color(.systemBackground), in: .rect(cornerRadius: 19))
                                .shadow(color: .black.opacity(0.15), radius: 10, y: 7)
                            HStack(spacing: 131) {
                                Image(systemName: "flashlight.off.fill")
                                Image(systemName: "camera.fill")
                            }.foregroundStyle(.white).font(.caption)
                            Capsule().frame(width: 94, height: 4).foregroundStyle(.white)
                        }.padding(.bottom, 9)
                    }
            }.frame(height: 339)
            Text("Discover New Books").font(.title.bold()).padding(.top, 32)
            Text("Get reading recommendations and celebrate when you reach your daily goal.")
                .font(.system(size: 22)).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.top, 8)
                .padding(.horizontal, 29)
            Spacer()
            Button {
                if Bookshelf.isStudying { example = true; return }
                waiting = true
                Task { finish(await ReaderAlerts.ask()) }
            } label: { action("Continue") }
                .padding(.horizontal, 38).disabled(waiting)
                .accessibilityIdentifier("welcome.allow")
            Button("Not Now") { shelf.data.welcomed = true }.font(.headline)
                .padding(.top, 24).padding(.bottom, 18)
                .accessibilityIdentifier("welcome.skip")
        }
    }
    private func action(_ title: String) -> some View {
        Text(title).font(.headline).frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(Color(.systemBackground)).background(Color.primary, in: Capsule())
    }
}

struct BookMarkIcon: View {
    let size: Double
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.23)
            .fill(LinearGradient(colors: [Color(rgb: 0xFFA637), Color(rgb: 0xEF6F2C)], startPoint: .top, endPoint: .bottom))
            .overlay {
                Image(systemName: "book.fill").font(.system(size: size * 0.56, weight: .light)).foregroundStyle(.white)
            }.frame(width: size, height: size)
    }
}
