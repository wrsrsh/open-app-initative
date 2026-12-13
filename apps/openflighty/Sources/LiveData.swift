import Foundation
import SwiftUI
import EventKit
import EventKitUI

struct WeatherReading: Decodable {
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
        guard let temp else {return "—"}
        return metric ? "\(Int(temp.rounded()))°C" : "\(Int((temp * 1.8 + 32).rounded()))°F"
    }
}

struct LiveFlightResponse: Decodable {
    struct ReportError: Decodable { let code: String? }
    struct Record: Decodable {
        struct Leg: Decodable {
            let iata, terminal, gate, baggage, scheduled, estimated, actual: String?
            func time(_ s:String?) -> Date? {
                guard let s else { return nil }
                if let standard=ISO8601DateFormatter().date(from:s) { return standard }
                let f=ISO8601DateFormatter()
                f.formatOptions=[.withInternetDateTime,.withFractionalSeconds]
                return f.date(from:s)
            }
            var date: Date? { time(scheduled) }
            var difference:Int {
                guard let original=date, let updated=time(actual) ?? time(estimated) else { return 0 }
                return Int((updated.timeIntervalSince(original)/60).rounded())
            }
        }
        struct Carrier: Decodable { let name: String? }
        struct Identifier: Decodable { let iata: String? }
        struct Aircraft: Decodable { let registration, iata: String? }
        struct Position: Decodable { let latitude, longitude, altitude, speed_horizontal: Double? }
        let flight_status:String?
        let departure, arrival:Leg?
        let airline:Carrier?
        let flight:Identifier?
        let aircraft:Aircraft?
        let live:Position?

        func itinerary(asOf:Date) -> Trip? {
            guard let a=departure,let b=arrival,let from=a.iata,let to=b.iata,
                  let flightCode=flight?.iata,let start=a.date, let end=b.date else { return nil }
            var item=Trip(flight:flightCode,airline:airline?.name ?? "Airline",origin:from,destination:to,
                          departure:start,arrival:end,source:.provider)
            item.gate=a.gate ?? ""; item.exitGate=b.gate ?? ""; item.terminal=a.terminal ?? ""
            item.arrivalTerminal=b.terminal ?? "";item.baggage=b.baggage ?? ""
            item.delay=a.difference;item.arrivalDelay=b.difference
            item.aircraft=aircraft?.iata ?? "";item.tail=aircraft?.registration ?? ""
            item.refreshed=asOf
            if let lat=live?.latitude,let lon=live?.longitude,(-90...90).contains(lat),(-180...180).contains(lon) {
                item.latitude=lat;item.longitude=lon;item.altitude=live?.altitude;item.speed=live?.speed_horizontal
            }
            item.reportedPhase=["active":.aloft,"landed":.landed,"cancelled":.cancelled,"diverted":.diverted][flight_status ?? ""]
            return item.isValid ? item : nil
        }
    }
    let data:[Record]?
    let error:ReportError?
}

actor AirlineService {
    static let shared = AirlineService()
    private let session:URLSession
    private var lastWeather:[String:(Date,WeatherReading)]=[:]
    private var lastWeatherRequest:Date = .distantPast
    private init() {
        let config=URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest=17
        config.urlCache=nil
        config.httpCookieStorage=nil
        config.httpAdditionalHeaders=["User-Agent":"OpenFlighty/1.0 (iOS airport observations)"]
        session=URLSession(configuration:config)
    }
    func load(_ url:URL) async throws -> Data {
        do {
            let (data,response)=try await session.data(from:url)
            guard let status=(response as? HTTPURLResponse)?.statusCode else { throw FlightError.offline }
            switch status {
            case 200: return data
            case 204: throw FlightError.noWeather
            case 401: throw FlightError.key
            case 403: throw FlightError.unavailable
            case 429: throw FlightError.limit
            default: throw FlightError.offline
            }
        } catch let e as FlightError { throw e }
        catch { throw FlightError.offline } // omit URL and secret query parameters from diagnostics
    }
    func weather(_ airport:Airport) async throws -> WeatherReading {
        guard airport.station.count == 4 else { throw FlightError.noWeather }
        if let entry=lastWeather[airport.station],Date.now.timeIntervalSince(entry.0)<600 { return entry.1 }
        guard Date.now.timeIntervalSince(lastWeatherRequest)>=1 else { throw FlightError.limit }
        var parts=URLComponents(string:"https://aviationweather.gov/api/data/metar")!
        parts.queryItems=[.init(name:"ids",value:airport.station),.init(name:"format",value:"json")]
        lastWeatherRequest = .now
        let raw=try await load(parts.url!)
        guard let item=try? JSONDecoder().decode([WeatherReading].self, from:raw).first else { throw FlightError.noWeather }
        lastWeather[airport.station]=(.now,item)
        return item
    }
    func lookup(key:String, flight:String) async throws -> [Trip] {
        let code=flight.filter{!$0.isWhitespace}.uppercased()
        guard code.range(of:"^[A-Z0-9]{2}[0-9]{1,4}[A-Z]?$",options:.regularExpression) != nil else { throw FlightError.query }
        guard !key.isEmpty else { throw FlightError.key }
        var parts=URLComponents(string:"https://api.aviationstack.com/v1/flights")!
        parts.queryItems=[.init(name:"access_key",value:key),.init(name:"flight_iata",value:code)]
        let data=try await load(parts.url!)
        guard let response=try? JSONDecoder().decode(LiveFlightResponse.self,from:data) else { throw FlightError.data }
        if let e=response.error {
            if e.code?.contains("limit")==true { throw FlightError.limit }
            if e.code?.contains("access_key")==true {throw FlightError.key}
            throw FlightError.unavailable
        }
        let trips=(response.data ?? []).compactMap { $0.itinerary(asOf:.now) }
        if !((response.data ?? []).isEmpty),trips.isEmpty { throw FlightError.data }
        return trips.sorted { $0.departure<$1.departure }
    }
    func refresh(_ existing:Trip,key:String) async throws -> Trip {
        let results=try await lookup(key:key,flight:existing.flight)
        guard var found=results.first(where: { candidate in
            existing.from.calendar.isDate(candidate.departure,inSameDayAs:existing.departure) &&
            candidate.origin==existing.origin && candidate.destination==existing.destination
        }) else { throw FlightError.data }
        found.id=existing.id; found.note=existing.note; found.seat=existing.seat
        found.booking=existing.booking; found.friend=existing.friend
        found.alertLevel=existing.alertLevel;found.cabin=existing.cabin
        return found
    }
}

struct SaveEvent: UIViewControllerRepresentable {
    let trip:Trip
    @Environment(\.dismiss) var dismiss
    final class Delegate: NSObject, EKEventEditViewDelegate {
        let store=EKEventStore()
        var done:()->Void
        init(_ action:@escaping ()->Void) { done=action }
        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) { done() }
    }
    func makeCoordinator() -> Delegate { Delegate{ dismiss() } }
    func makeUIViewController(context:Context) -> EKEventEditViewController {
        let controller=EKEventEditViewController()
        controller.eventStore=context.coordinator.store
        let event=EKEvent(eventStore:context.coordinator.store)
        event.title="\(trip.flight) \(trip.compact)"
        event.location=trip.from.name
        event.startDate=trip.departure
        event.endDate=trip.arrival
        event.timeZone=trip.from.timeZone
        event.notes=trip.shareText
        controller.event=event;controller.editViewDelegate=context.coordinator
        return controller
    }
    func updateUIViewController(_ uiViewController:EKEventEditViewController,context:Context) {}
}

enum CalendarReader {
    static func extract(_ title:String,start:Date,end:Date)->Trip? {
        let text=title.uppercased()
        let words=text.components(separatedBy:CharacterSet.letters.inverted)
        let airports=words.filter { $0.count==3 && Airport.byCode[$0] != nil }
        guard airports.count>=2,let a=airports.dropLast().last,let b=airports.last,a != b else {return nil}
        let match=text.range(of:#"\b[A-Z0-9]{2}\s?[0-9]{1,4}[A-Z]?\b"#,options:.regularExpression)
        let flight=match.map{ String(text[$0]) } ?? "Flight"
        let t=Trip(flight:flight,airline:"Calendar",origin:a,destination:b,departure:start,arrival:end,source:.calendar)
        return t.isValid ? t : nil
    }
    static func upcoming() async throws -> [Trip] {
        let store=EKEventStore()
        guard try await store.requestFullAccessToEvents() else { throw FlightError.unavailable }
        let start=Date.now
        let predicate=store.predicateForEvents(withStart:start,end:start.addingTimeInterval(180*86400),calendars:nil)
        return store.events(matching:predicate).compactMap { event in
            guard !event.isAllDay,let title=event.title else {return nil}
            return extract(title,start:event.startDate,end:event.endDate)
        }.sorted { $0.departure<$1.departure }
    }
}
