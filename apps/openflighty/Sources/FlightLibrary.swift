import Foundation
import SwiftUI
import UserNotifications

enum AtlasStyle: String, CaseIterable, Codable {
    case terrain = "Terrain", satellite = "Satellite", street = "Standard"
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
    @Published var providerKey = ""  // never saved to the archive
    private let store: URL
    private var writingEnabled = true
    let testing: Bool
    let surfaces = FlightSurfaceCoordinator()
    var now: Date { testing ? Date(timeIntervalSince1970: 1797159600) : .now }

    init() {
        let args=ProcessInfo.processInfo.arguments
        testing=args.contains("-checkpoints")
        store=URL.applicationSupportDirectory.appending(path:testing ? "FlightStudy.json" : "Flights.json")
        do {
            try FileManager.default.createDirectory(at:store.deletingLastPathComponent(),withIntermediateDirectories:true)
            if testing && args.contains("-fresh") && FileManager.default.fileExists(atPath:store.path) {
                try FileManager.default.removeItem(at:store)
            }
            if FileManager.default.fileExists(atPath:store.path) {
                let saved = try JSONDecoder().decode(FlightArchive.self,from:Data(contentsOf:store))
                guard saved.trips.allSatisfy({ $0.isValid }) else { throw FlightError.invalid }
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
            self.error="The saved library could not be opened. The original file has been kept."
        }
        if writingEnabled { syncSurfaces() }
    }
    var preferences: TravelSettings {
        get { archive.settings }
        set { archive.settings=newValue }
    }
    var sorted: [Trip] { archive.trips.sorted { $0.takeoff<$1.takeoff } }
    var own: [Trip] { sorted.filter { !$0.isFriend } }
    var friends: [Trip] { sorted.filter { $0.isFriend && $0.phase(at:now) != .landed } }
    var history: [Trip] { own.filter { $0.phase(at:now) == .landed }.reversed() }
    var future: [Trip] { own.filter { $0.phase(at:now) != .landed && $0.touchdown>now.addingTimeInterval(-3600) } }
    func trip(_ id: UUID) -> Trip? { archive.trips.first(where: { $0.id==id }) }
    func persist() {
        guard writingEnabled else { return }
        do {
            let data=try JSONEncoder().encode(archive)
            try data.write(to:store,options:[.atomic,.completeFileProtection])
            syncSurfaces()
        } catch { self.error="Save failed. Keep OpenFlighty open and check available space." }
    }
    @discardableResult func save(_ t:Trip) -> Bool {
        guard t.isValid, !t.flight.isEmpty else { error="Choose a valid flight, route and time range."; return false }
        guard !archive.trips.contains(where:{ $0.id != t.id && $0.flightKey==t.flightKey }) else {
            error="That flight is already on this itinerary.";return false
        }
        if let i=archive.trips.firstIndex(where:{$0.id==t.id}) { archive.trips[i]=t }
        else { archive.trips.append(t) }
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
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:FlightAlerts.identifiers(t))
    }
    func clear(examplesOnly:Bool) {
        let removed=archive.trips.filter{ !examplesOnly || $0.source == .example }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:removed.flatMap(FlightAlerts.identifiers))
        if examplesOnly {
            let removedIDs = Set(removed.map(\.id))
            if let id = archive.settings.glanceID, removedIDs.contains(id) { archive.settings.glanceID = nil }
            archive.plans = archive.plans?.filter { !removedIDs.contains($0.key) }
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
        let clean=term.trimmingCharacters(in:.whitespacesAndNewlines)
        if !clean.isEmpty { preferences.recent=Array(([clean]+preferences.recent.filter{$0 != clean}).prefix(8)) }
    }
    func nextLeg(_ t:Trip) -> Trip? {
        sorted.first { next in
            next.id != t.id && next.friend==t.friend && next.origin==t.destination &&
            next.departure >= t.arrival && next.departure.timeIntervalSince(t.arrival) < 24*3600 &&
            next.reportedPhase != .cancelled
        }
    }
    func toggleFavorite(_ airport:Airport) {
        if preferences.favoriteAirports.contains(airport.code) { archive.settings.favoriteAirports.removeAll{$0==airport.code} }
        else { archive.settings.favoriteAirports.append(airport.code) }
    }
    func updateNotifications() async {
        let center=UNUserNotificationCenter.current()
        guard !testing else { return }
        center.removeAllPendingNotificationRequests()
        guard preferences.notifications else { return }
        do {
            guard try await center.requestAuthorization(options:[.alert,.sound]) else {
                preferences.notifications=false;error="Enable notifications in iPhone Settings to receive reminders.";return
            }
            var count=0
            for trip in sorted where trip.alertLevel != "Off" && trip.source != .example && trip.reportedPhase != .cancelled {
                for request in FlightAlerts.requests(trip, lead:preferences.minutesBefore,now:now,plan:archive.plans?[trip.id]) where count<60 {
                    guard preferences.notifications else { return }
                    try await center.add(request)
                    count+=1
                }
            }
        } catch { self.error="Some reminders could not be scheduled. Check notification permission." }
    }

    func exportCSV() throws -> URL {
        let output=FileManager.default.temporaryDirectory.appending(path:"OpenFlighty.csv")
        let iso=ISO8601DateFormatter()
        let header="Flight,Airline,From,To,DepartureUTC,ArrivalUTC,Seat,Cabin,Aircraft,Friend,Source\r\n"
        func escaped(_ raw:String)->String {
            let protect=raw.first.map{ "=+-@\t\r".contains($0) } ?? false
            return "\"" + (protect ? "'" : "") + raw.replacingOccurrences(of:"\"",with:"\"\"") + "\""
        }
        let lines=sorted.map { t in
            [t.flight,t.airline,t.origin,t.destination,iso.string(from:t.departure),iso.string(from:t.arrival),
             t.seat,t.cabin,t.aircraft,t.friend,t.source.rawValue].map(escaped).joined(separator:",")
        }
        let csv=header+lines.joined(separator:"\r\n")
        try Data(csv.utf8).write(to:output,options:[.atomic,.completeFileProtection])
        return output
    }
}

enum FlightAlerts {
    static func identifiers(_ t:Trip) -> [String] { ["pre","depart","arrive","leave"].map{"openflighty-\(t.id)-\($0)"} }
    static func requests(_ t:Trip, lead:Int, now:Date, plan:DeparturePlan? = nil) -> [UNNotificationRequest] {
        let name=t.friend.isEmpty ? t.flight : "\(t.friend) · \(t.flight)"
        let gate=t.gate.isEmpty ? "" : " · Gate \(t.gate)"
        var dates=[t.takeoff.addingTimeInterval(-Double(lead*60)),t.takeoff,t.touchdown]
        var lines=["Scheduled departure in \(duration(lead))\(gate)","Scheduled departure from \(t.origin)\(gate)","Expected arrival at \(t.destination)"]
        if let plan, plan.notify, t.reportedPhase != .landed && t.reportedPhase != .diverted {
            dates.append(plan.leave(before: t.takeoff))
            lines.append("Time to leave for \(t.origin). Allow \(duration(plan.total)) before departure.")
        }
        return dates.indices.compactMap { index in
            guard dates[index].timeIntervalSince(now)>1 && (index != 1 || t.alertLevel == "All") else { return nil }
            let note=UNMutableNotificationContent()
            note.title="\(name) · \(t.compact)"
            note.body=lines[index]
            note.sound = .default
            return .init(identifier:identifiers(t)[index], content:note,trigger:UNTimeIntervalNotificationTrigger(timeInterval:dates[index].timeIntervalSince(now), repeats:false))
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
