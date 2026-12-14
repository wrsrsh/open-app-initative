import SwiftUI
import CoreLocation
import UIKit

enum WeatherPane: Identifiable, Hashable {
    case settings, upgrade, skin(WeatherSkin), details, places, alert
    var id: Self { self }
}

enum WeatherDimension: String, CaseIterable, Identifiable {
    case temp = "Temp", sun = "Sun", air = "Air", rain = "Precip"
    var id: String { rawValue }
}

@MainActor @Observable
final class ForecastDesk {
    private let archive: URL
    private var readOnly = false
    let testing: Bool
    private(set) var atlas: WeatherAtlas
    private(set) var report: WeatherReport?
    private(set) var reference = 0
    private(set) var selected = 0
    private(set) var loading = false
    private(set) var failure: String?
    private(set) var lastRequest = UUID()
    private(set) var changedIcon = false
    var pane: WeatherPane?
    var dimension = WeatherDimension.temp
    var detailWeek = false
    var saveError: String?
    var place: Place { report?.place ?? atlas.place }
    var sample: Bool { place.example }
    var hour: ForecastHour? { report?.hours[selected] }
    var day: ForecastDay? { report.map { $0.days[$0.dayIndex(at:selected)] } }
    var atReference: Bool { selected == reference }
    var stale: Bool {
        guard let report, !sample else { return false }
        return report.stale(at:Date()) || failure != nil
    }
    var colorRain: Bool { hour?.sky.hasRain == true && atlas.skin == .play }
    var light: Bool { atlas.skin.light && !colorRain }
    var ink: Color { light ? Color(white:0.126) : .white }
    var alert: SampleNotice? {
        guard sample, atlas.alertExamples, !atlas.dismissed, let warning = report?.exampleAlert,
              let hour, warning.active(at:hour.time) else { return nil }
        return warning
    }

    init() {
        let args = ProcessInfo.processInfo.arguments
        let tests = args.contains("-checkpoints")
        testing = tests
        let folder = URL.applicationSupportDirectory.appendingPathComponent(tests ? "Weather-Checkpoints" : "Weather")
        let url = folder.appendingPathComponent("Places.plist")
        archive = url
        if tests && args.contains("-fresh") { try? FileManager.default.removeItem(at:folder) }
        var source = WeatherAtlas()
        var problem: String?
        do { source = try WeatherAtlas.load(url) }
        catch { problem = "Your saved forecasts couldn’t be opened. The original files are preserved." }
        if tests && args.contains("-lisbon") { source.add(.lisbon); source.period = .hours }
        if tests && args.contains("-play") { source.skin = .play }
        if tests && args.contains("-offline") { source.examplesOnly = true }
        if tests && args.contains("-saved-example") {
            var stale = WeatherReport.example(.reykjavik)
            stale.place.id = "saved-example"
            stale.place.name = "Reykjavík · Sample"
            source.add(stale.place)
            source.cache[stale.place.id] = stale
            source.examplesOnly = true
            if problem == nil { try? source.save(url) }
        }
        atlas = source
        if let problem { readOnly = true; saveError = problem }
        installReport(for:source.place)
    }

    func change(_ update: (inout WeatherAtlas) -> Void) {
        update(&atlas)
        guard !readOnly else { return }
        do { try atlas.save(archive) }
        catch { saveError = "Couldn’t save places and preferences. \(error.localizedDescription)" }
    }

    func choose(_ city: Place) {
        change { $0.add(city) }
        installReport(for:city)
        pane = nil
        lastRequest = UUID()
    }

    func remove(_ city: Place) {
        let active = atlas.selected == city.id
        change { $0.remove(city) }
        if active { installReport(for:atlas.place); lastRequest = UUID() }
    }

    func switchPlace(_ delta: Int) {
        guard atlas.places.count > 1, let current = atlas.places.firstIndex(where: { $0.id == atlas.selected }) else { return }
        let next = (current+delta+atlas.places.count)%atlas.places.count
        choose(atlas.places[next])
    }

    private func installReport(for city: Place) {
        failure = nil
        loading = false
        let source = city.example ? WeatherReport.example(city) : atlas.cache[city.id]
        report = source
        if let source {
            reference = source.index(at:city.example ? source.fetched : Date())
            selected = reference
        } else { selected = 0; reference = 0 }
    }

    func requestRefresh() { lastRequest = UUID() }

    func refresh() async {
        let city = atlas.place, taskID = lastRequest
        guard !city.example else { return }
        if atlas.examplesOnly || testing {
            failure = "Offline mode"
            return
        }
        loading = true
        defer { if taskID == lastRequest { loading = false } }
        do {
            let next = try await WeatherProvider.forecast(city)
            guard !Task.isCancelled, atlas.selected == city.id, taskID == lastRequest else { return }
            let pinned = atReference ? nil : hour?.time
            reference = next.index(at:Date())
            selected = pinned.map { next.index(at:$0) } ?? reference
            report = next
            failure = nil
            change { $0.cache[city.id] = next }
        } catch {
            guard !Task.isCancelled, taskID == lastRequest else { return }
            failure = "Offline · \(error.localizedDescription)"
        }
    }

    var sourceNote: String {
        guard let report else { return failure ?? "Loading forecast" }
        if sample { return "EXAMPLE · "+place.local(report.hours[selected].time,"MMM d") }
        let stamp = place.local(report.fetched,"MMM d · h:mm a")
        if stale { return "SAVED · \(stamp) · STALE" }
        return "FORECAST · \(stamp)"
    }

    var today: Int { report?.dayIndex(at:reference) ?? 0 }
    var selectedDay: Int { report?.dayIndex(at:selected) ?? 0 }
    var hourIndices: [Int] {
        guard let report else { return [] }
        let begin = selectedDay == today ? reference : report.index(at:report.days[selectedDay].start)
        return Array(begin..<min(report.hours.count,begin+24))
    }

    var timelineIndices: [Int] {
        guard let report else { return [] }
        return Array(reference..<min(report.hours.count,reference+24))
    }

    func select(_ index: Int, feedback: Bool = false) {
        guard let report, report.hours.indices.contains(index) else { return }
        if selected != index && feedback && atlas.effects { UISelectionFeedbackGenerator().selectionChanged() }
        selected = index
    }

    func selectDay(_ day: Int) {
        guard let report, report.days.indices.contains(day) else { return }
        select(day == today ? reference : report.noon(on:day),feedback:true)
    }

    func showDetails(day: Int? = nil) {
        if let day { selectDay(day) }
        dimension = .temp
        detailWeek = false
        pane = .details
    }

    func wear(_ skin: WeatherSkin) async {
        change { $0.skin = skin }
        changedIcon = false
        let app = UIApplication.shared
        guard app.supportsAlternateIcons else { return }
        let desired = skin == .play ? "AppIconPlay" : nil
        guard app.alternateIconName != desired else { return }
        do { try await app.setAlternateIconName(desired); changedIcon = true }
        catch { saveError = "The skin is active, but the Home Screen icon didn’t change. \(error.localizedDescription)" }
    }

    func togglePeriod() {
        change { $0.period = $0.period == .hours ? .days : .hours }
    }

    func displayTime(_ index: Int) -> String {
        guard let report,report.hours.indices.contains(index) else { return "—" }
        if index == reference { return sample ? "NOW" : stale ? "LAST" : "CURRENT" }
        return place.local(report.hours[index].time,"h a").replacingOccurrences(of:" ",with:"")
    }
}

@MainActor final class LocalForecastLocation: NSObject, @MainActor CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var reply: ((Result<Place,Error>) -> Void)?

    func request(_ done: @escaping (Result<Place,Error>) -> Void) {
        self.reply = done
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        else { locationManagerDidChangeAuthorization(manager) }
    }
    func cancel() { reply = nil; manager.stopUpdatingLocation() }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard reply != nil else { return }
        switch manager.authorizationStatus {
        case .authorizedAlways,.authorizedWhenInUse: manager.requestLocation()
        case .denied,.restricted: complete(.failure(CLError(.denied)))
        default: break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let value = locations.last, value.horizontalAccuracy >= 0 else { complete(.failure(CLError(.locationUnknown))); return }
        let lat = (value.coordinate.latitude*100).rounded()/100
        let lon = (value.coordinate.longitude*100).rounded()/100
        let city = Place(id:"local-\(lat)-\(lon)",name:"Nearby",region:"\(lat)°, \(lon)°",latitude:lat,longitude:lon,zone:TimeZone.current.identifier)
        complete(.success(city))
    }

    func locationManager(_ manager: CLLocationManager,didFailWithError error: Error) { complete(.failure(error)) }
    private func complete(_ result: Result<Place,Error>) { let send = reply; reply = nil; send?(result) }
}
