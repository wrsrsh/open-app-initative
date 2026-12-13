import Foundation
import Security
import CryptoKit
import LocalAuthentication
import SwiftUI
import UserNotifications

enum VaultIssue: Error {
    case unavailable, badFile, noKey, eraseFailed
}

/// The file has iOS complete protection and an authenticated encryption layer.
/// A fresh, device-bound Keychain item protects each independent journal.
/// A four-digit app code is a UI lock only. It is not the encryption key.
struct JournalVault {
    let directory: URL
    let account: String
    var file: URL { directory.appendingPathComponent("Journal.gcm") }
    var avatar: URL { directory.appendingPathComponent("Avatar.gcm") }
    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: "org.openapps.OpenFlo.vault.v1",
         kSecAttrAccount as String: account]
    }
    init(testing: Bool) {
        account = testing ? "test-journal" : "private-journal"
        directory = URL.applicationSupportDirectory.appendingPathComponent(account, isDirectory: true)
    }
    func createDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
            attributes: [.protectionKey:FileProtectionType.complete])
        var flags = URLResourceValues()
        flags.isExcludedFromBackup = true
        var parent = directory
        try parent.setResourceValues(flags)
    }
    private func key(create: Bool) throws -> SymmetricKey {
        var lookup = query
        lookup[kSecReturnData as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &result)
        if status == errSecSuccess, let bytes = result as? Data, bytes.count == 32 {
            return SymmetricKey(data: bytes)
        }
        guard status == errSecItemNotFound && create else { throw VaultIssue.noKey }
        let secret = SymmetricKey(size: .bits256)
        var properties = query
        properties[kSecValueData as String] = secret.withUnsafeBytes { Data($0) }
        properties[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(properties as CFDictionary, nil) == errSecSuccess else { throw VaultIssue.unavailable }
        return secret
    }
    func encrypt(_ bytes: Data, to url: URL) throws {
        try createDirectory()
        let secret = try key(create: !FileManager.default.fileExists(atPath: file.path))
        let sealed = try AES.GCM.seal(bytes, using: secret, authenticating: Data(url.lastPathComponent.utf8))
        guard let combined = sealed.combined else { throw VaultIssue.badFile }
        try combined.write(to: url, options: [.atomic, .completeFileProtection])
    }
    func decrypt(_ url: URL) throws -> Data {
        let sealed = try AES.GCM.SealedBox(combined: Data(contentsOf: url))
        return try AES.GCM.open(sealed, using: key(create: false), authenticating: Data(url.lastPathComponent.utf8))
    }
    func read() throws -> CycleBook {
        guard FileManager.default.fileExists(atPath: file.path) else { return CycleBook() }
        let book = try JSONDecoder().decode(CycleBook.self, from: decrypt(file))
        guard book.version == 1 else { throw VaultIssue.badFile }
        return book
    }
    func save(_ book: CycleBook) throws {
        try encrypt(JSONEncoder().encode(book), to: file)
    }
    func erase() throws {
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecSuccess && status != errSecItemNotFound { throw VaultIssue.eraseFailed }
    }
}

@MainActor
final class Journal: ObservableObject {
    let vault: JournalVault
    let testing: Bool
    @Published private(set) var today: JournalDay
    @Published var selected: JournalDay
    @Published var book = CycleBook() {
        didSet {
            guard canWrite else { return }
            do { try vault.save(book) }
            catch { message = "Changes are in memory. Unlock this iPhone and retry saving before leaving the app." }
        }
    }
    @Published var blocked = false
    @Published var message: String?
    @Published var locked = false
    @Published var lockNotice: String?
    @Published var profileImage: UIImage?
    @Published var routeVersion = 0
    @Published var pendingShortcut:String?
    @Published var lastLog: Date?
    private var canWrite = false
    private var requestActivity = false
    var prefs: JournalPreferences {
        get { book.profile }
        set { book.profile = newValue }
    }
    var history: CycleHistory { book.history(on: today) }
    var selectedEntry: DayEntry { book.answer(selected) }
    var scheme: ColorScheme? {
        switch prefs.style {
        case "Dark": .dark
        case "Light": .light
        default: nil
        }
    }
    var canLock: Bool { prefs.codeHash != nil || prefs.deviceLock }
    var hasData: Bool { book.ready || !book.entries.isEmpty || !book.periods.isEmpty }

    init() {
        let args = ProcessInfo.processInfo.arguments
        #if DEBUG
        testing = args.contains("-flo-study")
        #else
        testing = false
        #endif
        vault = JournalVault(testing: testing)
        let anchor = testing ? (args.contains("-mid") ? JournalDay(2024,3,15) : JournalDay(2026,10,6)) : JournalDay(.now)
        today = anchor
        selected = anchor
        do {
            if testing && args.contains("-reset") { try vault.erase() }
            try reload()
            if testing && args.contains("-sample") {
                book = .examples(today: anchor, midCycle: args.contains("-mid"))
                if args.contains("-period") { book.periods.insert(anchor.ordinal) }
                if args.contains("-blank-today") {book.entries.removeValue(forKey:anchor.ordinal)}
            }
        } catch { blocked = true; canWrite = false }
    }

    func rollover() {
        guard !testing else { return }
        let newDay = JournalDay(.now)
        guard newDay != today else { return }
        if selected == today { selected = newDay }
        today = newDay
    }
    func reload() throws {
        canWrite = false
        let saved = try vault.read()
        book = saved
        if let data = try? vault.decrypt(vault.avatar) { profileImage = UIImage(data: data) }
        locked = canLock
        blocked = false
        canWrite = true
    }
    func retry() {
        if blocked {
            do { try reload() } catch { message = "The journal is still unavailable. No existing file has been overwritten." }
        } else if canWrite {
            do { try vault.save(book); message = nil }
            catch { message = "Save failed. Check the space available on this device." }
        }
    }
    func setEntry(_ entry: DayEntry, on day: JournalDay) {
        guard day <= today else { message = "Choose today or an earlier date to log an entry."; return }
        book.set(entry, on: day)
        lastLog = .now
    }
    func replacePeriodDates(_ dates: Set<Int>) {
        book.periods = dates.filter { $0 <= today.ordinal }
        lastLog = .now
        Task { await reschedule() }
    }
    func updateAvatar(_ image: UIImage?) {
        do {
            if let image {
                let side = min(image.size.width, image.size.height)
                guard side > 0 else { throw VaultIssue.badFile }
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                let reduced = UIGraphicsImageRenderer(size: CGSize(width: 384, height: 384), format: format).image { _ in
                    let scale = 384 / side
                    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                    image.draw(in: CGRect(x:(384-size.width)/2, y:(384-size.height)/2, width:size.width, height:size.height))
                }
                guard let data = reduced.jpegData(compressionQuality: 0.82) else { throw VaultIssue.badFile }
                try vault.encrypt(data, to: vault.avatar)
                profileImage = reduced
            } else {
                if FileManager.default.fileExists(atPath: vault.avatar.path) { try FileManager.default.removeItem(at: vault.avatar) }
                profileImage = nil
            }
        } catch { message = "The profile photo could not be updated." }
    }
    func showExamples(periodToday: Bool = false) {
        guard !hasData else { return }
        var sample = CycleBook.examples(today: today)
        if periodToday { sample.periods.insert(today.ordinal) }
        book = sample
    }
    func closeJournal() {
        if book.ready && canLock { locked = true }
    }
    func logOut() {
        pendingShortcut=nil
        if !testing {
            let center = UNUserNotificationCenter.current()
            center.removeAllPendingNotificationRequests()
            center.removeAllDeliveredNotifications()
        }
        book.profile.signedOut=true
        locked=canLock
        routeVersion+=1
        if !testing {Task {await JournalActivity.end()}}
    }
    func openSavedJournal() {
        locked=canLock
        book.profile.signedOut=false
        selected=today
        routeVersion+=1
        Task {await reschedule()}
    }
    func unlockWithDevice() async {
        guard prefs.deviceLock, !requestActivity else { return }
        let ctx = LAContext()
        requestActivity = true
        defer { requestActivity = false }
        do {
            if try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason:"Unlock your private journal") {
                locked = false
                lockNotice = nil
            }
        } catch { lockNotice = "Unlock cancelled. Try again when you’re ready." }
    }
    func authorizeDeviceLock() async -> Bool {
        let ctx = LAContext()
        do { return try await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason:"Confirm the change to your journal lock") }
        catch { message = "The device lock setting is unchanged."; return false }
    }
    func setCode(_ code: String?) {
        var p = prefs
        if let code {
            guard code.count == 4, code.allSatisfy(\.isNumber) else { return }
            let salt = SymmetricKey(size:.bits256).withUnsafeBytes { Data($0) }
            p.codeSalt = salt
            p.codeHash = Data(SHA256.hash(data: salt + Data(code.utf8)))
        } else {
            p.codeHash = nil
            p.codeSalt = nil
        }
        p.lastFailedCode = nil
        p.failedCodes = 0
        prefs = p
    }
    func matchesCode(_ code: String) -> Bool {
        guard let salt = prefs.codeSalt, let expected = prefs.codeHash else { return false }
        if let last = prefs.lastFailedCode, prefs.failedCodes >= 5, Date().timeIntervalSince(last) < 60 {
            lockNotice = "Please wait one minute before trying again."
            return false
        }
        let ok = Data(SHA256.hash(data: salt + Data(code.utf8))) == expected
        var p = prefs
        p.lastFailedCode = ok ? nil : Date()
        p.failedCodes = ok ? 0 : p.failedCodes+1
        prefs = p
        lockNotice = ok ? nil : "That code didn’t match."
        return ok
    }
    func erase() {
        pendingShortcut=nil
        let center = UNUserNotificationCenter.current()
        if !testing {
            center.removeAllPendingNotificationRequests()
            center.removeAllDeliveredNotifications()
        }
        if !testing {Task {await JournalActivity.end()}}
        canWrite = false
        do {
            try vault.erase()
            book = CycleBook()
            selected = today
            profileImage = nil
            message = nil
            lockNotice = nil
            locked = false
            blocked = false
            canWrite = true
            routeVersion += 1
        } catch { blocked = true; message = "Deletion could not be confirmed. Retry when the device is unlocked." }
    }

    func reminder(_ id: String) -> JournalReminder {
        prefs.reminders.first(where: { $0.id == id }) ?? JournalReminder(id:id, label:"Reminder")
    }
    func applyReminder(_ draft: JournalReminder) async -> Bool {
        guard !draft.enabled || !draft.times.isEmpty else { message = "Choose an end time after the start."; return false }
        let center = UNUserNotificationCenter.current()
        let generation = routeVersion
        if draft.enabled && !testing {
            do {
                guard try await center.requestAuthorization(options:[.alert,.sound]) else {
                    message = "Notifications are off. Allow them in iPhone Settings to receive reminders."
                    return false
                }
            } catch { message = "Reminder permission was unavailable."; return false }
        }
        guard generation == routeVersion else { return false }
        if let index = book.profile.reminders.firstIndex(where: { $0.id == draft.id }) {
            book.profile.reminders[index] = draft
        } else { book.profile.reminders.append(draft) }
        await reschedule()
        return true
    }
    func reschedule() async {
        guard !testing, prefs.signedOut != true else { return }
        let center = UNUserNotificationCenter.current()
        let generation = routeVersion
        center.removeAllPendingNotificationRequests()
        let drafts = prefs.reminders.filter(\.enabled)
        guard !drafts.isEmpty else { return }
        do {
            var count = 0
            for r in drafts {
                let content = UNMutableNotificationContent()
                content.title = "OpenFlo"
                content.body = r.privateText || r.message.isEmpty ? "A reminder you scheduled is ready." : r.message
                content.sound = .default
                let days: [JournalDay?]
                if r.id == "period" {
                    guard prefs.forecasts, let predicted = history.nextStart, predicted >= today else { continue }
                    days = [predicted]
                } else if let end = r.end {
                    guard end >= today else { continue }
                    days = (0...min(today.distance(to:end), 28)).map { today.advanced(by:$0) }
                } else { days = [nil] }
                for date in days {
                    for hour in r.times {
                        guard generation == routeVersion else { return }
                        guard count < 60 else { message = "Only the next 60 reminders were scheduled. Reopen your journal to refresh them."; return }
                        var components = DateComponents(hour:hour,minute:r.minute)
                        if let date {
                            components.year = date.year
                            components.month = date.month
                            components.day = date.day
                            if let fire = Calendar.current.date(from: components), fire < .now { continue }
                        }
                        let trigger = UNCalendarNotificationTrigger(dateMatching:components,repeats:date == nil)
                        let key = "OpenFlo-\(r.id)-\(date?.iso ?? "repeat")-\(hour)"
                        try await center.add(UNNotificationRequest(identifier:key,content:content,trigger:trigger))
                        count += 1
                    }
                }
            }
        } catch { message = "Some reminders could not be scheduled. Check notification settings." }
    }
}
