import SwiftUI

@main
struct OpenWeather: App {
    @State private var desk = ForecastDesk()
    @Environment(\.scenePhase) private var scene

    var body: some Scene {
        WindowGroup {
            WeatherHome(desk:desk)
                .task(id:desk.lastRequest) { await desk.refresh() }
                .onChange(of:scene) { _,phase in if phase == .active && !desk.sample { desk.requestRefresh() } }
        }
    }
}

private struct WeatherHome: View {
    @Bindable var desk: ForecastDesk
    @Environment(\.accessibilityReduceMotion) private var systemReduced
    private var reduced: Bool { systemReduced || desk.atlas.reduced }

    var body: some View {
        ZStack {
            if let report = desk.report, let hour = desk.hour {
                WeatherOverview(desk:desk,report:report,hour:hour,reduced:reduced)
                    .accessibilityHidden(desk.pane != nil)
                    .allowsHitTesting(desk.pane == nil)
            } else { unavailable }
            if let pane = desk.pane {
                switch pane {
                case .details:
                    WeatherDetails(desk:desk,reduced:reduced)
                        .transition(.move(edge:.trailing))
                case .places:
                    WeatherPlaces(desk:desk).transition(.move(edge:.bottom))
                case .settings:
                    WeatherOptions(desk:desk).transition(.move(edge:.bottom))
                case .skin(let skin):
                    SkinGallery(desk:desk,initial:skin,reduced:reduced)
                        .transition(.move(edge:.bottom))
                case .upgrade:
                    SamplePlans(desk:desk,reduced:reduced).transition(.move(edge:.bottom))
                case .alert:
                    AdvisoryExample(desk:desk).transition(.move(edge:.bottom))
                }
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(desk.pane == nil && desk.light ? .light : .dark)
        .animation(reduced ? nil : .snappy(duration:0.32),value:desk.pane)
        .alert("OpenWeather",isPresented:Binding(get:{desk.saveError != nil},set:{ if !$0 { desk.saveError = nil } })) {
            Button("OK") { desk.saveError = nil }
        } message: { Text(desk.saveError ?? "") }
    }

    private var unavailable: some View {
        VStack(spacing:25) {
            Text(desk.place.name.uppercased()).font(.weatherMono(14))
            if desk.loading { ProgressView() }
            else {
                Image(systemName:"cloud.slash").font(.system(size:76,weight:.thin))
                Text("No saved forecast").font(.display(29))
                Text(desk.failure ?? "No local forecast is available.").font(.callout).foregroundStyle(.secondary)
                Button("Try again") { desk.requestRefresh() }.buttonStyle(.borderedProminent)
            }
            Button("Choose a place") { desk.pane = .places }.accessibilityIdentifier("weather-places")
            Button("Options") { desk.pane = .settings }.accessibilityIdentifier("weather-options")
        }
        .multilineTextAlignment(.center).foregroundStyle(.white)
        .padding(32).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Color(weather:0x232124).ignoresSafeArea())
    }
}

struct WeatherOverview: View {
    let desk: ForecastDesk
    let report: WeatherReport
    let hour: ForecastHour
    let reduced: Bool
    private var skin: WeatherSkin { desk.atlas.skin }
    private var text: String { desk.atlas.units.degrees(hour.celsius,suffix:false) }
    private var background: Color {
        if desk.colorRain { return Color(weather:0x1598D5) }
        return skin.background
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let maxW = min(w,h*0.72)
            let ratio = min(w/393,h/852)
            ZStack {
                background
                SkyScene(sky:hour.sky,daylight:hour.day,skin:skin,reduced:reduced,
                         rate:hour.rainfall ?? 0,direction:hour.direction ?? 210,windSpeed:hour.wind ?? 0)
                    .frame(width:maxW,height:h*0.265)
                    .position(x:w*0.5,y:h*0.252)
                    .onTapGesture { desk.showDetails() }
                Button { desk.showDetails() } label: {
                    BigReading(text:text,skin:skin)
                        .frame(width:maxW*0.92,height:h*0.396)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(desk.atlas.units.degrees(hour.celsius)) forecast details")
                .accessibilityIdentifier("weather-details")
                .position(x:w*0.5,y:h*0.565)
                Text(condition)
                    .font(.display(28*ratio)).tracking(-0.8)
                    .foregroundStyle(desk.ink).shadow(color:desk.colorRain ? .black.opacity(0.25) : .clear,radius:3)
                    .position(x:w*0.5,y:desk.colorRain ? h*0.742 : h*0.80)
                    .accessibilityIdentifier("weather-condition")
                if !desk.atReference && desk.atlas.period == .hours {
                    Button { desk.select(desk.reference) } label: {
                        Text(desk.displayTime(desk.selected))
                            .font(.narrow(17*ratio)).padding(.horizontal,10).frame(minHeight:30)
                            .background(desk.colorRain ? Color.cyan : desk.ink.opacity(0.16),in:Capsule())
                    }
                    .foregroundStyle(desk.ink)
                    .accessibilityLabel(desk.stale ? "Last saved hour" : "Return to now")
                    .accessibilityIdentifier("time-reset")
                    .position(x:w/2+(timelineFraction-0.5)*maxW*0.67,y:h*0.795)
                }
                header
                    .frame(width:w-34,height:48)
                    .position(x:w*0.5,y:max(61,h*0.093))
                if let alert = desk.alert {
                    Button { desk.pane = .alert } label: {
                        Text("!  EXAMPLE · \(alert.name.uppercased())  !")
                            .font(.weatherMono(14,bold:true)).foregroundStyle(.black)
                            .padding(.horizontal,16).padding(.vertical,11)
                            .background(Color(weather:0xFFBC20),in:Capsule())
                    }
                    .accessibilityIdentifier("sample-alert")
                    .position(x:w*0.5,y:h*0.287)
                }
                HStack(spacing:3) {
                    if desk.atlas.period == .days {
                        dayStrip(ratio)
                            .frame(width:maxW*0.74)
                    } else {
                        HourRail(desk:desk,report:report,indices:desk.timelineIndices)
                            .frame(width:maxW*0.72,height:72*ratio)
                    }
                    Button { desk.togglePeriod() } label: {
                        Image(systemName:"ellipsis").rotationEffect(.degrees(90))
                            .font(.system(size:21,weight:.medium))
                            .frame(width:46,height:58).contentShape(Rectangle())
                    }
                    .accessibilityLabel(desk.atlas.period == .days ? "Hourly forecast" : "Daily forecast")
                    .accessibilityIdentifier("period-toggle")
                    .opacity(0.62)
                }
                .foregroundStyle(desk.ink).buttonStyle(.plain)
                .frame(height:max(84*ratio,78))
                .contentShape(Rectangle())
                .simultaneousGesture(DragGesture(minimumDistance:18).onEnded { drag in
                    if abs(drag.translation.height) > abs(drag.translation.width) { desk.togglePeriod() }
                })
                .position(x:w*0.5+16,y:h*0.891)
                if desk.loading { ProgressView().position(x:31,y:max(61,h*0.093)) }
                if desk.failure != nil && !desk.sample {
                    Button("Refresh") { desk.requestRefresh() }
                        .font(.weatherMono(10)).position(x:42,y:max(61,h*0.093))
                }
            }
            .frame(width:w,height:h)
            .foregroundStyle(desk.ink)
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance:36).onEnded { value in
                guard value.startLocation.y < h*0.78, abs(value.translation.width) > abs(value.translation.height)*1.5,
                      abs(value.translation.width) > 72 else { return }
                desk.switchPlace(value.translation.width < 0 ? 1 : -1)
            })
        }
        .ignoresSafeArea()
        .animation(reduced ? nil : .easeInOut(duration:0.34),value:desk.colorRain)
    }

    private var timelineFraction: CGFloat {
        CGFloat(desk.selected-desk.reference)/CGFloat(max(1,desk.timelineIndices.count-1))
    }

    private var condition: String {
        if hour.sky.hasRain, let value = hour.chance { return "\(hour.sky.rawValue) \(Int(value.rounded()))%" }
        return hour.sky.rawValue
    }

    private var header: some View {
        ZStack {
            Button { desk.pane = .places } label: {
                VStack(spacing:3) {
                    Text(desk.place.name.uppercased())
                        .font(.weatherMono(12,bold:true)).tracking(1.15).lineLimit(1).minimumScaleFactor(0.7)
                    Text(desk.sourceNote).font(.weatherMono(8)).opacity(0.69).lineLimit(1)
                }
                .frame(maxWidth:251,minHeight:44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(desk.place.name+", "+desk.sourceNote)
            .accessibilityIdentifier("weather-places")
            HStack {
                Spacer()
                Button { desk.pane = .settings } label: {
                    Image(systemName:"hexagon.fill").font(.system(size:15))
                        .opacity(0.24)
                        .frame(width:34,height:34)
                        .overlay(Circle().stroke(desk.ink.opacity(0.23),lineWidth:1))
                        .frame(width:45,height:45).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Weather options").accessibilityIdentifier("weather-options")
            }
        }
    }

    private func dayStrip(_ ratio: CGFloat) -> some View {
        HStack(spacing:0) {
            ForEach(report.days.indices,id:\.self) { index in
                let day = report.days[index]
                Button { desk.showDetails(day:index) } label: {
                    VStack(spacing:1) {
                        Text(index == desk.today && !desk.stale ? "TODAY" : desk.place.local(day.start,"EEE"))
                            .font(.weatherMono(9*ratio,bold:true)).minimumScaleFactor(0.63).lineLimit(1)
                        SkyMark(condition:day.sky,light:desk.light)
                            .frame(width:27*ratio,height:26*ratio)
                        Text(desk.atlas.units.degrees(day.high,suffix:false))
                            .font(.narrow(20*ratio)).frame(height:20*ratio)
                        Text(desk.atlas.units.degrees(day.low,suffix:false))
                            .font(.narrow(19*ratio)).frame(height:19*ratio)
                            .opacity(0.44)
                    }
                    .frame(maxWidth:.infinity).contentShape(Rectangle())
                }
                .accessibilityLabel("\(desk.place.local(day.start,"EEEE")), \(day.sky.rawValue), \(desk.atlas.units.degrees(day.high))")
                .accessibilityIdentifier("forecast-day-\(index)")
            }
        }
    }
}

struct HourRail: View {
    let desk: ForecastDesk
    let report: WeatherReport
    let indices: [Int]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = min(32,geo.size.height*0.49)
            let count = CGFloat(max(1,indices.count))
            let values = indices.map { report.hours[$0].celsius }
            let low = values.min() ?? 0, high = values.max() ?? 1
            VStack(spacing:6) {
                ZStack(alignment:.leading) {
                    Capsule().fill(.black.opacity(desk.light ? 0.17 : 0.26))
                    ForEach(Array(indices.enumerated()),id:\.offset) { column,index in
                        let slot = report.hours[index]
                        let range = (slot.celsius-low)/max(0.001,high-low)
                        let color: Color = slot.sky.hasRain ? .cyan : slot.sky == .snow ? .white : .orange
                        Rectangle().fill(color.opacity(slot.sky.hasRain ? 0.72 : 0.045+0.05*range))
                            .frame(width:w/count+0.5,height:h)
                            .offset(x:CGFloat(column)*w/count)
                    }
                    ForEach([false,true],id:\.self) { top in
                        let offset = values.firstIndex(of:top ? high : low) ?? 0
                        Text(desk.atlas.units.degrees(top ? high : low,suffix:false))
                            .font(.narrow(18)).foregroundStyle(desk.ink)
                            .position(x:max(13,min(w-13,(CGFloat(offset)+0.5)*w/count)),y:h/2)
                    }
                    if let i = indices.firstIndex(of:desk.selected) {
                        let x = min(w-6,max(6,(CGFloat(i)+0.5)*w/count))
                        Circle().fill(.white).frame(width:12,height:12)
                            .overlay(Circle().trim(from:0.25,to:0.75).fill(.black))
                            .position(x:x,y:h/2)
                    }
                }
                .clipShape(Capsule()).frame(height:h)
                HStack {
                    ForEach(Array(stride(from:0,to:indices.count,by:3)),id:\.self) { n in
                        Text(desk.displayTime(indices[n]).replacingOccurrences(of:"PM",with:"").replacingOccurrences(of:"AM",with:"A"))
                            .font(.weatherMono(9)).lineLimit(1).minimumScaleFactor(0.55)
                            .frame(maxWidth:.infinity)
                    }
                }.foregroundStyle(desk.ink.opacity(0.61))
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { sample in
                guard !indices.isEmpty else { return }
                let index = max(0,min(indices.count-1,Int(sample.location.x/max(1,w)*count)))
                desk.select(indices[index],feedback:true)
            })
        }
        .accessibilityElement(children:.ignore).accessibilityLabel("Hourly forecast")
        .accessibilityValue(desk.displayTime(desk.selected)).accessibilityIdentifier("hour-rail")
        .accessibilityAdjustableAction { direction in
            guard let i = indices.firstIndex(of:desk.selected) else { return }
            let next = min(indices.count-1,max(0,i+(direction == .increment ? 1 : -1)))
            desk.select(indices[next])
        }
    }
}
