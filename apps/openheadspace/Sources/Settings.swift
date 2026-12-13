import SwiftUI

struct SettingsRow: View {
    let label: String
    let destination: Route
    var key = ""
    @EnvironmentObject private var store: PracticeStore
    init(_ label: String, _ destination: Route, id: String = "") {
        self.label = label; self.destination = destination; self.key = id
    }

    var body: some View {
        Button { store.open(destination) } label: {
            HStack(spacing: 12) {
                Text(store.journal.translated(label)).font(.display(16, weight: .medium))
                    .multilineTextAlignment(.leading)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 16, weight: .medium))
            }
            .padding(.leading, 32).padding(.trailing, 23)
            .frame(minHeight: 70).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier(key.isEmpty ? "settings-" + label : key)
        Divider()
    }
}

struct SettingsView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var confirmLogout = false
    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: store.journal.translated("Settings"))
            Divider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    SettingsRow("Account & Subscription", .account, id: "settings-account")
                    SettingsRow("Guest Pass", .pass, id: "settings-pass")
                    SettingsRow("My goals", .goals, id: "settings-goals")
                    SettingsRow("Reflection history", .reflections, id: "settings-reflections")
                    SettingsRow("Notifications", .notifications, id: "settings-notifications")
                    SettingsRow("Language", .language, id: "settings-language")
                    SettingsRow("Downloads", .offline, id: "settings-downloads")
                    SettingsRow("Apple Health", .device, id: "settings-devices")
                    SettingsRow("Accessibility", .accessibility, id: "settings-accessibility")
                    SettingsRow("Support", .contact, id: "settings-support")
                    SettingsRow("Privacy & credits", .about, id: "settings-about")
                    VStack(spacing: 8) {
                        Text("Local profile").font(.display(14))
                        Text(store.journal.name.isEmpty ? "Guest" : store.journal.name).font(.display(15, weight: .regular))
                        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
                        Text("OpenHeadspace \(version)").font(.display(13, weight: .regular)).padding(.vertical, 21)
                        PrimaryButton("Log out") { confirmLogout = true }.accessibilityIdentifier("log-out")
                    }.padding(24)
                }
            }
        }
        .confirmationDialog("Return to the welcome screen?", isPresented: $confirmLogout, titleVisibility: .visible) {
            Button("Log out", role: .destructive) {
                store.player.stop()
                store.choose(.today)
                store.journal.loggedOut = true
            }
        } message: {
            Text("Your local activity will stay on this device. Anyone who can unlock the device can reopen your profile.")
        }
    }
}

struct ReturnToProfile: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var confirmation = false
    var body: some View {
        VStack(spacing: 13) {
            SkyArt(.welcome).frame(height: 330).ignoresSafeArea(edges: .top)
            Text("Welcome to OpenHeadspace").font(.display(27)).tracking(-0.8).multilineTextAlignment(.center)
            Text("Make time for your mind.").font(.display(16, weight: .regular))
            Spacer()
            Text("This local profile is available on this device.").font(.display(14, weight: .regular))
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            PrimaryButton("Open my profile") { store.journal.loggedOut = false }.padding(.horizontal,24)
                .accessibilityIdentifier("reopen-profile")
            OutlineButton("Clear data and start over") { confirmation = true }.padding(.horizontal,24)
                .confirmationDialog("Delete your local profile?", isPresented: $confirmation, titleVisibility: .visible) {
                    Button("Delete profile", role: .destructive) { store.resetProfile() }
                } message: { Text("Your history, saved items, and reflections will be permanently removed.") }
        }.padding(.bottom, 14)
    }
}

struct AccountView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var showDelete = false
    @State private var showPlan = false

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Account & Subscription")
            Divider()
            ScrollView {
                VStack(spacing: 0) {
                    field("First name", value: store.journal.name, action: "EDIT") { store.open(.edit) }
                    field("Last name", value: store.journal.lastName, action: "EDIT") { store.open(.edit) }
                    field("Profile picture", value: "Illustration", action: "EDIT") { store.open(.edit) }
                    field("Storage", value: "This device", action: "DETAILS") { store.open(.about) }
                    field("Subscription details", value: "Free access", action: "VIEW") { showPlan = true }
                    field("Delete local profile", value: "", action: "DELETE") { showDelete = true }
                }
            }
        }
        .alert("Delete your profile?", isPresented: $showDelete) {
            Button("Delete profile", role: .destructive) { store.resetProfile() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your saved practices, reflection text, check-ins and activity will be removed permanently from this device.")
        }
        .sheet(isPresented: $showPlan) { LocalPlanView() }
    }

    @ViewBuilder private func field(_ title: String, value: String, action: String, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.display(15, weight: .medium))
                    if !value.isEmpty { Text(value).font(.display(15, weight: .regular)) }
                }
                Spacer()
                Text(action).font(.display(12)).foregroundStyle(Color.action)
            }.padding(.horizontal, 24).frame(minHeight: 73).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("account-" + title)
        Divider()
    }
}

struct EditProfile: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var name = ""
    @State private var surname = ""
    @State private var art: SceneArt = .sunrise
    private let choices: [SceneArt] = [.sunrise, .thought, .glow, .blossom, .mug, .rain, .cloud, .dream, .forest, .hands]

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Edit profile")
            Divider()
            ScrollView {
                VStack(spacing: 13) {
                    entry("First name", $name, id: "first-name")
                    entry("Last name", $surname, id: "last-name")
                    PrimaryButton("Save") {
                        store.journal.name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(28))
                        store.journal.lastName = String(surname.trimmingCharacters(in: .whitespacesAndNewlines).prefix(28))
                        store.journal.avatar = art.rawValue
                        store.back()
                    }.accessibilityIdentifier("profile-save")
                    OutlineButton("Cancel") { store.back() }
                    SectionHeading("Profile picture").padding(.top, 20)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 14) {
                        ForEach(choices, id: \.self) { choice in
                            Button { art = choice } label: {
                                Artwork(choice).aspectRatio(1, contentMode: .fit).clipShape(Circle())
                                    .padding(3).overlay(Circle().stroke(art == choice ? Color.action : .clear, lineWidth: 2))
                            }.buttonStyle(.plain).accessibilityLabel(choice.rawValue)
                                .accessibilityAddTraits(art == choice ? .isSelected : [])
                        }
                    }
                }.padding(24)
            }.scrollDismissesKeyboard(.interactively)
        }.onAppear {
            name = store.journal.name; surname = store.journal.lastName
            art = SceneArt(rawValue: store.journal.avatar) ?? .sunrise
        }
    }

    private func entry(_ label: String, _ value: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.display(13, weight: .regular)).foregroundStyle(.secondary)
            TextField(label, text: value).font(.display(17, weight: .regular)).accessibilityIdentifier(id)
        }.padding(14).overlay { RoundedRectangle(cornerRadius: 12).stroke(.black.opacity(0.36)) }
    }
}

struct LocalPlanView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var step = 0
    @State private var reason = ""
    @EnvironmentObject private var store: PracticeStore
    private let reasons = ["I don’t use it enough", "I’m focusing on something else", "Another reason"]
    var body: some View {
        VStack(spacing: 17) {
            if step == 0 {
                HStack {
                    Text("Your plan").font(.display(23))
                    Spacer()
                    SymbolButton("xmark", "Close") { dismiss() }
                }
                VStack(alignment: .leading, spacing: 14) {
                    Text("Subscription type\nFree on this device")
                    Text("Member since\n\(store.journal.joined.formatted(date: .long, time: .omitted))")
                    Text("There’s no payment method or automatic renewal.")
                    Divider()
                    Text("What’s included").font(.display(19))
                    Label("Guided exercises and courses", systemImage: "headphones")
                    Label("Sleep stories and soundscapes", systemImage: "moon.stars")
                    Label("An offline reflection journal", systemImage: "book")
                }.frame(maxWidth: .infinity, alignment: .leading).font(.display(16, weight: .regular))
                Spacer()
                OutlineButton("Preview cancellation") { step = 1 }.accessibilityIdentifier("cancel-preview")
            } else {
                Artwork(step == 1 ? .blossom : .sunrise).frame(height: 140).clipShape(.rect(cornerRadius: 16))
                Text(step == 1 ? "What would you change?" : "Keep your saved practices?").font(.display(22))
                Text("This demonstration won’t change any subscription.").font(.display(15, weight: .regular))
                    .multilineTextAlignment(.center)
                if step == 1 {
                    ForEach(reasons, id: \.self) { option in
                        ChoiceRow(title: option, selected: reason == option) { reason = option }
                            .accessibilityIdentifier("cancel-demo-" + option)
                    }
                    Spacer()
                    PrimaryButton("Continue", color: .ink) { step = 2 }.disabled(reason.isEmpty)
                        .accessibilityIdentifier("cancel-demo-next")
                } else {
                    Spacer()
                    PrimaryButton("Keep free access") { dismiss() }
                    OutlineButton("Finish preview") { dismiss() }.accessibilityIdentifier("cancel-demo-end")
                }
            }
        }.padding(24)
    }
}

struct GoalSettings: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        Page("My goals") {
            GoalOptions(selection: $store.journal.goals)
            SectionHeading("Preferred session length")
            MinuteOptions(minutes: $store.journal.dailyMinutes)
            Text("Your new preference applies to sessions you haven’t played yet, when that length is available.")
                .font(.display(14, weight: .regular)).foregroundStyle(.secondary)
        }
    }
}

struct AccessibilitySettings: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        Page("Accessibility") {
            Toggle("Closed Captions", isOn: $store.journal.captions)
            Toggle("Haptic Assistance", isOn: $store.journal.useHaptics).disabled(!store.journal.captions)
            Text("When captions are on, feel a light tap at the beginning of each spoken cue on supported devices.")
                .font(.display(15, weight: .regular)).foregroundStyle(.secondary)
            Divider()
            Toggle("Spoken guidance", isOn: $store.journal.guided)
            Toggle("Read reflection prompts aloud", isOn: $store.journal.spokenPrompts)
            SectionHeading("Background volume")
            Slider(value: $store.journal.ambientVolume, in: 0...1).accessibilityLabel("Background volume")
        }.tint(.action)
    }
}

struct NotificationsView: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Notifications")
            Divider()
            SettingsRow("Meditation Reminders", .reminders, id: "daily-reminders")
            SettingsRow("Bedtime Reminders", .bedtime, id: "bedtime-reminders")
            Spacer()
        }
    }
}

struct RemindersView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var value = Reminder(hour: 8, minute: 0)
    @State private var saving = false
    @State private var alert = false

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Meditation Reminders")
            Divider()
            Text("Choose a time to pause for a daily practice.")
                .font(.display(15, weight: .regular)).multilineTextAlignment(.center)
                .padding(22).frame(maxWidth: .infinity).background(Color.milk)
            Toggle("Notifications", isOn: $value.enabled).padding(23).accessibilityIdentifier("daily-toggle")
            Divider()
            if value.enabled {
                DatePicker("Time", selection: $value.time, displayedComponents: .hourAndMinute).padding(24)
            }
            Spacer()
            PrimaryButton("Save") {
                saving = true
                Task {
                    let okay = try? await store.schedule(value, night: false)
                    if okay == true { store.back() } else { alert = true }
                    saving = false
                }
            }.disabled(saving).padding(24)
        }.onAppear { value = store.journal.daily }
            .alert("Reminder wasn’t scheduled", isPresented: $alert) {
                Button("OK", role: .cancel) {}
            } message: { Text("Check notification permissions in Settings and try again.") }
    }
}

struct BedtimeReminders: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var editing = false
    @State private var selected: Bool?
    @State private var time = Date()
    @State private var alert = false
    @State private var saving = false
    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Bedtime Reminders", dark: true)
                .overlay(alignment: .trailing) {
                    Button(editing ? "DONE" : "EDIT") { editing.toggle() }
                        .font(.display(12)).tracking(1.5).buttonStyle(.plain).foregroundStyle(.yellow)
                        .frame(minWidth: 48, minHeight: 44).padding(.trailing, 14).accessibilityIdentifier("bedtime-edit")
                }
            row("Wind-down reminder", subtitle: "A little time to get ready for bed.", wind: true)
            row("Bedtime reminder", subtitle: "A gentle nudge when it’s time for bed.", wind: false)
            Spacer()
        }
        .foregroundStyle(.white).background(Color.midnight.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .sheet(isPresented: Binding(get: { selected != nil }, set: { if !$0 { selected = nil } })) {
            VStack(spacing: 0) {
                Button("SAVE") {
                    guard let wind = selected else { return }
                    var value = wind ? store.journal.windDown : store.journal.bedtime
                    value.time = time
                    selected = nil
                    update(value, wind: wind)
                }.buttonStyle(.plain).font(.display(15)).foregroundStyle(.white).tracking(1.8)
                    .frame(maxWidth: .infinity, minHeight: 54).background(Color.action)
                    .accessibilityIdentifier("bedtime-save")
                DatePicker("Reminder time", selection: $time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel).labelsHidden().environment(\.colorScheme, .dark)
            }.presentationDetents([.height(273)]).presentationBackground(Color.midnight)
        }
        .alert("Unable to schedule reminder", isPresented: $alert) {
            Button("OK", role: .cancel) {}
        } message: { Text("Check notification permissions in Settings and try again.") }
    }

    private func row(_ label: String, subtitle: String, wind: Bool) -> some View {
        let value = wind ? store.journal.windDown : store.journal.bedtime
        return VStack(spacing: 0) {
            HStack(spacing: 13) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(label).font(.display(16, weight: .medium))
                    Text(value.time.formatted(date: .omitted, time: .shortened)).font(.display(15, weight: .regular)).foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                if editing {
                    Button { time = value.time; selected = wind } label: {
                        Image(systemName: "chevron.right").font(.system(size: 18)).frame(width: 44, height: 44)
                    }.buttonStyle(.plain).accessibilityLabel("Edit \(label)")
                        .accessibilityIdentifier(wind ? "edit-winddown" : "edit-bedtime")
                } else {
                    Toggle(label, isOn: Binding(get: { value.enabled }, set: { yes in
                        var changed = value
                        changed.enabled = yes
                        update(changed, wind: wind)
                    })).labelsHidden().disabled(saving)
                }
            }.padding(.horizontal, 24).frame(minHeight: 89)
            Text(subtitle).font(.display(14, weight: .regular)).foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center).padding(19).frame(maxWidth: .infinity)
                .background(Color(hex: 0x11143e))
        }
    }

    private func update(_ value: Reminder, wind: Bool) {
        saving = true
        Task {
            let okay = try? await store.schedule(value, night: true, windDown: wind)
            if okay != true { alert = true }
            saving = false
        }
    }
}

struct DevicesView: View {
    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Connected Apps & Devices")
            Divider()
            HStack(spacing: 13) {
                Image(systemName: "heart.fill").foregroundStyle(.pink)
                Text("Apple Health").font(.display(16))
                Spacer()
                Text("Not connected").font(.display(13, weight: .medium)).foregroundStyle(.secondary)
            }.padding(19).background(Color.milk, in: .rect(cornerRadius: 14)).padding(24)
            Text("This version keeps activity on this device and has no HealthKit entitlement. It can’t read sleep data or write mindfulness minutes.")
                .font(.display(15, weight: .regular)).multilineTextAlignment(.center).lineSpacing(5).padding(.horizontal, 24)
            Spacer()
        }
    }
}

struct AboutView: View {
    var body: some View {
        Page("Privacy & credits") {
            Wordmark()
            Text("This is an independent study of meditation app design. It has no connection to Headspace Inc. and offers no clinical care, health assessments, or account services.")
            SectionHeading("Your data")
            Text("Your local profile, activity, searches, and submitted reflections are saved in the app’s private storage. No account is required. To clear everything, choose Delete local profile under Account & Subscription.")
            Text("Voice input is opt-in. It requires local English transcription support. The app keeps the words you choose to submit and never saves a microphone recording.")
            SectionHeading("Audio and type")
            Text("The sessions use original scripts and synthesized soundscapes. The English narration uses Piper with the LJ Speech and Norman voices. DM Sans is licensed under the SIL Open Font License.")
            if let url = Bundle.main.url(forResource: "OFL", withExtension: "txt"),
               let license = try? String(contentsOf: url, encoding: .utf8) {
                DisclosureGroup("Font license") {
                    Text(license).font(.display(13, weight: .regular)).textSelection(.enabled)
                }
            }
        }.font(.display(16, weight: .regular)).lineSpacing(5)
    }
}

struct GuestPass: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        VStack(spacing: 19) {
            HStack {
                Spacer()
                SymbolButton("xmark", "Close", filled: false) { store.back() }.accessibilityIdentifier("pass-close")
            }
            Text("OpenHeadspace\nGuest Pass").font(.display(30)).multilineTextAlignment(.center)
            Artwork(.orbit).frame(width: 231, height: 231).clipShape(Circle())
            Text("Share a one-minute, screen-free exercise with a friend.").font(.display(17, weight: .regular)).lineSpacing(4)
            Spacer()
            ShareLink(item: "A moment to pause\n\n" + (Library.find("breath")?.cues.map(\.text).joined(separator: "\n") ?? "")) {
                Text("Share a free practice").font(.display(17)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54).background(Color.action, in: Capsule())
            }.buttonStyle(.plain)
        }.padding(24).background(Color(hex: 0xffd000).ignoresSafeArea())
    }
}

enum LocaleCopy {
    static let languages = [("de", "Deutsch"), ("en", "English"), ("es", "Español"), ("fr", "Français"), ("pt", "Português"), ("zh", "中文")]
    private static let translations: [String: [String]] = [
        "Today": ["Heute", "Today", "Hoy", "Aujourd’hui", "Hoje", "今天"],
        "Explore": ["Entdecken", "Explore", "Explorar", "Explorer", "Explorar", "探索"],
        "Care": ["Betreuung", "Care", "Atención", "Soins", "Cuidados", "关怀"],
        "Profile": ["Profil", "Profile", "Perfil", "Profil", "Perfil", "个人资料"],
        "Recents": ["Zuletzt", "Recents", "Recientes", "Récents", "Recentes", "最近"],
        "Favorites": ["Favoriten", "Favorites", "Favoritos", "Favoris", "Favoritos", "收藏"],
        "Your essentials": ["Deine Übungen", "Your essentials", "Tus esenciales", "Tes essentiels", "Os teus essenciais", "每日练习"],
        "Search Headspace": ["Suchen", "Search Headspace", "Buscar", "Rechercher", "Pesquisar", "搜索"],
        "Settings": ["Einstellungen", "Settings", "Ajustes", "Réglages", "Ajustes", "设置"],
        "Account & Subscription": ["Konto und Abo", "Account & Subscription", "Cuenta y suscripción", "Compte et abonnement", "Conta e assinatura", "账户和订阅"],
        "Guest Pass": ["Gästepass", "Guest Pass", "Pase de invitado", "Pass invité", "Passe de convidado", "访客通行证"],
        "My goals": ["Meine Ziele", "My goals", "Mis objetivos", "Mes objectifs", "Meus objetivos", "我的目标"],
        "Reflection history": ["Reflexionen", "Reflection history", "Reflexiones", "Réflexions", "Reflexões", "反思记录"],
        "Notifications": ["Mitteilungen", "Notifications", "Notificaciones", "Notifications", "Notificações", "通知"],
        "Language": ["Sprache", "Language", "Idioma", "Langue", "Idioma", "语言"],
        "Downloads": ["Downloads", "Downloads", "Descargas", "Téléchargements", "Downloads", "下载"],
        "Accessibility": ["Bedienungshilfen", "Accessibility", "Accesibilidad", "Accessibilité", "Acessibilidade", "辅助功能"],
        "Support": ["Hilfe", "Support", "Ayuda", "Assistance", "Ajuda", "帮助"],
        "Privacy & credits": ["Datenschutz", "Privacy & credits", "Privacidad", "Confidentialité", "Privacidade", "隐私"]
    ]
    static func translated(_ english: String, _ code: String) -> String {
        guard let index = languages.firstIndex(where: { $0.0 == code }),
              let values = translations[english], values.indices.contains(index) else { return english }
        return values[index]
    }
}

struct LanguageView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var done = false
    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: store.journal.translated("Language"))
            Divider()
            ScrollView {
                VStack(spacing: 14) {
                    Text("Choose a navigation language").font(.display(16, weight: .regular)).padding(.bottom, 7)
                    ForEach(LocaleCopy.languages, id: \.0) { code, label in
                        Button {
                            store.journal.languageCode = code
                            done = true
                        } label: {
                            HStack {
                                Text(label).font(.display(16, weight: .medium))
                                Spacer()
                                if store.journal.languageCode == code {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green).font(.title2)
                                }
                            }.padding(.horizontal, 19).frame(minHeight: 67).background(Color.milk, in: .rect(cornerRadius: 11))
                        }.buttonStyle(.plain).accessibilityIdentifier("language-" + code)
                    }
                    Text("Main navigation and Settings labels change. Sessions, audio, and other text remain in English.")
                        .font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                }.padding(24)
            }
        }.alert("Navigation language updated", isPresented: $done) { Button("OK") { store.choose(.today) } }
    }
}
