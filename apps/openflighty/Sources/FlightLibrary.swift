import Foundation
import SwiftUI
import UserNotifications

enum AtlasStyle: String, CaseIterable, Codable {
    case terrain = "Terrain", satellite = "Satellite", street = "Standard", globe = "Globe"
    var hasDarkWater: Bool { self == .satellite || self == .globe }
}

struct TravelSettings: Codable {
    var name = ""
    var atlas = AtlasStyle.terrain
    var theme = "System"
    var showClouds = false
    var metric = false
    var hour24 = false
    var showHistory = false
    var favoriteAirports = [String]()
    var recent = [String]()
    var notifications = false
    var minutesBefore = 90
    var friendReminders: String?
    var friendDefault: String { friendReminders ?? "Basics" }
    var sampleMode = false
    var glanceID: UUID?
    var shortName: String { name.split(separator:" ").prefix(2).map{String($0.prefix(1))}.joined().uppercased() }
    var colorScheme: ColorScheme? { theme == "System" ? nil : (theme == "Light" ? .light : .dark) }
    func clock(_ time:Date, at airport:Airport) -> String { airport.time(time,pattern:hour24 ? "HH:mm" : "h:mma") }
    func distance(_ miles:Int) -> String { metric ? "\(Int((Double(miles)*1.609344).rounded()).formatted()) km" : "\(miles.formatted()) mi" }
}

struct FlightArchive: Codable {
    var trips = [Trip]()
    var settings = TravelSettings()
    var plans: [UUID:DeparturePlan]?
    var exampleCopies: [FlightEvent]?
    var calendarCopies: Set<String>?
}

struct TripSummary {
    let trips: [Trip]
    var miles: Int { trips.reduce(0) { $0+$1.miles } }
    var minutes: Int { trips.reduce(0) { $0+Int($1.touchdown.timeIntervalSince($1.takeoff)/60) } }
    var airports: [Airport] { Array(Set(trips.flatMap { [$0.from,$0.to] })).sorted { $0.code < $1.code } }
    var countries: [Airport] {
        var seen = Set<String>()
        return airports.filter{seen.insert($0.country).inserted}
    }
    var carriers: Int { Set(trips.map(\.airline)).count }
    var lateMinutes: Int { trips.filter { $0.arrivalDelay > 0 }.reduce(0) { $0+$1.arrivalDelay } }
    func ranked(by key: (Trip)->String) -> [(String,Int)] {
        Dictionary(grouping:trips,by:key).compactMap { $0.key.isEmpty ? nil : ($0.key,$0.value.count) }
            .sorted { a,b in a.1 == b.1 ? a.0 < b.0 : a.1 > b.1 }
    }
}

@MainActor
final class FlightLibrary: ObservableObject {
    @Published var archive = FlightArchive() { didSet { persist() } }
    @Published var error: String?
    @Published private(set) var rescue: FlightRescue?
    @Published private(set) var preserved: [URL] = []
    @Published var providerKey = ""  // never saved to the archive
    private let store: URL
    private var writingEnabled = true
    private var reminderUpdate: Task<Void, Never>?
    let testing: Bool
    let surfaces = FlightSurfaceCoordinator()
    var now: Date { testing ? Date(timeIntervalSince1970: 1797159600) : .now }

    /// Keep the itinerary, boarding status and clocks current without
    /// rewriting the saved library or advancing the checkpoint clock.
    func refreshClock() {
        if !testing { objectWillChange.send() }
    }

    init() {
        let args=ProcessInfo.processInfo.arguments
        testing=args.contains("-checkpoints")
        store=URL.applicationSupportDirectory.appending(path:testing ? "FlightStudy.json" : "Flights.json")
        do {
            try FileManager.default.createDirectory(at:store.deletingLastPathComponent(),withIntermediateDirectories:true)
            if testing && args.contains("-fresh") {
                try FlightRescue.removeCopies(for: store)
                if FileManager.default.fileExists(atPath: store.path) {
                    try FileManager.default.removeItem(at: store)
                }
                if args.contains("-damaged") {
                    // A disposable archive with one malformed itinerary.
                    var damaged = FlightArchive()
                    damaged.trips = Array(RouteExample.samples(now).prefix(3))
                    damaged.trips[2].destination = damaged.trips[2].origin
                    try JSONEncoder().encode(damaged).write(to: store, options: [.atomic, .completeFileProtection])
                }
            }
            preserved = try FlightRescue.copies(for: store)
            if FileManager.default.fileExists(atPath:store.path) {
                let saved = try JSONDecoder().decode(FlightArchive.self,from:Data(contentsOf:store))
                guard FlightRescue.valid(saved.trips) else { throw FlightError.invalid }
                archive=saved
            }
            if testing && args.contains("-sample") {
                var copy=FlightArchive()
                copy.settings.hour24=true
                copy.trips=RouteExample.samples(now)
                copy.settings.name="Jamie Lee"
                copy.settings.sampleMode=true
                copy.settings.favoriteAirports=["SFO","JFK","LAX"]
                archive=copy
            }
        } catch {
            writingEnabled=false
            rescue = FlightRescue(bytes: try? Data(contentsOf: store))
        }
        if writingEnabled { syncSurfaces() }
    }
    func retryOpening() {
        guard !writingEnabled else { return }
        do {
            let data = try Data(contentsOf: store)
            let value = try JSONDecoder().decode(FlightArchive.self, from: data)
            guard FlightRescue.valid(value.trips) else { throw FlightError.invalid }
            preserved = try FlightRescue.copies(for: store)
            archive = value
            writingEnabled = true
            rescue = nil
            syncSurfaces(force: true)
            if preferences.notifications { Task { await updateNotifications() } }
        } catch {
            self.rescue = FlightRescue(bytes: try? Data(contentsOf: store))
            self.error = "The library still can't be opened. Your original file has been kept."
        }
    }

    func recover(validFlights: Bool) {
        guard let rescue, !writingEnabled else { return }
        do {
            var restored = FlightArchive()
            if validFlights { restored.trips = rescue.recovered }
            restored.settings.sampleMode = restored.trips.contains { $0.source == .example }
            let bytes = try JSONEncoder().encode(restored)
            let backup = try rescue.replace(store, with: bytes)
            preserved.insert(backup, at: 0)
            archive = restored
            providerKey = ""
            writingEnabled = true
            self.rescue = nil
            syncSurfaces(force: true)
            Task { await updateNotifications() }
        } catch { self.error = error.localizedDescription }
    }

    var preferences: TravelSettings {
        get { archive.settings }
        set { archive.settings=newValue }
    }
    var sorted: [Trip] { archive.trips.sorted { $0.takeoff<$1.takeoff } }
    var roster: FlightRoster { FlightRoster(ordered: sorted, now: now) }
    var own: [Trip] { roster.own }
    var friends: [Trip] { roster.friends }
    var history: [Trip] { roster.history }
    var future: [Trip] { roster.upcoming }
    func setFriendReminders(_ tier: String) {
        guard ["Off", "Arrival only", "Basics", "All"].contains(tier) else { return }
        var copy = archive
        copy.settings.friendReminders = tier
        let active = Set(friends.map(\.id))
        for index in copy.trips.indices where active.contains(copy.trips[index].id) {
            copy.trips[index].alertLevel = tier
        }
        archive = copy
        if preferences.notifications { Task { await updateNotifications() } }
    }
    func trip(_ id: UUID) -> Trip? { archive.trips.first(where: { $0.id==id }) }
    func persist() {
        guard writingEnabled else { return }
        do {
            let data=try JSONEncoder().encode(archive)
            try data.write(to:store,options:[.atomic,.completeFileProtection])
            syncSurfaces()
        } catch { self.error="Save failed. Keep OpenFlighty open and check available space." }
    }
    @discardableResult func save(_ submitted: Trip) -> Bool {
        var t = submitted
        t.friend = FlightRoster.canonical(t.friend)
        if submitted.isFriend && t.friend.isEmpty {
            error = "Choose a traveler or enter a name."
            return false
        }
        guard t.isValid, !t.flight.isEmpty else { error="Choose a valid flight, route and time range."; return false }
        guard !archive.trips.contains(where:{ $0.id != t.id && $0.flightKey==t.flightKey }) else {
            error="That flight is already on this itinerary.";return false
        }
        var copy = archive
        if let i = copy.trips.firstIndex(where: { $0.id == t.id }) {
            if copy.trips[i].flightKey != t.flightKey { copy.calendarCopies?.remove(copy.trips[i].flightKey) }
            if t.isFriend { copy.plans?[t.id] = nil }
            copy.trips[i] = AircraftAssignment.trackingChange(t, from: copy.trips[i])
        } else {
            copy.trips.append(t)
        }
        archive = copy
        if preferences.notifications { Task { await updateNotifications() } }
        return true
    }
    var exampleEvents: [FlightEvent] { FlightEvent.examples(at: now) + (archive.exampleCopies ?? []) }
    func savePlan(_ plan: DeparturePlan?, for id: UUID) {
        guard trip(id) != nil else { return }
        var plans = archive.plans ?? [:]
        plans[id] = plan
        archive.plans = plans
        if preferences.notifications { Task { await updateNotifications() } }
    }
    func remove(_ t:Trip) {
        if archive.settings.glanceID == t.id { archive.settings.glanceID = nil }
        archive.calendarCopies?.remove(t.flightKey)
        archive.plans?[t.id] = nil
        archive.trips.removeAll{$0.id==t.id}
        if !testing {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: FlightReminder.identifiers(t))
            Task { await updateNotifications() }
        }
    }
    func clear(examplesOnly:Bool) {
        guard writingEnabled else { return }
        if !examplesOnly {
            do {
                try FlightRescue.removeCopies(for: store)
                preserved = []
            } catch {
                self.error = "Unable to erase the preserved copies. Retry after unlocking your device."
                return
            }
        }
        let removed=archive.trips.filter{ !examplesOnly || $0.source == .example }
        if !testing {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: removed.flatMap(FlightReminder.identifiers))
            Task { await updateNotifications() }
        }
        if examplesOnly {
            let removedIDs = Set(removed.map(\.id))
            if let id = archive.settings.glanceID, removedIDs.contains(id) { archive.settings.glanceID = nil }
            archive.plans = archive.plans?.filter { !removedIDs.contains($0.key) }
            archive.calendarCopies?.subtract(Set(removed.map(\.flightKey)))
            archive.trips.removeAll{$0.source == .example}
            archive.exampleCopies = nil
            preferences.sampleMode=false
        } else {
            archive=FlightArchive()
            providerKey=""
        }
    }
    func appendSamples() {
        let keys=Set(archive.trips.map(\.flightKey))
        archive.trips.append(contentsOf:RouteExample.samples(now).filter{!keys.contains($0.flightKey)})
        preferences.sampleMode=true
    }
    func remember(_ term:String) {
        preferences.recent = FlightLookup.recent(term, after: preferences.recent)
    }
    func nextLeg(_ t:Trip) -> Trip? {
        sorted.first { FlightStop.interval(t, $0) != nil }
    }
    func toggleFavorite(_ airport:Airport) {
        if preferences.favoriteAirports.contains(airport.code) { archive.settings.favoriteAirports.removeAll{$0==airport.code} }
        else { archive.settings.favoriteAirports.append(airport.code) }
    }
    func updateNotifications() async {
        guard !testing && writingEnabled else { return }
        // Wait for any outstanding add to finish before removing obsolete
        // requests. Otherwise rapid edits can republish an old gate or date.
        let prior = reminderUpdate
        prior?.cancel()
        let next = Task { [weak self] in
            await prior?.value
            guard !Task.isCancelled, let self else { return }
            await self.reconcileReminders()
        }
        reminderUpdate = next
        await next.value
    }

    private func reconcileReminders() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        guard !Task.isCancelled else { return }
        let previous = pending.map(\.identifier).filter { $0.hasPrefix("openflighty-") }
        center.removePendingNotificationRequests(withIdentifiers: previous)
        guard preferences.notifications else { return }
        do {
            let permitted = try await center.requestAuthorization(options: [.alert, .sound])
            guard !Task.isCancelled, preferences.notifications else { return }
            guard permitted else {
                preferences.notifications = false
                error = "Enable notifications in iPhone Settings to receive reminders."
                return
            }
            let schedule = FlightReminder.schedule(sorted, plans: archive.plans ?? [:],
                                                   lead: preferences.minutesBefore, now: now)
            for reminder in schedule {
                guard !Task.isCancelled, preferences.notifications else { return }
                let interval = reminder.date.timeIntervalSince(now)
                guard interval > 1 else { continue }
                let content = UNMutableNotificationContent()
                content.title = reminder.title
                content.body = reminder.text
                content.sound = .default
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
                try await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
            }
        } catch {
            if !Task.isCancelled { self.error = "Some reminders could not be scheduled. Check notification permission." }
        }
    }
}

enum FlightError: LocalizedError {
    case invalid, data, key, unavailable, query, limit, noWeather, offline
    var errorDescription:String? {
        switch self {
        case .invalid: return "Check the airports and scheduled times."
        case .data: return "This result has missing or unsupported flight details."
        case .key: return "Check your aviationstack key in Settings."
        case .unavailable: return "This request is unavailable on your provider plan."
        case .query: return "Enter an airline code followed by the flight number."
        case .limit: return "The data provider’s request limit was reached."
        case .noWeather: return "No current airport observation is available."
        case .offline: return "The provider could not be reached. Your saved flights are still available."
        }
    }
}
