import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum WeatherFailure: LocalizedError {
    case invalid, busy, unavailable
    var errorDescription: String? {
        switch self {
        case .invalid: "The provider returned incomplete forecast data."
        case .busy: "The provider is busy. Try again later."
        case .unavailable: "No forecast is available for this place right now."
        }
    }
}

enum WeatherProvider {
    private struct RegionList: Decodable {
        var results: [Region]?
        struct Region: Decodable {
            var id: Int
            var name: String
            var latitude: Double
            var longitude: Double
            var timezone: String?
            var country: String?
            var admin1: String?
        }
    }

    private struct Response: Decodable {
        var timezone: String?
        var hourly: [String:[Double?]]
        var daily: [String:[Double?]]?
    }

    private static func read(_ base: String, parameters: [String:String]) async throws -> Data {
        guard var url = URLComponents(string:base) else { throw WeatherFailure.invalid }
        url.queryItems = parameters.sorted { $0.key < $1.key }.map { URLQueryItem(name:$0.key,value:$0.value) }
        guard let address = url.url else { throw WeatherFailure.invalid }
        let request = URLRequest(url:address,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:12)
        let (data,response) = try await URLSession.shared.data(for:request)
        guard let http = response as? HTTPURLResponse else { throw WeatherFailure.invalid }
        if http.statusCode == 429 { throw WeatherFailure.busy }
        guard (200...299).contains(http.statusCode) else { throw WeatherFailure.unavailable }
        return data
    }

    static func cities(_ query: String) async throws -> [Place] {
        let result = try await read("https://geocoding-api.open-meteo.com/v1/search",
                                    parameters:["name":query,"count":"9","language":"en","format":"json"])
        return try decodePlaces(result)
    }

    static func decodePlaces(_ bytes: Data) throws -> [Place] {
        let response = try JSONDecoder().decode(RegionList.self,from:bytes)
        return (response.results ?? []).map {
            Place(id:"city-\($0.id)",name:$0.name,region:[$0.admin1,$0.country].compactMap { $0 }.joined(separator:", "),
                  latitude:$0.latitude,longitude:$0.longitude,zone:$0.timezone ?? "GMT")
        }
    }

    static func forecast(_ city: Place) async throws -> WeatherReport {
        var query = ["latitude":String(city.latitude),"longitude":String(city.longitude),
                     "timezone":"auto","timeformat":"unixtime","forecast_days":"7","wind_speed_unit":"ms"]
        query["hourly"] = "temperature_2m,precipitation_probability,precipitation,weather_code,relative_humidity_2m,dew_point_2m,apparent_temperature,uv_index,wind_speed_10m,wind_gusts_10m,wind_direction_10m,visibility,surface_pressure,cloud_cover,is_day"
        query["daily"] = "temperature_2m_max,temperature_2m_min,weather_code,sunrise,sunset"
        async let air = airReport(city)
        let weather = try await read("https://api.open-meteo.com/v1/forecast",parameters:query)
        return try await decodeForecast(weather,air:air,for:city,fetched:Date())
    }

    private static func airReport(_ city: Place) async -> Data? {
        let query = ["latitude":String(city.latitude),"longitude":String(city.longitude),
                     "timezone":"auto","timeformat":"unixtime","forecast_days":"5","hourly":"us_aqi,grass_pollen"]
        return try? await read("https://air-quality-api.open-meteo.com/v1/air-quality",parameters:query)
    }

    static func decodeForecast(_ bytes: Data, air: Data?, for city: Place, fetched: Date) throws -> WeatherReport {
        let weather = try JSONDecoder().decode(Response.self,from:bytes)
        let hours = weather.hourly
        guard let times = hours["time"],let daily = weather.daily,let dates = daily["time"] else { throw WeatherFailure.invalid }
        var place = city
        if let zone = weather.timezone, TimeZone(identifier:zone) != nil { place.zone = zone }
        var airValues: [Double:(Double?,Double?)] = [:]
        if let air, let response = try? JSONDecoder().decode(Response.self,from:air) {
            let metrics = response.hourly
            for (index,time) in (metrics["time"] ?? []).enumerated() {
                if let time { airValues[time] = (metrics.value("us_aqi",index),metrics.value("grass_pollen",index)) }
            }
        }
        let snapshots = times.enumerated().compactMap { index,time -> ForecastHour? in
            guard let time,let celsius = hours.value("temperature_2m",index) else { return nil }
            let daytime = hours.value("is_day",index) == 1
            let clouds = hours.value("cloud_cover",index)
            let condition = Sky(wmo:Int(hours.value("weather_code",index) ?? -1),day:daytime,cover:clouds)
            return ForecastHour(time:Date(timeIntervalSince1970:time),sky:condition,day:daytime,celsius:celsius,
                                feels:hours.value("apparent_temperature",index),humidity:hours.value("relative_humidity_2m",index),
                                dewPoint:hours.value("dew_point_2m",index),chance:hours.value("precipitation_probability",index),
                                rainfall:hours.value("precipitation",index),wind:hours.value("wind_speed_10m",index),
                                gust:hours.value("wind_gusts_10m",index),direction:hours.value("wind_direction_10m",index),
                                visibility:hours.value("visibility",index),pressure:hours.value("surface_pressure",index),
                                uv:hours.value("uv_index",index),coverage:clouds,aqi:airValues[time]?.0,pollen:airValues[time]?.1)
        }
        let days = dates.enumerated().compactMap { index,time -> ForecastDay? in
            guard let time, let high = daily.value("temperature_2m_max",index),
                  let low = daily.value("temperature_2m_min",index) else { return nil }
            let rise = daily.value("sunrise",index).map(Date.init(timeIntervalSince1970:))
            let set = daily.value("sunset",index).map(Date.init(timeIntervalSince1970:))
            return ForecastDay(start:Date(timeIntervalSince1970:time),high:high,low:low,sunrise:rise,sunset:set,
                               sky:Sky(wmo:Int(daily.value("weather_code",index) ?? -1),day:true,cover:nil))
        }
        let report = WeatherReport(place:place,fetched:fetched,hours:snapshots,days:days)
        guard report.valid, snapshots.count == times.count, days.count == dates.count,
              days.count >= 1, snapshots.count >= 20 else { throw WeatherFailure.invalid }
        return report
    }
}

private extension Dictionary where Key == String,Value == [Double?] {
    func value(_ key: String,_ i: Int) -> Double? {
        guard let values = self[key], values.indices.contains(i), let value = values[i], value.isFinite,
              abs(value) < 100_000_000_000 else { return nil }
        return value
    }
}
