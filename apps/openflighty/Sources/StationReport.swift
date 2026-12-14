import Foundation

struct WeatherReading: Decodable, Sendable {
    let icaoId: String
    let obsTime: TimeInterval?
    let temp: Double?
    let wspd: Double?
    let rawOb: String
    let fltCat: String?
    let cover: String?
    var date: Date? { obsTime.map(Date.init(timeIntervalSince1970:)) }
    var icon:String {
        if rawOb.contains(" TS") { return "cloud.bolt.rain.fill" }
        if rawOb.contains("RA ") { return "cloud.rain.fill" }
        if rawOb.contains("SN ") { return "cloud.snow.fill" }
        if cover == "CLR" || cover == "SKC" { return "sun.max.fill" }
        return cover == "OVC" ? "cloud.fill" : "cloud.sun.fill"
    }
    func temperature(metric: Bool) -> String {
        guard let temp, temp.isFinite, (-150...100).contains(temp) else {return "—"}
        return metric ? "\(Int(temp.rounded()))°C" : "\(Int((temp * 1.8 + 32).rounded()))°F"
    }
}

struct StationReport: Sendable {
    let reading: WeatherReading
    let fetched: Date
    var cached: Bool
    let synthetic: Bool

    func valid(at now: Date) -> Bool { (0..<600).contains(now.timeIntervalSince(fetched)) }
    /// Read back only a still-valid observation for the station that was
    /// requested. Preserve the original fetch time and example provenance.
    func replay(for station: String, at now: Date, allowExamples: Bool) -> Self? {
        guard station.count == 4, station == reading.icaoId, valid(at: now),
              !synthetic || allowExamples else { return nil }
        var copy = self
        copy.cached = true
        return copy
    }

    func mapLabel(_ airport: String, metric: Bool) -> String {
        let prefix = synthetic ? "Sample " : ""
        return prefix + airport + "  " + reading.temperature(metric: metric)
    }
}

struct ObservationCache: Sendable {
    private var records: [String:StationReport] = [:]

    func lookup(_ station: String, at now: Date) -> StationReport? {
        records[station]?.replay(for: station, at: now, allowExamples: true)
    }

    mutating func accept(_ reading: WeatherReading, for station: String, at now: Date, synthetic: Bool = false) -> StationReport? {
        guard station.count == 4, reading.icaoId == station else { return nil }
        let value = StationReport(reading: reading, fetched: now, cached: false, synthetic: synthetic)
        records[station] = value
        return value
    }
}

enum ExampleWeather: String, CaseIterable, Identifiable {
    case reported = "Sample report"
    case missing = "Missing temperature"
    case noStation = "No station"
    case failed = "Failed request"
    var id: String { rawValue }

    enum Failure: LocalizedError {
        case absent, unavailable
        var errorDescription: String? {
            switch self {
            case .absent: "Sample station unavailable. Choose another airport or try the sample report."
            case .unavailable: "Sample request failed. Your itinerary is still available."
            }
        }
    }

    func resolve(_ station: String, at now: Date, cache: inout ObservationCache) throws -> StationReport {
        if self == .noStation || station.count != 4 { throw Failure.absent }
        if self == .failed { throw Failure.unavailable }
        if let existing = cache.lookup(station, at: now),
           existing.synthetic, (existing.reading.temp == nil) == (self == .missing) { return existing }
        let reading = WeatherReading(icaoId: station, obsTime: now.addingTimeInterval(-420).timeIntervalSince1970,
                                     temp: self == .missing ? nil : 18, wspd: 7,
                                     rawOb: "Fictional observation · " + station, fltCat: nil, cover: "CLR")
        guard let value = cache.accept(reading, for: station, at: now, synthetic: true) else { throw Failure.absent }
        return value
    }
}
