import Foundation
#if canImport(CoreLocation)
import CoreLocation
#endif
#if canImport(SwiftUI)
import SwiftUI
#endif

struct Airport: Codable, Hashable, Identifiable {
    let code: String
    let station: String
    let name: String
    let city: String
    let country: String
    let lat: Double
    let lon: Double
    let zone: String

    var id: String { code }
    #if canImport(CoreLocation)
    var coordinate: CLLocationCoordinate2D { .init(latitude: lat, longitude: lon) }
    #endif
    var timeZone: TimeZone { TimeZone(identifier: zone) ?? .gmt }
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        return c
    }
    var flag: String {
        String(String.UnicodeScalarView(country.uppercased().unicodeScalars.compactMap {
            (65...90).contains($0.value) ? UnicodeScalar(127397 + $0.value) : nil
        }))
    }
    func time(_ date: Date, pattern: String = "h:mm a") -> String {
        let f = DateFormatter()
        f.timeZone = timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = pattern
        return f.string(from: date)
    }
    func meters(to other: Airport) -> Double {
        #if canImport(CoreLocation)
        CLLocation(latitude: lat, longitude: lon).distance(from: CLLocation(latitude: other.lat, longitude: other.lon))
        #else
        let scale = Double.pi / 180
        let a = pow(sin((other.lat - lat) * scale / 2), 2)
        let b = cos(lat * scale) * cos(other.lat * scale) * pow(sin((other.lon - lon) * scale / 2), 2)
        return 12_742_000 * asin(sqrt(min(1, max(0, a + b))))
        #endif
    }

    static let list: [Airport] = {
        guard let file = Bundle.main.url(forResource: "Airports", withExtension: "json"),
              let payload = try? Data(contentsOf: file), let decoded = try? JSONDecoder().decode([Airport].self, from: payload)
        else { fatalError("Missing Airports.json. Check the OpenFlighty resource target.") }
        return decoded
    }()
    static let byCode = Dictionary(uniqueKeysWithValues: list.map { ($0.code,$0) })
    static let hubs = ["SFO","JFK","LAX","LHR","HND","SIN","BLR","DEL","BOM","DXB","AMS","CDG","SYD","DFW","ORD","MIA"]
    static let searchIndex: [(String, Airport)] = list.map {
        ("\($0.code) \($0.station) \($0.city) \($0.name) \($0.country)".folding(options: [.caseInsensitive,.diacriticInsensitive], locale: .current),$0)
    }
    static func matches(_ query: String, limit: Int = 40) -> [Airport] {
        let q = query.trimmingCharacters(in:.whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale:.current)
        if q.isEmpty { return hubs.compactMap { byCode[$0] } }
        let found = searchIndex.filter { $0.0.contains(q) }
        func rank(_ point: (String,Airport)) -> Int {
            if point.1.code == q.uppercased() { return 0 }
            if point.0.hasPrefix(q) { return 1 }
            if hubs.contains(point.1.code) { return 2 }
            return 3
        }
        return found.sorted { (rank($0), $0.1.code) < (rank($1), $1.1.code) }.prefix(limit).map(\.1)
    }
    /// Transfer the user's selected wall day into the departure airport's time zone.
    func instant(day: Date, hour: Int, minute: Int, userCalendar: Calendar = .current) -> Date {
        var components = userCalendar.dateComponents([.year,.month,.day], from: day)
        components.hour = hour
        components.minute = minute
        return calendar.date(from: components) ?? day
    }
}

enum Origin: String, Codable { case example, manual, provider, calendar }
enum FlightPhase: String, Codable {
    case scheduled = "Scheduled", late = "Delayed", boarding = "Boarding", aloft = "In Flight", landed = "Landed", cancelled = "Cancelled", diverted = "Diverted"
    #if canImport(SwiftUI)
    var color: Color {
        switch self {
        case .cancelled,.diverted: return .red
        case .late: return .orange
        case .boarding, .aloft: return .flightBlue
        default: return .flightGreen
        }
    }
    #endif
}

struct Trip: Identifiable, Codable, Hashable {
    var id = UUID()
    var flight: String
    var airline: String
    var origin: String
    var destination: String
    var departure: Date
    var arrival: Date
    var source: Origin
    var gate = ""
    var exitGate = ""
    var terminal = ""
    var arrivalTerminal = ""
    var baggage = ""
    var delay = 0
    var arrivalDelay = 0
    var friend = ""
    var seat = ""
    var booking = ""
    var note = ""
    var cabin = ""
    var aircraft = ""
    var tail = ""
    var previousTail: String?
    var alertLevel = "Basics"
    var reportedPhase: FlightPhase?
    var refreshed: Date?
    var positionDate: Date?
    var latitude: Double?
    var longitude: Double?
    var altitude: Double?
    var speed: Double?
    var from: Airport { Airport.byCode[origin]! }
    var to: Airport { Airport.byCode[destination]! }
    var route: String { "\(from.city) to \(to.city)" }
    var compact: String { "\(origin) → \(destination)" }
    var isFriend: Bool { !friend.isEmpty }
    var flightKey: String {
        [flight.filter { !$0.isWhitespace }.uppercased(),origin,destination,from.time(departure, pattern:"yyyy-MM-dd"),friend.lowercased()].joined(separator:"|")
    }
    var scheduledMinutes: Int { Int(arrival.timeIntervalSince(departure)/60) }
    var takeoff: Date { departure.addingTimeInterval(60 * Double(delay)) }
    var touchdown: Date { arrival.addingTimeInterval(60 * Double(arrivalDelay)) }
    var miles: Int { Int((from.meters(to:to)/1609.344).rounded()) }
    var isValid: Bool { Airport.byCode[origin] != nil && Airport.byCode[destination] != nil && origin != destination && arrival > departure && arrival.timeIntervalSince(departure) <= 36 * 3600 && touchdown > takeoff }
    var shareText: String {
        var lines = source == .example ? ["Sample itinerary"] : []
        lines.append("\(airline) \(flight) · \(compact)")
        let original = reportedPhase == .cancelled || reportedPhase == .diverted
        if reportedPhase == .cancelled { lines.append("Cancelled · Original schedule") }
        else if reportedPhase == .diverted { lines.append("Diverted · Original route and schedule") }
        else if delay != 0 || arrivalDelay != 0 { lines.append("Updated gate times") }
        let pattern = "EEE, MMM d · h:mm a z"
        let start = from.time(original ? departure : takeoff, pattern: pattern)
        let end = to.time(original ? arrival : touchdown, pattern: pattern)
        lines.append(start + " to " + end)
        lines.append(route)
        return lines.joined(separator: "\n")
    }
    func portion(_ now: Date) -> Double {
        min(1, max(0,now.timeIntervalSince(takeoff)/max(1, touchdown.timeIntervalSince(takeoff))))
    }
    func phase(at now: Date) -> FlightPhase {
        if let status = reportedPhase, [.cancelled,.landed,.diverted].contains(status) { return status }
        if reportedPhase == .aloft && refreshed.map({ now.timeIntervalSince($0) < 1200 }) != false { return .aloft }
        if now >= touchdown { return .landed }
        if now >= takeoff { return .aloft }
        if takeoff.timeIntervalSince(now) < 35*60 { return .boarding }
        return delay > 0 ? .late : .scheduled
    }
    func description(at now: Date) -> String {
        switch phase(at:now) {
        case .cancelled: return "Cancelled"
        case .diverted: return "Diverted"
        case .landed: return "Landed"
        case .boarding: return "Boarding"
        case .aloft:
            let seconds = touchdown.timeIntervalSince(now)
            return seconds > 0 ? "Landing in " + duration(Int(ceil(seconds / 60))) : "Arrival pending"
        case .late: return "\(delay)m late"
        case .scheduled:
            let seconds = takeoff.timeIntervalSince(now)
            return seconds >= 86_400 ? from.time(takeoff, pattern: "EEE, MMM d") : "In " + duration(Int(ceil(seconds / 60)))
        }
    }
}

func duration(_ minutes: Int) -> String {
    let m = max(0,minutes)
    return m >= 60 ? "\(m/60)h" + (m%60 == 0 ? "" : " \(m%60)m") : "\(m)m"
}

struct RouteExample {
    let number: String
    let carrier: String
    let from: String
    let to: String
    let hour: Int
    let minute: Int
    let length: Int
    let frame: String

    init(_ num:String,_ name:String,_ a:String,_ b:String,_ h:Int,_ m:Int,_ time:Int,_ model:String) {
        number=num; carrier=name; from=a; to=b; hour=h; minute=m; length=time; frame=model
    }
    func trip(_ day: Date) -> Trip {
        let a = Airport.byCode[from]!
        let date = a.instant(day:day,hour:hour,minute:minute)
        var t = Trip(flight:number, airline:carrier, origin:from, destination:to, departure:date, arrival:date.addingTimeInterval(Double(length*60)),source:.example)
        t.aircraft = frame
        t.terminal = "2"; t.gate = "A10"; t.exitGate = "B22"; t.arrivalTerminal = "1"; t.baggage = "6"
        if number == "DL 1533" { t.terminal="1"; t.gate="F3"; t.arrivalTerminal="5"; t.exitGate="M11"; t.baggage="11" }
        return t
    }
    static let catalog: [Self] = [
        .init("AA 101","American","JFK","LAX",10,20,379,"Airbus A321"),
        .init("UA 215","United","SFO","JFK",11,0,330,"Boeing 757"),
        .init("JL 2","Japan Airlines","HND","SFO",16,25,550,"Boeing 777"),
        .init("BA 178","British Airways","JFK","LHR",8,5,420,"Boeing 787"),
        .init("AI 101","Air India","DEL","JFK",2,20,950,"Boeing 777"),
        .init("AI 173","Air India","DEL","SFO",3,0,965,"Boeing 777"),
        .init("6E 601","IndiGo","BLR","BOM",18,30,105,"Airbus A320neo"),
        .init("6E 515","IndiGo","DEL","BLR",11,0,165,"Airbus A321neo"),
        .init("EK 203","Emirates","DXB","JFK",2,50,855,"Airbus A380"),
        .init("SQ 322","Singapore","SIN","LHR",23,45,805,"Airbus A380"),
        .init("QF 1","Qantas","SYD","SIN",16,5,485,"Airbus A380"),
        .init("UA 837","United","SFO","NRT",11,30,670,"Boeing 787"),
        .init("AF 8","Air France","CDG","JFK",16,20,500,"Airbus A350"),
        .init("DL 450","Delta","LAX","JFK",8,0,324,"Boeing 767"),
        .init("BA 117","British Airways","LHR","JFK",8,25,485,"Boeing 777"),
        .init("AA 121","American","MIA","LAX",12,15,342,"Airbus A321"),
        .init("UA 209","United","ORD","SFO",16,45,283,"Boeing 737"),
        .init("EK 568","Emirates","DXB","BLR",21,20,235,"Boeing 777"),
        .init("SQ 31","Singapore","SFO","SIN",11,40,1015,"Airbus A350"),
        .init("DL 365","Delta","JFK","MIA",12,5,178,"Airbus A220"),
        .init("BA 142","British Airways","DEL","LHR",1,50,570,"Boeing 787"),
        .init("AY 6","Finnair","JFK","HEL",22,55,490,"Airbus A350"),
        .init("B6 16","JetBlue","SFO","JFK",22,0,325,"Airbus A321neo"),
        .init("UA 57","United","EWR","CDG",19,15,455,"Boeing 767"),
        .init("AS 331","Alaska","SEA","SFO",15,25,130,"Boeing 737"),
        .init("LH 400","Lufthansa","FRA","JFK",10,45,480,"Boeing 747"),
        .init("DL 1533","Delta","MSP","ORD",13,16,99,"Airbus A220")
    ]
    static func search(_ text: String, day:Date) -> [Trip] {
        let terms = text.uppercased().components(separatedBy:CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        return catalog.compactMap { r in
            let t=r.trip(day)
            let keys=[r.number, r.number.replacingOccurrences(of:" ",with:""), r.carrier,r.from,r.to,t.from.city, t.to.city, r.frame].joined(separator:" ").uppercased()
            return terms.allSatisfy(keys.contains) ? t : nil
        }
    }
    static func samples(_ now: Date) -> [Trip] {
        let minutes = [(-205,2),(480,1),(1690,0),(-9700,24),(-10250,16),(-47220,17),(-60400,7),(-91300,9),(-123400,10),(-155400,11),(-200500,13),(-220500,8)]
        return minutes.enumerated().map { i, sample in
            let (offset,index) = sample
            var t=catalog[index].trip(now)
            t.departure = Date(timeIntervalSince1970: (now.timeIntervalSince1970/300).rounded(.down)*300 + Double(offset*60))
            t.arrival = t.departure.addingTimeInterval(Double(catalog[index].length*60))
            t.seat = ["12A","23F","7C"][i%3]; t.cabin = ["Economy","Economy","Business"][i%3]
            if i==0 { t.tail="JA731J"; t.terminal="3";t.gate="112";t.arrivalTerminal="I";t.exitGate="A8" }
            if i==2 { t.delay=25; t.arrivalDelay=18; t.gate="32" }
            // Two archived examples keep early and late results distinct.
            if i == 5 { t.delay = 20; t.arrivalDelay = 37; t.tail = "EX-777" }
            if i == 6 { t.arrivalDelay = -17; t.tail = "EX-321" }
            if i == 7 { t.tail = "EX-380" }

            return t
        } + [("Maya",14,132),("Sam",15,360)].map { person,idx,delta in
            var t=catalog[idx].trip(now)
            t.friend=person; t.departure=now.addingTimeInterval(Double(delta*60))
            t.arrival=t.departure.addingTimeInterval(Double(catalog[idx].length*60));return t
        }
    }
}

#if canImport(SwiftUI)
extension Color {
    static let flightBlue = Color(red:0.03,green:0.55,blue:0.99)
    static let flightGreen = Color(red:0.01,green:0.64,blue:0.48)
    static let runway = Color(red:0.99,green:0.79,blue:0.12)
    static let surface = Color(uiColor:.secondarySystemGroupedBackground)
    static let flightBackground = Color(uiColor:.systemGroupedBackground)
}
#endif
