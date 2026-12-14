import SwiftUI

struct WeatherDetails: View {
    @Bindable var desk: ForecastDesk
    let reduced: Bool
    @State private var anchorDay: Int?
    @State private var activeMetric = 0
    private var paper: Color { Color(weather:0xF0E8DF) }
    private var ink: Color { Color(weather:0x292529) }
    private var blue: Color { Color(weather:0x1672B8) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let k = min(w/393,h/852)
            if let report = desk.report, let hour = desk.hour, let day = desk.day {
                let metrics = rows(hour,day)
                ZStack {
                    RadialGradient(colors:[paper,paper,Color(weather:0xDACFC4),Color(weather:0x574E4B)],
                                   center:.center,startRadius:0,endRadius:h*0.62)
                    VStack(spacing:0) {
                        HStack {
                            Button { desk.pane = nil } label: { Image(systemName:"xmark").frame(width:44,height:44) }
                                .accessibilityLabel("Close details").accessibilityIdentifier("detail-done")
                            Spacer()
                            Text(desk.atReference && !desk.stale ? "NOW" : desk.place.local(hour.time,"EEE d · h a"))
                                .font(.weatherMono(12*k,bold:true))
                            Spacer()
                            Button { desk.select(desk.reference); anchorDay = desk.today; desk.detailWeek = false } label: {
                                Image(systemName:"clock.arrow.circlepath").frame(width:44,height:44)
                            }.accessibilityLabel(desk.stale ? "Last saved hour" : "Now")
                        }.padding(.horizontal,15)
                        .frame(height:44*k)
                        Text(desk.dimension.rawValue)
                            .font(.display(57*k)).tracking(-2*k).foregroundStyle(blue)
                            .frame(height:69*k)
                            .accessibilityIdentifier("detail-heading")
                        Spacer(minLength:3)
                        illustration(hour,k:k)
                            .frame(width:min(w*0.8,330*k),height:min(280*k,h*0.32))
                            .id(desk.dimension)
                            .transition(.opacity)
                        Spacer(minLength:7)
                        memberRows(metrics,scale:k)
                            .frame(width:min(w*0.74,286*k))
                            .frame(minHeight:115*k,alignment:.bottom)
                        chart(report,scale:k)
                            .frame(width:min(w*0.75,297*k),height:124*k)
                            .padding(.top,12*k)
                        HStack(spacing:9) {
                            Button("DAY") { desk.detailWeek = false; anchorDay = desk.selectedDay }
                            Button { desk.detailWeek.toggle(); anchorDay = desk.selectedDay } label: {
                                Capsule().fill(.black.opacity(0.14)).frame(width:42*k,height:20*k)
                                    .overlay(alignment:desk.detailWeek ? .trailing : .leading) {
                                        Circle().fill(ink).frame(width:20*k,height:20*k)
                                    }
                            }.accessibilityLabel("Toggle week").accessibilityIdentifier("detail-period")
                            Button("WEEK") { desk.detailWeek = true }
                        }
                        .font(.weatherMono(12*k,bold:true)).padding(.top,12*k)
                    }
                    .padding(.top,47*k).padding(.bottom,54*k)
                    HStack {
                        step(-1)
                        Spacer()
                        step(1)
                    }.padding(.horizontal,4)
                }
                .frame(width:w,height:h)
                .foregroundStyle(ink)
                .buttonStyle(.plain)
                .contentShape(Rectangle())
                .simultaneousGesture(DragGesture(minimumDistance:35).onEnded { gesture in
                    if gesture.startLocation.y > h*0.7 { return }
                    if abs(gesture.translation.width) > max(50,abs(gesture.translation.height)) {
                        change(gesture.translation.width < 0 ? 1 : -1)
                    } else if gesture.translation.height > 115 { desk.pane = nil }
                })
                .onAppear { anchorDay = desk.selectedDay }
            }
        }
        .ignoresSafeArea()
    }

    private func step(_ value: Int) -> some View {
        Button { change(value) } label: {
            Image(systemName:value < 0 ? "arrow.left" : "arrow.right")
                .font(.system(size:18,weight:.medium))
                .foregroundStyle(.white)
                .frame(width:40,height:40).background(.black.opacity(0.21),in:Circle())
        }.accessibilityLabel(value > 0 ? "Next detail" : "Previous detail")
        .accessibilityIdentifier(value > 0 ? "detail-next" : "detail-prev")
    }

    private func change(_ step: Int) {
        let cases = WeatherDimension.allCases
        let now = cases.firstIndex(of:desk.dimension) ?? 0
        withAnimation(reduced ? nil : .easeInOut(duration:0.24)) {
            desk.dimension = cases[(now+step+cases.count)%cases.count]
            activeMetric = 0
        }
    }

    @ViewBuilder private func illustration(_ hour: ForecastHour,k: CGFloat) -> some View {
        switch desk.dimension {
        case .temp:
            BigReading(text:desk.atlas.units.degrees(hour.celsius,suffix:false),skin:desk.atlas.skin)
                .frame(height:280*k)
        case .sun:
            ZStack {
                SkyScene(sky:hour.day ? .sunny : .clear,daylight:hour.day,skin:desk.atlas.skin,
                         reduced:reduced).scaleEffect(1.43)
                if desk.atlas.skin == .play && hour.day {
                    HStack(spacing:14*k) {
                        Image(systemName:"asterisk").foregroundStyle(ink)
                        Image(systemName:"chevron.down").foregroundStyle(Color.pink)
                        Image(systemName:"asterisk").foregroundStyle(ink)
                    }.font(.system(size:24*k,weight:.heavy)).offset(y:1*k)
                }
            }
        case .air: WeatherVane(speed:hour.wind ?? 0,angle:hour.direction ?? 0,reduced:reduced)
        case .rain: RainIsland(intensity:hour.rainfall ?? 0,reduced:reduced)
        }
    }

    private func value(_ n: Double?, _ suffix: String = "", digits: Int = 0) -> String {
        guard let n, n.isFinite else { return "—" }
        let number = n.formatted(.number.precision(.fractionLength(digits)))
        return number+(suffix.isEmpty ? "" : " "+suffix)
    }

    private func rows(_ h: ForecastHour,_ day: ForecastDay) -> [(String,String)] {
        let u = desk.atlas.units
        switch desk.dimension {
        case .temp:
            return [("Temperature",u.degrees(h.celsius)),("High",u.degrees(day.high)),("Low",u.degrees(day.low)),
                    ("Feels like",u.degrees(h.feels)),("Humidity",value(h.humidity,"%")),("Dew point",u.degrees(h.dewPoint))]
        case .sun:
            return [("UV Index",value(h.uv)),("Sunrise",day.sunrise.map { desk.place.local($0,"h:mm a") } ?? "—"),
                    ("Sunset",day.sunset.map { desk.place.local($0,"h:mm a") } ?? "—")]
        case .air:
            return [("Wind speed",value(h.wind.map(u.wind),u.speed.rawValue)),("Wind gust",value(h.gust.map(u.wind),u.speed.rawValue)),
                    ("Wind direction",h.compass),("Visibility",value(h.visibility.map(u.distance),u.distanceUnit,digits:1)),
                    ("Pressure",value(h.pressure,"HPA")),("AQI",value(h.aqi)),("Grass pollen",value(h.pollen,"/M³"))]
        case .rain:
            return [("Rate",value(h.rainfall.map(u.rain),u.rainUnit+"/H",digits:2)),("Chance",value(h.chance,"%")),
                    ("Cloud cover",value(h.coverage,"%")),("Type",h.sky.hasRain || h.sky == .snow ? h.sky.rawValue : "—")]
        }
    }

    private func memberRows(_ rows: [(String,String)],scale: CGFloat) -> some View {
        VStack(spacing:0) {
            ForEach(rows.indices,id:\.self) { n in
                Button {
                    if canGraph(n) { activeMetric = n }
                } label: {
                    HStack(spacing:6) {
                        Text(rows[n].0.uppercased())
                        Spacer()
                        Text(rows[n].1.uppercased()).lineLimit(1).minimumScaleFactor(0.63)
                    }
                    .font(.weatherMono(12*scale,bold:n == activeMetric))
                    .tracking(0.5)
                    .padding(.horizontal,9*scale)
                    .frame(height:22*scale)
                    .foregroundStyle(n == activeMetric ? paper : ink)
                    .background(n == activeMetric ? ink : Color.clear,in:Capsule())
                    .overlay(alignment:.bottom) {
                        if n != activeMetric { Rectangle().fill(.black.opacity(0.12)).frame(height:0.5).padding(.horizontal,8) }
                    }
                }
                .accessibilityIdentifier("metric-"+rows[n].0)
            }
        }
    }

    private func canGraph(_ n: Int) -> Bool {
        switch desk.dimension {
        case .sun: n == 0
        case .air: n != 2
        case .rain: n != 3
        case .temp: true
        }
    }

    private func metric(_ index: Int,report: WeatherReport) -> Double? {
        let h = report.hours[index], u = desk.atlas.units
        let day = report.days[report.dayIndex(at:index)]
        switch desk.dimension {
        case .temp:
            switch activeMetric {
            case 1: return u.temp(day.high)
            case 2: return u.temp(day.low)
            case 3: return h.feels.map(u.temp)
            case 4: return h.humidity
            case 5: return h.dewPoint.map(u.temp)
            default: return u.temp(h.celsius)
            }
        case .sun: return h.uv
        case .air:
            switch activeMetric {
            case 1: return h.gust.map(u.wind)
            case 3: return h.visibility.map(u.distance)
            case 4: return h.pressure
            case 5: return h.aqi
            case 6: return h.pollen
            default: return h.wind.map(u.wind)
            }
        case .rain:
            if activeMetric == 1 { return h.chance }
            if activeMetric == 2 { return h.coverage }
            return h.rainfall.map(u.rain)
        }
    }

    private func series(_ report: WeatherReport) -> [Int] {
        if desk.detailWeek { return report.days.indices.map { report.noon(on:$0) } }
        let day = min(report.days.count-1,anchorDay ?? desk.selectedDay)
        let first = day == desk.today ? desk.reference : report.index(at:report.days[day].start)
        return Array(first..<min(report.hours.count,first+24))
    }

    private func chart(_ report: WeatherReport,scale: CGFloat) -> some View {
        let indices = series(report)
        let values = indices.map { metric($0,report:report) }
        let nearest = indices.indices.min { abs(indices[$0]-desk.selected) < abs(indices[$1]-desk.selected) } ?? 0
        return VStack(spacing:4) {
            HStack(spacing:1) {
                let slots = Array(stride(from:0,to:indices.count,by:desk.detailWeek ? 1 : 6))
                ForEach(slots,id:\.self) { i in
                    let label = desk.detailWeek ? desk.place.local(report.hours[indices[i]].time,"EEE") : desk.displayTime(indices[i])
                    Text(label).font(.weatherMono(10*scale))
                        .frame(maxWidth:.infinity,alignment:.leading).lineLimit(1).minimumScaleFactor(0.56)
                }
            }
            MetricGraph(values:values,index:nearest,precipitation:desk.dimension == .rain)
            Slider(value:Binding(get:{Double(nearest)},set:{ value in
                let i = min(indices.count-1,max(0,Int(value.rounded())))
                if indices.indices.contains(i) { desk.select(indices[i],feedback:true) }
            }),in:0...Double(max(1,indices.count-1)),step:1)
            .tint(ink).accessibilityLabel("Forecast time").accessibilityIdentifier("detail-scrubber")
        }
    }
}

private struct MetricGraph: View {
    let values: [Double?]
    let index: Int
    let precipitation: Bool
    var body: some View {
        let present = values.compactMap { $0 }
        let low = present.min() ?? 0, high = present.max() ?? 1
        return HStack(spacing:4) {
            Canvas { context,size in
                let step = size.width/CGFloat(max(1,values.count-1))
                let span = max(0.001,high-low)
                var path = Path()
                var connected = false
                var focus: CGPoint?
                for (n,value) in values.enumerated() {
                    guard let value else { connected = false; continue }
                    let f = low == high ? 0.5 : (value-low)/span
                    let pt = CGPoint(x:CGFloat(n)*step,y:4+(size.height-8)*(1-f))
                    if connected { path.addLine(to:pt) } else { path.move(to:pt) }
                    connected = true
                    if n == index { focus = pt }
                    if precipitation {
                        let bar = CGRect(x:pt.x-step*0.44,y:pt.y,width:step*0.88,height:size.height-pt.y)
                        context.fill(Path(bar),with:.color(.cyan.opacity(0.64)))
                    }
                }
                context.stroke(path,with:.color(precipitation ? .blue : .black),style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
                if let spot = focus {
                    context.fill(Path(ellipseIn:CGRect(x:spot.x-3.4,y:spot.y-3.4,width:6.8,height:6.8)),with:.color(.black))
                }
            }
            if present.isEmpty { Text("UNAVAILABLE").font(.weatherMono(11)) }
            else {
                VStack(alignment:.trailing) {
                    Text(high.formatted(.number.precision(.fractionLength(0...1))))
                    Spacer()
                    Text(low.formatted(.number.precision(.fractionLength(0...1))))
                }.font(.weatherMono(10))
            }
        }
    }
}

private struct WeatherVane: View {
    let speed: Double
    let angle: Double
    let reduced: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval:1/24,paused:reduced)) { timeline in
            let t = reduced ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context,size in
                let k = min(size.width/335,size.height/243)
                context.translateBy(x:size.width/2,y:size.height/2)
                context.scaleBy(x:k,y:k)
                let blue = Color(weather:0x1374AA), coral = Color(weather:0xFF4862), violet = Color(weather:0xB793EB)
                context.fill(Path(ellipseIn:CGRect(x:-91,y:94,width:182,height:16)),with:.color(.black.opacity(0.06)))
                context.fill(Path(CGRect(x:-2,y:-101,width:4,height:208)),with:.color(blue))
                context.stroke(Path(ellipseIn:CGRect(x:-142,y:-10,width:284,height:34)),with:.color(blue),lineWidth:3)
                let wobble = sin(t*1.3)*0.06
                context.rotate(by:.degrees((angle-45)*0.12+wobble*28))
                var arrow = Path()
                arrow.move(to:CGPoint(x:-122,y:1))
                for (x,y) in [(-57.0,-35.0),(-66,-5),(55,-5),(83,-26),(118,-26),(109,1),(118,28),(83,28),(55,7),(-66,7),(-57,37)] {
                    arrow.addLine(to:CGPoint(x:x,y:y))
                }
                arrow.closeSubpath()
                context.fill(arrow,with:.color(coral))
                context.rotate(by:.degrees(-(angle-45)*0.12-wobble*28))
                context.draw(Text("N").font(.display(38)).foregroundStyle(coral),at:CGPoint(x:-47,y:-15))
                for i in 0...2 {
                    let a = t*max(0.25,speed*0.44)+Double(i)*2.094
                    let end = CGPoint(x:cos(a)*49,y:-84+sin(a)*8)
                    var arm = Path()
                    arm.move(to:CGPoint(x:0,y:-84)); arm.addLine(to:end)
                    context.stroke(arm,with:.color(violet),lineWidth:4)
                    let r = 13+8*abs(cos(a))
                    context.fill(Path(ellipseIn:CGRect(x:end.x-r,y:end.y-17,width:2*r,height:34)),with:.color(violet))
                }
            }
        }
    }
}

private struct RainIsland: View {
    let intensity: Double
    let reduced: Bool
    var body: some View {
        TimelineView(.animation(minimumInterval:1/28,paused:reduced)) { frame in
            Canvas { context,size in
                let t = reduced ? 0 : frame.date.timeIntervalSinceReferenceDate
                let y = size.height*0.74
                var rock = Path()
                rock.move(to:CGPoint(x:4,y:y))
                for i in 0...15 {
                    let p = Double(i)/15
                    rock.addLine(to:CGPoint(x:size.width*p,y:y+12+47*sin(p * .pi)+8*cos(p*47)))
                }
                rock.addLine(to:CGPoint(x:size.width-4,y:y))
                rock.closeSubpath()
                context.fill(rock,with:.linearGradient(Gradient(colors:[.black,.gray,.black]),startPoint:.zero,endPoint:CGPoint(x:size.width,y:y)))
                context.fill(Path(ellipseIn:CGRect(x:1,y:y-10,width:size.width-2,height:25)),with:.color(.cyan))
                if intensity > 0 {
                    for i in 0..<32 {
                        let p = (t*(0.7+Double(i%4)*0.1)+Double(i)*0.338).truncatingRemainder(dividingBy:1)
                        let x = CGFloat((i*97)%289)/289*size.width
                        let drop = CGRect(x:x,y:(y-21)*p*p,width:9,height:20)
                        context.fill(Path(roundedRect:drop,cornerRadius:4),with:.color(Color(weather:0x07B0FA)))
                    }
                }
            }
        }
    }
}
