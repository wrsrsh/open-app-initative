import Foundation

@main
struct WeatherChecks {
    static func checkSkinStrip() {
        let skins = WeatherSkin.allCases
        let sizes = [(320, 500), (375, 627), (375, 724), (390, 751), (393, 755),
                     (402, 779), (430, 837), (768, 966), (756, 320), (568, 250)]
        for (w, h) in sizes {
            let size = CGSize(width: w, height: h)
            let rail = SkinStripLayout(size: size)
            let step = rail.gap + rail.target
            let viewport = 0...size.width
            let end = 2 * rail.margin + CGFloat(skins.count - 1) * step + rail.target - size.width
            precondition(rail.height >= rail.target && rail.target >= 44 && rail.target >= rail.badge)
            precondition(rail.artworkDragLimit < size.height - rail.bottomPadding - rail.height)
            for index in skins.indices {
                // A selected badge can be centered even at either end. The
                // adjacent badge must fit entirely before the next tap.
                let origin = CGFloat(index) * step
                precondition(origin >= 0 && origin <= end + 0.001)
                for item in skins.indices where abs(item - index) <= 1 {
                    let left = rail.margin + CGFloat(item) * step - origin
                    precondition(viewport.contains(left) && viewport.contains(left + rail.target))
                    if item == index { precondition(abs(left + rail.target/2 - size.width/2) < 0.001) }
                }
            }
        }
        print("Verified", skins.count, "skin positions and adjacent tap targets at", sizes.count, "sizes")
    }

    static func main() throws {
        checkSkinStrip()
        try WeatherFixtureChecks.run()
        precondition(DemoOffer.selected(bundle:false,yearly:false) == .app)
        precondition(DemoOffer.selected(bundle:true,yearly:true) == .annual)
        precondition(DemoOffer.selected(bundle:true,yearly:false) == .monthly)
        precondition(DemoOffer.app.summary == "$19.98/year ($1.67/month)")
        precondition(DemoOffer.annual.summary == "$39.98/year ($3.33/month)")
        precondition(DemoOffer.monthly.summary == "$6.98/month")
        precondition(DemoOffer.money(DemoOffer.monthly.annualCents) == "$83.76")
        precondition(DemoOffer.annualDiscount == 52)
        try WeatherSculpture.verifyMaterials(directory:CommandLine.arguments.dropFirst(2).first)
        let clouds = WeatherReport.example(.seattle)
        let index = clouds.index(at:clouds.fetched)
        precondition(clouds.valid && clouds.hours[index].sky == .cloudy && clouds.hours[index].celsius == 9)
        precondition(clouds.days.count == 7 && clouds.dayIndex(at:index) == 0)
        let alert = clouds.exampleAlert!
        precondition(!alert.active(at:clouds.fetched) && alert.active(at:alert.starts) && !alert.active(at:alert.ends))
        let lisboa = WeatherReport.example(.lisbon)
        let lisbonNow = lisboa.index(at:lisboa.fetched)
        let current = lisboa.hours[lisbonNow]
        precondition(current.sky == .mostly && current.celsius == 21 && current.compass == "NE")
        precondition(lisboa.hours[lisbonNow+4].sky == .drizzle && lisboa.hours[lisbonNow+4].chance == 38)
        precondition(lisboa.hours[lisbonNow+9].day == false && lisboa.hours[lisbonNow+9].aqi == nil)
        for city in Place.examples {
            let series = WeatherReport.example(city)
            precondition(series.valid && series.days.count == 7)
            for day in 0...6 {
                let midday = series.noon(on:day)
                precondition(city.local(series.hours[midday].time,"HH") == "12" && series.dayIndex(at:midday) == day)
            }
        }
        var checks = 0
        for n in -115...180 {
            for step in [0.013,0.15,1,3.7,12,99,2000] {
                let start = Double(n)/2
                let series: [Double?] = [start,nil,start+step,start-step,start+2*step]
                let contrast: [Double?] = [nil,start-3*step,nil,start+6*step]
                guard let axis = ForecastScale(series,companion:contrast) else { preconditionFailure() }
                precondition((2...6).contains(axis.ticks.count))
                precondition(axis.ticks.first! >= start+6*step-0.0001 && axis.ticks.last! <= start-3*step+0.0001)
                precondition(axis.fraction(axis.low) == 0 && axis.fraction(axis.high) == 1)
                precondition(axis.fraction(start-step) < axis.fraction(start+step))
                checks += 1
            }
        }
        precondition(ForecastScale([nil,.nan,.infinity]) == nil)
        precondition(ForecastScale([0,0],zeroBased:true)?.low == 0)
        precondition(ForecastScale([1012,1012]) != nil)
        print("Verified \(checks) shared chart scales, missing data, calm and steady conditions")

        var units = WeatherUnits()
        precondition(units.degrees(current.celsius) == "21°C")
        units.fahrenheit = true
        units.imperial = true
        units.speed = .mph
        precondition(units.degrees(current.celsius) == "70°F")
        precondition(abs(units.rain(25.4)-1) < 1e-7 && abs(units.wind(10)-22.36936) < 0.001)
        precondition(units.distance(1609.344) == 1 && units.degrees(nil) == "—")
        var atlas = WeatherAtlas()
        atlas.add(.london)
        atlas.add(.london)
        atlas.remove(.seattle)
        precondition(atlas.places.count == 2 && atlas.place == .london)
        atlas.cache[clouds.place.id] = clouds
        atlas.skin = .play
        let storage = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:storage) }
        let url = storage.appendingPathComponent("Atlas.plist")
        try atlas.save(url)
        let loaded = try WeatherAtlas.load(url)
        precondition(loaded == atlas && loaded.demoPlan == nil)
        for offer in DemoOffer.allCases {
            var changed = loaded
            changed.demoPlan = offer.rawValue
            try changed.save(url)
            var restored = try WeatherAtlas.load(url)
            precondition(restored.demoPlan.flatMap(DemoOffer.init(rawValue:)) == offer)
            restored.demoPlan = nil
            precondition(restored == loaded)
        }
        print("Checked sample plan terms and restored only the local selection")
        let invalid = Data(#"{"hourly":{"time":[0]},"daily":{"time":[0]}}"#.utf8)
        precondition((try? WeatherProvider.decodeForecast(invalid,air:nil,for:.london,fetched:Date())) == nil)
        if let folder = CommandLine.arguments.dropFirst().first {
            func fixture(_ name: String) throws -> Data { try Data(contentsOf:URL(fileURLWithPath:folder+"/"+name+".json")) }
            let matches = try WeatherProvider.decodePlaces(fixture("search"))
            guard let city = matches.first else { fatalError("Geocoder returned no cities") }
            let live = try WeatherProvider.decodeForecast(fixture("meteo"),air:fixture("air"),for:city,fetched:Date())
            let partial = try WeatherProvider.decodeForecast(fixture("meteo"),air:nil,for:city,fetched:Date())
            precondition(live.valid && live.days.count == 7 && live.hours.count >= 166)
            precondition(partial.hours.allSatisfy { $0.aqi == nil && $0.pollen == nil })
            precondition(live.stale(at:live.fetched.addingTimeInterval(4*3600)))
            print("Provider responses decoded:",city.name,live.place.zone,live.hours.count,"hours,",live.days.count,"days")
        }
        print("Weather checks passed: local days, sun, air gaps, units, stale forecasts, expiry, location and skin persistence")
    }
}
