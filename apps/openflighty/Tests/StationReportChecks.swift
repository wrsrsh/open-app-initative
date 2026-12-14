import Foundation

@main enum StationReportChecks {
    static func main() throws {
        var cache = ObservationCache()
        let now = Date(timeIntervalSince1970: 1797159600)
        let first = try ExampleWeather.reported.resolve("KSFO", at: now, cache: &cache)
        precondition(!first.cached && first.synthetic)
        precondition(first.reading.temperature(metric: true) == "18°C")
        precondition(first.reading.temperature(metric: false) == "64°F")
        precondition(first.mapLabel("SFO", metric: true) == "Sample SFO  18°C")
        precondition(first.reading.date == now.addingTimeInterval(-420))
        let replayed = first.replay(for: "KSFO", at: now + 599, allowExamples: true)!
        precondition(replayed.cached && replayed.synthetic && replayed.fetched == first.fetched)
        precondition(replayed.reading.date == first.reading.date && !first.cached)
        precondition(first.replay(for: "KSFO", at: now - 1, allowExamples: true) == nil)
        precondition(first.replay(for: "KSFO", at: now + 600, allowExamples: true) == nil)
        precondition(first.replay(for: "KSFO", at: now, allowExamples: false) == nil)
        precondition(first.replay(for: "RJTT", at: now, allowExamples: true) == nil)
        let observation = StationReport(reading: first.reading, fetched: now, cached: false, synthetic: false)
        precondition(observation.replay(for: "KSFO", at: now, allowExamples: false)?.cached == true)
        precondition(cache.lookup("KJFK", at: now) == nil)
        precondition(cache.accept(first.reading, for: "KJFK", at: now) == nil)
        let second = try ExampleWeather.reported.resolve("KSFO", at: now.addingTimeInterval(599), cache: &cache)
        precondition(second.cached && second.fetched == now)
        precondition(cache.lookup("KSFO", at: now.addingTimeInterval(600)) == nil)
        let missing = try ExampleWeather.missing.resolve("KSFO", at: now, cache: &cache)
        precondition(missing.reading.temperature(metric: false) == "—" && !missing.cached)
        let replayedMissing = missing.replay(for: "KSFO", at: now + 5, allowExamples: true)
        precondition(replayedMissing?.mapLabel("SFO", metric: true) == "Sample SFO  —")
        for mode in [ExampleWeather.noStation, .failed] {
            do { _ = try mode.resolve("KSFO", at: now, cache: &cache); preconditionFailure() } catch {}
        }
        print("Station cache and sample checks passed")
    }
}
