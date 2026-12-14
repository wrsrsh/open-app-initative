import Foundation

/// Deterministic API-shaped responses make the provider checks runnable
/// without network access or a hidden copy of a downloaded forecast.
enum WeatherFixtureChecks {
    static func run() throws {
        let search = Data(#"{"results":[{"id":123,"name":"Field Station","latitude":12.5,"longitude":-21.3,"country":"Test region","timezone":"GMT"}]}"#.utf8)
        let places = try WeatherProvider.decodePlaces(search)
        precondition(places.count == 1 && places[0].name == "Field Station")
        let city = places[0]
        let start = 1_767_225_600
        let times = (0..<168).map { start + $0 * 3600 }
        let dates = (0..<7).map { start + $0 * 86400 }
        let current = Date(timeIntervalSince1970: Double(times[8]))
        let temperature = times.indices.map { Double($0 % 24) + 0.25 }
        let codes = [0, 1, 2, 3, 51, 61, 71, 95]
        var hourly: [String: Any] = [
            "time": times,
            "temperature_2m": temperature,
            "weather_code": times.indices.map { codes[$0 % codes.count] },
            "is_day": times.indices.map { (6...18).contains($0 % 24) ? 1 : 0 },
            "precipitation_probability": [0, NSNull(), 5],
            "cloud_cover": [0, 35, 93]
        ]
        let daily: [String: Any] = [
            "time": dates,
            "temperature_2m_min": Array(repeating: 0, count: 7),
            "temperature_2m_max": Array(repeating: 25, count: 7),
            "weather_code": Array(codes.prefix(7)),
            "sunrise": dates.map { $0 + 21_600 },
            "sunset": dates.map { $0 + 64_800 }
        ]
        func forecast() throws -> Data {
            try JSONSerialization.data(withJSONObject: ["timezone": "Etc/UTC", "hourly": hourly, "daily": daily])
        }
        let air = try JSONSerialization.data(withJSONObject: [
            "hourly": ["time": [times[4], times[2]], "us_aqi": [33, 42], "grass_pollen": [2, 7]]
        ])
        let report = try WeatherProvider.decodeForecast(forecast(), air: air, for: city, fetched: current)
        precondition(report.valid && report.hours.count == 168 && report.days.count == 7)
        precondition(report.place.zone == "Etc/UTC" && report.place.id == "city-123")
        precondition(report.hours[2].aqi == 42 && report.hours[4].pollen == 2 && report.hours[0].aqi == nil)
        precondition(report.hours[0].chance == 0 && report.hours[1].chance == nil && report.hours[99].chance == nil)
        precondition(report.hours[0].sky == .clear && report.hours[2].sky == .mostly)
        precondition(report.hours[4].sky == .drizzle && report.hours[7].sky == .storm && report.hours[8].sky == .sunny)
        precondition(report.index(at: current) == 8 && report.noon(on: 2) == 60)
        precondition(report.days[2].sunset == Date(timeIntervalSince1970: Double(times[66])))
        precondition(!report.stale(at: current) && report.stale(at: current.addingTimeInterval(14400)))
        let noAir = try WeatherProvider.decodeForecast(forecast(), air: Data("invalid".utf8), for: city, fetched: current)
        precondition(noAir.hours.allSatisfy { $0.aqi == nil && $0.pollen == nil })
        for broken in [Array(times.dropLast()) + [times.last! - 3600], Array(times.reversed())] {
            hourly["time"] = broken
            precondition((try? WeatherProvider.decodeForecast(forecast(), air: nil, for: city, fetched: current)) == nil)
        }
        hourly["time"] = times
        hourly["temperature_2m"] = Array(temperature.prefix(167))
        precondition((try? WeatherProvider.decodeForecast(forecast(), air: nil, for: city, fetched: current)) == nil)
        print("Verified 168 offline forecast hours, timestamp-matched air samples, optional fields and malformed responses")
    }
}
