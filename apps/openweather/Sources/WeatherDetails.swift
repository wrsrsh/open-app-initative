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
                    RadialGradient(stops:[
                        .init(color:paper,location:0.32),
                        .init(color:Color(weather:0xEAE1D9),location:0.55),
                        .init(color:Color(weather:0xD8CFC8),location:0.65),
                        .init(color:Color(weather:0xABA39C),location:0.75),
                        .init(color:Color(weather:0x3C3938),location:0.98)
                    ],center:.center,startRadius:0,endRadius:w*0.68)
                    .frame(width:w,height:w)
                    .scaleEffect(x:1.09,y:h/max(1,w))
                    .frame(width:w,height:h).clipped()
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
                            .frame(height:66*k).padding(.top,16*k)
                            .accessibilityIdentifier("detail-heading")
                        Spacer(minLength:3)
                        illustration(hour,k:k)
                            .frame(width:min(w*0.84,330*k),height:min(294*k,h*0.343))
                            .id(desk.dimension)
                            .transition(.opacity)
                        Spacer(minLength:7)
                        memberRows(metrics,scale:k)
                            .frame(width:min(w*0.67,260*k))
                            .frame(minHeight:115*k,alignment:.bottom)
                        chart(report,scale:k)
                            .frame(width:min(w*0.67,260*k),height:128*k)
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
                    .padding(.top,47*k).padding(.bottom,59*k)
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
                .frame(width:40,height:40).background(.black.opacity(0.27),in:Circle())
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
                .frame(height:295*k)
        case .sun:
            SkyScene(sky:hour.day ? .sunny : .clear,daylight:hour.day,skin:desk.atlas.skin,
                     reduced:reduced,showWind:false)
                .scaleEffect(1.56).offset(y:18*k)
        case .air: WeatherVane(speed:hour.wind ?? 0,angle:hour.direction ?? 0,reduced:reduced)
        case .rain: RainIsland(intensity:hour.rainfall ?? 0,reduced:reduced)
        }
    }

    private func value(_ n: Double?, _ suffix: String = "", digits: Int = 0) -> String {
        guard let n, n.isFinite else { return "—" }
        let number = String(format:"%.\(digits)f",n)
        return number+(suffix.isEmpty || suffix == "%" ? suffix : " "+suffix)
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

    private func companion(_ report: WeatherReport, at index: Int) -> Double? {
        let h = report.hours[index], units = desk.atlas.units
        switch (desk.dimension,activeMetric) {
        case (.temp,0): return h.feels.map(units.temp)
        case (.temp,3): return units.temp(h.celsius)
        case (.air,0): return h.gust.map(units.wind)
        case (.air,1): return h.wind.map(units.wind)
        default: return nil
        }
    }

    private func timeCodes(_ indices: [Int],report: WeatherReport) -> [(Int,String)] {
        let total = indices.count
        var output: [(Int,String)] = []
        for (n,index) in indices.enumerated() {
            let date = report.hours[index].time
            if desk.detailWeek {
                output.append((n,desk.place.local(date,"EEE").uppercased()))
            } else if n == 0 {
                output.append((n,desk.displayTime(index)))
            } else if n > 2, total-n >= 3, desk.place.calendar.component(.hour,from:date) % 6 == 0 {
                let short = desk.place.local(date,"ha").replacingOccurrences(of:"M",with:"")
                output.append((n,short))
            }
        }
        return output
    }

    private func chart(_ report: WeatherReport,scale: CGFloat) -> some View {
        let indices = series(report)
        let values = indices.map { metric($0,report:report) }
        let other = indices.map { companion(report,at:$0) }
        let nearest = indices.indices.min { abs(indices[$0]-desk.selected) < abs(indices[$1]-desk.selected) } ?? 0
        let labels = timeCodes(indices,report:report)
        let divisions = CGFloat(max(1,indices.count-1))
        let label = desk.place.local(report.hours[desk.selected].time,"EEE, h a")
        let axis = ForecastScale(values,companion:other,zeroBased:desk.dimension == .rain || desk.dimension == .sun)
        return VStack(spacing:0) {
            GeometryReader { space in
                ForEach(labels.indices,id:\.self) { slot in
                    let mark = labels[slot]
                    let width = min(space.size.width/CGFloat(max(1,labels.count)),36*scale)
                    let raw = desk.detailWeek ? CGFloat(slot) * (space.size.width-width)/CGFloat(max(1,labels.count-1)) : CGFloat(mark.0)*space.size.width/divisions
                    Text(mark.1).font(.weatherMono(10*scale))
                        .frame(width:width,alignment:.leading).lineLimit(1).minimumScaleFactor(0.6)
                        .position(x:min(raw+width/2,space.size.width-width/2),y:space.size.height/2)
                }
            }
            .frame(height:17*scale)
            .padding(.horizontal,10*scale)
            if let axis {
                MetricGraph(values:values,other:other,index:nearest,axis:axis,
                            precipitation:desk.dimension == .rain,scale:scale)
                    .padding(.horizontal,10*scale)
            } else {
                Text("UNAVAILABLE").font(.weatherMono(11*scale))
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
            }
            ForecastScrubber(position:Binding(get:{ nearest },set:{ value in
                if indices.indices.contains(value) { desk.select(indices[value],feedback:true) }
            }),count:indices.count,label:label)
            .frame(height:35*scale)
            .background {
                Capsule().fill(ink.opacity(0.09)).frame(height:7*scale)
                    .overlay {
                        HStack(spacing:0) {
                            ForEach(0...4,id:\.self) { n in
                                Circle().fill(ink.opacity(0.33)).frame(width:3*scale,height:3*scale)
                                if n < 4 { Spacer() }
                            }
                        }.padding(.horizontal,9*scale)
                    }
            }
        }
    }
}

private struct MetricGraph: View {
    let values: [Double?]
    let other: [Double?]
    let index: Int
    let axis: ForecastScale
    let precipitation: Bool
    let scale: CGFloat

    var body: some View {
        Canvas { context,size in
            let spacing = size.width / CGFloat(max(1,values.count-1))
            let inset = 5*scale
            let height = max(1,size.height-2*inset)
            let style = StrokeStyle(lineWidth:1.9*scale,lineCap:.round,lineJoin:.round)
            let ink = Color(weather:0x211F22)
            func level(_ value: Double) -> CGFloat { inset + height*(1-axis.fraction(value)) }
            func line(_ sequence: [Double?],color: Color,primary: Bool) {
                var path = Path()
                var connected = false
                var focus: CGPoint?
                for (n,value) in sequence.enumerated() {
                    guard let value, value.isFinite else { connected = false; continue }
                    let point = CGPoint(x:CGFloat(n)*spacing,y:level(value))
                    if connected { path.addLine(to:point) } else { path.move(to:point) }
                    if primary && precipitation {
                        let x = max(0,point.x-spacing*0.41)
                        let width = min(size.width-x,spacing*0.82)
                        let bar = CGRect(x:x,y:point.y,width:width,height:max(0,size.height-inset-point.y))
                        context.fill(Path(bar),with:.color(.cyan.opacity(0.56)))
                    }
                    if primary && n == index { focus = point }
                    connected = true
                }
                context.stroke(path,with:.color(color),style:style)
                if let point = focus {
                    let radius = 3.3*scale
                    let dot = CGRect(x:point.x-radius,y:point.y-radius,width:radius*2,height:radius*2)
                    context.fill(Path(ellipseIn:dot),with:.color(color))
                }
            }
            line(other,color:ink.opacity(0.25),primary:false)
            line(values,color:precipitation ? .blue : ink,primary:true)
        }
        .overlay(alignment:.trailing) {
            VStack(alignment:.leading,spacing:0) {
                ForEach(axis.ticks.indices,id:\.self) { n in
                    Text(String(format:"%.\(axis.decimals)f",axis.ticks[n]))
                        .font(.weatherMono(9.5*scale)).lineLimit(1).minimumScaleFactor(0.65)
                    if n < axis.ticks.count-1 { Spacer(minLength:0) }
                }
            }
            .frame(width:42*scale,alignment:.leading).offset(x:51*scale)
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
