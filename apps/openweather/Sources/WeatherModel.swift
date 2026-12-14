import Foundation

enum Sky: String, CaseIterable, Codable, Sendable {
    case clear = "Clear"
    case sunny = "Sunny"
    case fair = "Mostly Clear"
    case partly = "Partly Cloudy"
    case mostly = "Mostly Cloudy"
    case cloudy = "Cloudy"
    case fog = "Fog"
    case drizzle = "Drizzle"
    case rain = "Rain"
    case snow = "Snow"
    case storm = "Thunderstorm"
    case unknown = "Unavailable"

    init(wmo: Int, day: Bool, cover: Double?) {
        switch wmo {
        case 0: self = day ? .sunny : .clear
        case 1: self = .fair
        case 2: self = (cover ?? 50) > 64 ? .mostly : .partly
        case 3: self = .cloudy
        case 45,48: self = .fog
        case 51...57: self = .drizzle
        case 61...67,80...82: self = .rain
        case 71...77,85,86: self = .snow
        case 95...99: self = .storm
        default: self = .unknown
        }
    }

    var hasRain: Bool { self == .rain || self == .storm || self == .drizzle }
    var hasCloud: Bool { ![.sunny,.clear,.unknown].contains(self) }
    var hasSun: Bool { [.sunny,.clear,.fair,.partly,.mostly,.drizzle].contains(self) }
}

struct Place: Identifiable, Hashable, Codable, Sendable {
    var id: String
    var name: String
    var region: String
    var latitude: Double
    var longitude: Double
    var zone: String

    static let seattle = Place(id:"example-seattle",name:"Seattle",region:"Washington, US",latitude:47.61,longitude:-122.33,zone:"America/Los_Angeles")
    static let lisbon = Place(id:"example-lisbon",name:"Lisbon",region:"Portugal",latitude:38.72,longitude:-9.14,zone:"Europe/Lisbon")
    static let reykjavik = Place(id:"example-reykjavik",name:"Reykjavík",region:"Iceland",latitude:64.15,longitude:-21.94,zone:"Atlantic/Reykjavik")
    static let jaipur = Place(id:"example-jaipur",name:"Jaipur",region:"Rajasthan, India",latitude:26.91,longitude:75.79,zone:"Asia/Kolkata")
    static let london = Place(id:"example-london",name:"London",region:"United Kingdom",latitude:51.51,longitude:-0.13,zone:"Europe/London")
    static let examples: [Place] = [.seattle,.lisbon,.jaipur,.reykjavik,.london]

    var example: Bool { id.hasPrefix("example-") }
    var timeZone: TimeZone { TimeZone(identifier:zone) ?? .gmt }
    var calendar: Calendar {
        var calendar = Calendar(identifier:.gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    func local(_ date: Date, _ pattern: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = pattern
        return formatter.string(from:date).uppercased()
    }
}

enum SpeedUnit: String, CaseIterable, Codable, Sendable {
    case ms = "m/s", kmh = "km/h", mph = "mph"
    var multiplier: Double {
        switch self {
        case .ms: 1
        case .kmh: 3.6
        case .mph: 2.2369362921
        }
    }
}

struct WeatherUnits: Codable, Equatable, Sendable {
    var fahrenheit = false
    var speed = SpeedUnit.ms
    var imperial = false
    var degree: String { fahrenheit ? "°F" : "°C" }
    var rainUnit: String { imperial ? "IN" : "MM" }
    var distanceUnit: String { imperial ? "MI" : "KM" }
    func temp(_ c: Double) -> Double { fahrenheit ? c*1.8+32 : c }
    func rain(_ mm: Double) -> Double { imperial ? mm/25.4 : mm }
    func distance(_ meters: Double) -> Double { meters / (imperial ? 1609.344 : 1000) }
    func wind(_ ms: Double) -> Double { ms*speed.multiplier }
    func degrees(_ value: Double?, suffix: Bool = true) -> String {
        guard let value, value.isFinite else { return "—" }
        return String(Int(temp(value).rounded())) + (suffix ? degree : "")
    }
}

struct ForecastHour: Codable, Identifiable, Equatable, Sendable {
    var time: Date
    var sky: Sky
    var day: Bool
    var celsius: Double
    var feels: Double?
    var humidity: Double?
    var dewPoint: Double?
    var chance: Double?
    var rainfall: Double?
    var wind: Double?
    var gust: Double?
    var direction: Double?
    var visibility: Double?
    var pressure: Double?
    var uv: Double?
    var coverage: Double?
    var aqi: Double?
    var pollen: Double?
    var id: Date { time }

    var compass: String {
        guard let direction, direction.isFinite else { return "—" }
        let angle = (direction.truncatingRemainder(dividingBy:360)+360).truncatingRemainder(dividingBy:360)
        return ["N","NE","E","SE","S","SW","W","NW"][Int((angle/45).rounded())%8]
    }
}

/// Both traces share an axis. The companion is drawn only when its units
/// match the selected metric, for example gusts alongside steady wind.
struct ForecastScale {
    let low: Double
    let high: Double
    let ticks: [Double]
    let decimals: Int

    init?(_ values: [Double?], companion: [Double?] = [], zeroBased: Bool = false) {
        let valid = (values + companion).compactMap { $0 }.filter(\.isFinite)
        guard var floorValue = valid.min(), var ceiling = valid.max() else { return nil }
        if zeroBased { floorValue = min(0,floorValue) }
        if ceiling == floorValue {
            let offset = max(0.1,abs(floorValue)*0.01)
            if !zeroBased { floorValue -= offset }
            ceiling += offset
        }
        let range = ceiling-floorValue
        guard range > 0, range.isFinite else { return nil }
        let unit = pow(10,floor(log10(range/4)))
        guard unit > 0 && unit.isFinite else { return nil }
        var stride = unit
        for scale in [1.0,2.0,2.5,5.0,10.0] {
            stride = unit*scale
            if ceil(ceiling/stride)-floor(floorValue/stride) <= 5 { break }
        }
        let lo = floor(floorValue/stride)*stride, hi = ceil(ceiling/stride)*stride
        guard lo.isFinite, hi.isFinite, hi > lo else { return nil }
        let steps = max(1,min(5,Int(((hi-lo)/stride).rounded())))
        low = lo
        high = hi
        decimals = stride >= 1 && stride.rounded() == stride ? 0 : (stride >= 0.1 && abs(stride*10 - (stride*10).rounded()) < 0.00001 ? 1 : 2)
        ticks = (0...steps).reversed().map { i in
            let value = lo + Double(i)*stride
            return abs(value) < stride/100 ? 0 : value
        }
    }

    func fraction(_ number: Double) -> Double {
        max(0,min(1,(number-low)/(high-low)))
    }
}

struct ForecastDay: Identifiable, Codable, Equatable, Sendable {
    var start: Date
    var high: Double
    var low: Double
    var sunrise: Date?
    var sunset: Date?
    var sky: Sky
    var id: Date { start }
}

struct SampleNotice: Codable, Equatable, Sendable {
    var starts: Date
    var ends: Date
    var name: String
    func active(at time: Date) -> Bool { time >= starts && time < ends }
}

struct WeatherReport: Codable, Equatable, Sendable {
    var place: Place
    var fetched: Date
    var hours: [ForecastHour]
    var days: [ForecastDay]
    var exampleAlert: SampleNotice?
    var valid: Bool {
        guard !hours.isEmpty, !days.isEmpty, days.count <= 10, hours.count <= 244,
              hours.allSatisfy({ $0.celsius.isFinite && abs($0.celsius) < 180 }),
              zip(hours,hours.dropFirst()).allSatisfy({ $0.time < $1.time }),
              days.allSatisfy({ $0.low.isFinite && $0.high.isFinite && $0.low <= $0.high }),
              zip(days,days.dropFirst()).allSatisfy({ $0.start < $1.start }) else { return false }
        return true
    }

    func index(at date: Date) -> Int {
        var lo = 0, hi = hours.count
        while lo < hi {
            let mid = (lo+hi)/2
            if hours[mid].time <= date { lo = mid+1 } else { hi = mid }
        }
        return min(hours.count-1,max(0,lo-1))
    }

    func dayIndex(at hourIndex: Int) -> Int {
        let time = hours[min(hours.count-1,max(0,hourIndex))].time
        return days.lastIndex { $0.start <= time } ?? 0
    }

    func noon(on day: Int) -> Int {
        let start = days[min(days.count-1,max(0,day))].start
        return index(at:place.calendar.date(bySettingHour:12,minute:0,second:0,of:start) ?? start)
    }

    func stale(at date: Date) -> Bool {
        !place.example && (date.timeIntervalSince(fetched) > 3*3600 || (hours.last?.time ?? .distantPast) < date)
    }

    static func example(_ city: Place) -> Self {
        let calendar = city.calendar
        let midnight = calendar.date(from:DateComponents(year:2026,month:10,day:26))!
        let lisbon = city == .lisbon, seattle = city == .seattle
        let cold = city == .reykjavik, warm = city == .jaipur
        let high: [Double] = seattle ? [13,13,10,11,10,11,12] : lisbon ? [23,21,20,20,19,22,24] :
            cold ? [6,5,3,2,5,4,3] : warm ? [32,31,30,31,29,29,28] : [15,13,12,14,16,15,17]
        let low: [Double] = seattle ? [8,7,7,5,6,4,3] : lisbon ? [15,14,14,15,13,13,15] :
            cold ? [1,-1,-2,-3,-1,-3,-2] : warm ? [18,19,18,17,18,16,17] : [11,10,8,8,8,9,12]
        let predictions: [Sky] = seattle ? [.rain,.partly,.rain,.drizzle,.rain,.rain,.partly] :
            lisbon ? [.mostly,.drizzle,.rain,.partly,.fair,.sunny,.sunny] :
            cold ? [.snow,.snow,.cloudy,.clear,.fog,.snow,.fog] :
            warm ? [.sunny,.fair,.sunny,.sunny,.partly,.fair,.sunny] : [.rain,.mostly,.cloudy,.rain,.fair,.drizzle,.partly]
        var hours = [ForecastHour](), days = [ForecastDay]()
        for i in 0..<7 {
            let start = calendar.date(byAdding:.day,value:i,to:midnight)!
            let rise = start.addingTimeInterval(Double(420+(cold ? 110 : 0)+i)*60)
            let set = start.addingTimeInterval(Double(1059-(cold ? 67 : 0)-i)*60)
            days.append(ForecastDay(start:start,high:high[i],low:low[i],sunrise:rise,sunset:set,sky:predictions[i]))
            let next = calendar.date(byAdding:.day,value:1,to:start)!
            var time = start
            while time < next {
                let h = calendar.component(.hour,from:time)
                let day = time >= rise && time < set
                let heat = (cos((Double(h)-15)*Double.pi/12)+1)*0.5
                var sky = predictions[i]
                if seattle && i == 0 { sky = h < 16 ? .cloudy : h < 20 ? .rain : .storm }
                if lisbon && i == 0 { sky = h < 9 ? .fair : h < 17 ? .mostly : h < 20 ? .drizzle : .partly }
                if !day && sky == .sunny { sky = .clear }
                var c = low[i]+(high[i]-low[i])*heat
                if seattle && i == 0 { c = [9,9,9,8,8,8,9,9,10,12,13,13,12,10,9,10,11,11,10,10,10,9,9,8][h] }
                if lisbon && i == 0 { c = [17,16,16,15,15,15,15,16,17,18,19,20,21,21,21,22,23,21,19,18,17,16,16,15][h] }
                let chance = sky == .drizzle ? 38.0 : sky.hasRain ? 80.0 : sky == .snow ? 66.0 : 5.0
                let wind = 5.1+sin(Double(h+i)/3.8)*2.1
                let uv = day ? max(0,sin((Double(h)-7.0)/10.7 * .pi))*4 : 0
                var hour = ForecastHour(time:time,sky:sky,day:day,celsius:c,feels:c-3,
                                        humidity:60+(1-heat)*20,dewPoint:c-8,chance:chance,
                                        rainfall:sky.hasRain ? chance/50 : 0,wind:wind,gust:wind+5,
                                        direction:Double((h*17+i*14)%360),visibility:sky.hasRain ? 9500 : 30900,
                                        pressure:1012+cos(Double(h+i)/4)*1.8,uv:uv,coverage:day ? 63 : 74)
                if lisbon && i == 0 && h == 14 {
                    hour.humidity = 60; hour.wind = 7; hour.gust = 12; hour.direction = 45; hour.pressure = 1012; hour.uv = 3
                }
                if warm { hour.aqi = 76+Double((h*7)%28); hour.pollen = Double((h*3)%31) }
                hours.append(hour)
                time = time.addingTimeInterval(3600)
            }
        }
        let alert = SampleNotice(starts:midnight.addingTimeInterval(16*3600),ends:midnight.addingTimeInterval(23*3600),
                                 name:"Thunderstorm")
        return WeatherReport(place:city,fetched:midnight.addingTimeInterval(14*3600),hours:hours,days:days,
                             exampleAlert:seattle ? alert : nil)
    }
}

enum WeatherSkin: String, Codable, CaseIterable, Identifiable, Sendable {
    case graphite = "Graphite", amber = "Amber", opal = "Opal", chroma = "Chroma"
    case dice = "Dice", play = "Playmates", brass = "Brass", cedar = "Cedar"
    case porcelain = "Porcelain", aurora = "Aurora", wire = "Wireframe"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .graphite: "Common"
        case .amber,.chroma,.porcelain,.aurora: "Rare"
        case .opal,.brass,.wire: "Legendary"
        case .dice,.cedar: "Artist"
        case .play: "Secret"
        }
    }
    var light: Bool { [.amber,.play,.opal,.dice,.brass,.porcelain,.cedar].contains(self) }
}

/// Gallery sizes in points. The visual badge shrinks with the artwork, while
/// the scroll target keeps enough room for a tap, even on a short screen.
struct SkinStripLayout: Sendable {
    let scale: CGFloat
    let badge, target, gap, height, margin: CGFloat
    let bottomPadding: CGFloat
    let artworkDragLimit: CGFloat

    init(size: CGSize) {
        let s = max(0, min(size.width / 393, size.height / 755))
        scale = s
        badge = 61 * s
        target = max(44, 73 * s)
        gap = 18 * s
        height = max(target, 79 * s)
        margin = max(0, (size.width - target) / 2)
        bottomPadding = 27 * s
        artworkDragLimit = size.height - max(135 * s, height + bottomPadding + 8)
    }
}

/// Only the chosen sample's label is persisted. No purchase or entitlement
/// lives here. Each displayed equivalent comes from the same example cents.
enum DemoOffer: String, CaseIterable, Identifiable, Sendable {
    case app = "App Yearly"
    case monthly = "Super Monthly"
    case annual = "Super Yearly"

    var id: String { rawValue }
    var bundle: Bool { self != .app }
    var yearly: Bool { self != .monthly }
    var cents: Int {
        switch self {
        case .app: 1_998
        case .monthly: 698
        case .annual: 3_998
        }
    }
    var annualCents: Int { yearly ? cents : cents * 12 }
    var equivalent: Int { (annualCents + 6) / 12 }

    static func selected(bundle: Bool, yearly: Bool) -> Self {
        bundle ? (yearly ? .annual : .monthly) : .app
    }
    static func money(_ cents: Int) -> String {
        String(format:"$%d.%02d",cents / 100,cents % 100)
    }
    static var annualDiscount: Int {
        let base = monthly.annualCents
        return ((base - annual.cents) * 100 + base / 2) / base
    }

    var summary: String {
        let monthly = Self.money(equivalent) + "/month"
        return yearly ? "\(Self.money(cents))/year (\(monthly))" : monthly
    }
}

enum ForecastPeriod: String, Codable, Sendable { case hours, days }

struct WeatherAtlas: Codable, Equatable, Sendable {
    var places: [Place] = [.seattle,.lisbon]
    var selected = Place.seattle.id
    var cache: [String:WeatherReport] = [:]
    var skin = WeatherSkin.graphite
    var units = WeatherUnits()
    var period = ForecastPeriod.days
    var reduced = false
    var effects = true
    var examplesOnly = false
    var alertExamples = false
    var dismissed = false
    var demoPlan: String?
    var place: Place { places.first { $0.id == selected } ?? .seattle }

    mutating func add(_ city: Place) {
        if !places.contains(where:{ $0.id == city.id }) { places.append(city) }
        selected = city.id
    }

    mutating func remove(_ city: Place) {
        guard places.count > 1 else { return }
        places.removeAll { $0.id == city.id }
        cache[city.id] = nil
        if selected == city.id { selected = places.first?.id ?? Place.seattle.id }
    }

    func save(_ url: URL) throws {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
        try encoder.encode(self).write(to:url,options:.atomic)
    }

    static func load(_ url: URL) throws -> Self {
        guard FileManager.default.fileExists(atPath:url.path) else { return Self() }
        let value = try PropertyListDecoder().decode(Self.self,from:Data(contentsOf:url))
        guard value.places.contains(where:{ $0.id == value.selected }),
              Set(value.places.map(\.id)).count == value.places.count,
              value.cache.allSatisfy({ $0.value.valid && $0.value.place.id == $0.key }) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return value
    }
}
