import SwiftUI

private let ink=Color(red:0.085,green:0.01,blue:0.26)
private let indigo=Color(red:0.145,green:0.0,blue:0.45)

struct Passport:View {
    @EnvironmentObject var library:FlightLibrary
    @Environment(\.dismiss) var dismiss
    var onSelect:(Trip)->Void
    @State private var period="ALL TIME"
    @State private var detail=false
    @State private var sharing=false
    private var periods:[String] {
        var seen=Set<String>()
        let years=library.history.map{$0.from.time($0.departure,pattern:"yyyy")}.filter{seen.insert($0).inserted}
        let months=library.history.map{$0.from.time($0.departure,pattern:"MMM yy").uppercased()}.filter{seen.insert($0).inserted}
        return ["ALL TIME"]+years+months
    }
    private var active:[Trip] {
        library.history.filter { t in
            period=="ALL TIME" || t.from.time(t.departure,pattern:"yyyy")==period ||
            t.from.time(t.departure,pattern:"MMM yy").uppercased()==period
        }
    }
    private var stats:TripSummary { TripSummary(trips:active) }
    private var summary:String {
        "My Flighty Passport · \(period)\n\(active.count) flights · \(library.preferences.distance(stats.miles)) · \(duration(stats.minutes))\n\(stats.airports.count) airports in \(stats.countries.count) countries and territories" +
        (active.contains(where:{$0.source == .example}) ? "\nIncludes example flights." : "")
    }
    var body:some View {
        VStack(spacing:0) {
            top
            periodBar
            ScrollView {
                VStack(spacing:0) {
                    if active.isEmpty {
                        ContentUnavailableView("No completed flights",systemImage:"airplane.circle",description:Text("Your personal travel history appears here after landing."))
                            .padding(.vertical,120).accessibilityIdentifier("passport.empty")
                    } else {
                        world
                        passport
                        Button {detail=true} label:{
                            HStack {
                                Label("Flight statistics",systemImage:"chart.bar.fill")
                                Spacer();Image(systemName:"chevron.right")
                            }.font(.headline).padding().background(.white.opacity(0.1),in:.rect(cornerRadius:18))
                        }.buttonStyle(.plain).padding(.horizontal,21).padding(.top,24).accessibilityIdentifier("passport-stats")
                        HStack {
                            Text("Flights").font(.title2.bold());Spacer()
                        }.padding(.horizontal,24).padding(.top,30)
                        ForEach(active){ t in
                            Button {onSelect(t)} label:{
                                HStack {
                                    VStack(alignment:.leading,spacing:5) {
                                        Text(t.compact).font(.headline)
                                        Text(t.flight+"  ·  "+t.from.time(t.departure,pattern:"d MMM yyyy")).font(.footnote).opacity(0.72)
                                    }
                                    Spacer();Text(library.preferences.distance(t.miles))
                                    Image(systemName:"chevron.right").font(.caption)
                                }.padding(.horizontal,24).padding(.vertical,13)
                            }.buttonStyle(.plain)
                        }
                    }
                }.padding(.bottom,36)
            }.scrollIndicators(.hidden)
        }
        .foregroundStyle(.white)
        .background(LinearGradient(colors:[ink,indigo,ink],startPoint:.top,endPoint:.bottom).ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(isPresented:$detail){TravelGraphs(stats:stats)}
        .sheet(isPresented: $sharing) {
            PassportExport(summary: summary) {
                VStack(spacing: 0) {
                    world
                    passport
                }
                .padding(.vertical, 18).frame(maxWidth: .infinity)
                .foregroundStyle(.white)
                .background(LinearGradient(colors: [ink, indigo, ink], startPoint: .top, endPoint: .bottom))
            }
        }
        .onChange(of: periods) { _, options in
            if !options.contains(period) { period = "ALL TIME" }
            if library.history.isEmpty { sharing = false; detail = false }
        }
    }
    private var top:some View {
        HStack {
            Button {dismiss()} label:{ Image(systemName:"xmark").frame(width:43,height:43).background(.white.opacity(0.11),in:Circle()) }
                .accessibilityIdentifier("passport-close").accessibilityLabel("Close passport")
            Spacer();Text("Flighty Passport").font(.headline);Spacer()
            if active.isEmpty { Color.clear.frame(width: 43, height: 43) }
            else {
                Button { sharing = true } label: {
                    Image(systemName: "square.and.arrow.up").frame(width:43,height:43).background(.white.opacity(0.11),in:Circle())
                }.accessibilityLabel("Share Passport").accessibilityIdentifier("passport.share")
            }
        }.padding(.horizontal,16).padding(.top,12).padding(.bottom,10)
    }
    private var periodBar:some View {
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:4) {
                ForEach(periods,id:\.self){ label in
                    Button { withAnimation(.snappy){period=label} } label: {
                        Text(label).font(.system(size:13,weight:.bold,design:.rounded))
                            .padding(.vertical,10).padding(.horizontal,11)
                            .foregroundStyle(.white.opacity(period==label ? 1 : 0.55))
                            .background(.white.opacity(period==label ? 0.13 : 0),in:.rect(cornerRadius:11))
                    }.accessibilityIdentifier("period." + label).accessibilityAddTraits(period == label ? .isSelected : [])
                }
            }.padding(.horizontal,14)
        }
    }
    private var world:some View {
        VStack(spacing:9) {
            // A decorative strip must never dictate the width of the passport.
            Color.clear.frame(height:28).overlay {
                HStack(spacing:10){
                    ForEach(0..<26,id:\.self){ n in
                        if n%6==3 && !active.isEmpty {
                            Text(active[n%active.count].origin).font(.caption.weight(.bold))
                        } else {Image(systemName:n%4==0 ? "globe.americas.fill" : "airplane").font(.system(size:11))}
                    }
                }
                .foregroundStyle(LinearGradient(colors:[.pink,.purple,.cyan],startPoint:.leading,endPoint:.trailing))
                .fixedSize()
            }.clipped().accessibilityHidden(true)
            WorldMap(routes:active).accessibilityIdentifier("passport.map").aspectRatio(1.92,contentMode:.fit).padding(.horizontal,10)
            if !stats.countries.isEmpty {
                HStack(spacing:-3) {
                    ForEach(Array(stats.countries.prefix(13))){ a in
                        Text(a.flag).font(.system(size:28)).frame(width:24,height:24)
                            .clipShape(Circle()).overlay(Circle().stroke(ink,lineWidth:1.5))
                    }
                }.padding(.vertical,15)
            }
        }.frame(maxWidth:.infinity).padding(.vertical,9)
        .background(LinearGradient(colors:[indigo,ink.opacity(0.32)],startPoint:.top,endPoint:.bottom),in:.rect(cornerRadius:30))
        .padding(.top,9).clipped()
    }
    private var passport:some View {
        VStack(alignment:.leading,spacing:20) {
            Divider().overlay(.white.opacity(0.12))
            HStack {
                VStack(alignment:.leading,spacing:4){
                    Text(period == "ALL TIME" ? "MY FLIGHTY PASSPORT" : period + " FLIGHTY PASSPORT").font(.system(size:19,weight:.medium,design:.rounded))
                    Label("PASSPORT · PASS · PASAPORTE",systemImage:"person.text.rectangle").font(.caption2.bold()).opacity(0.65)
                }
                Spacer()
                Image(systemName:"airplane").font(.title3).rotationEffect(.degrees(-38)).frame(width:37,height:37)
                    .background(LinearGradient(colors:[.mint,.orange,.purple,.white],startPoint:.topLeading,endPoint:.bottomTrailing),in:.rect(cornerRadius:9))
            }
            HStack(alignment:.top,spacing:12){
                VStack(alignment:.leading,spacing:20) {
                    score("FLIGHTS","\(active.count)")
                    score("FLIGHT TIME",duration(stats.minutes),size:26)
                }.frame(maxWidth:.infinity,alignment:.leading)
                VStack(alignment:.leading,spacing:20) {
                    score("FLIGHT DISTANCE",library.preferences.distance(stats.miles),size:32)
                    HStack(spacing:20) {
                        score("AIRPORTS","\(stats.airports.count)",size:26)
                        score("AIRLINES","\(stats.carriers)",size:26)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            Rectangle().fill(LinearGradient(colors:[.purple,.cyan,.purple],startPoint:.leading,endPoint:.trailing))
                .frame(height:2).opacity(0.46)
            let signature=active.prefix(7).map(\.origin).joined(separator:"<<")
            Text("\(period.replacingOccurrences(of:" ",with:"<"))<<OPENFLIGHTY<<<<\(signature)\n\(active.count)<<\(stats.miles)<<<\(stats.minutes)<<<\(signature)")
                .font(.system(size:10,design:.monospaced)).tracking(1).foregroundStyle(.white.opacity(0.6)).lineLimit(2).minimumScaleFactor(0.70)
            if active.contains(where:{$0.source == .example}) {
                Text("Includes sample flights").font(.caption).opacity(0.7)
            }
        }.padding(.horizontal,21)
    }
    func score(_ title:String,_ value:String,size:CGFloat=37)->some View {
        VStack(alignment:.leading,spacing:4){
            Text(title).font(.system(size:11,weight:.semibold)).opacity(0.63)
            Text(value).font(.system(size:size,weight:.semibold,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
        }
    }
}

private struct WorldMap:View {
    let routes:[Trip]
    static let rings:[[[Double]]] = {
        guard let url=Bundle.main.url(forResource:"Coasts",withExtension:"json"),let data=try? Data(contentsOf:url) else {return []}
        return (try? JSONDecoder().decode([[[Double]]].self,from:data)) ?? []
    }()
    var body:some View {
        Canvas { context,size in
            func point(_ lon:Double,_ lat:Double)->CGPoint {
                .init(x:(180+lon)/360*size.width,y:(84-lat)/150*size.height)
            }
            for ring in Self.rings {
                var path=Path()
                for (index,xy) in ring.enumerated() {
                    let pt=point(xy[0],xy[1])
                    if index==0 {path.move(to:pt)} else {path.addLine(to:pt)}
                }
                path.closeSubpath()
                context.fill(path,with:.linearGradient(.init(colors:[Color(red:0.47,green:0,blue:1),.indigo]),startPoint:.zero,endPoint:.init(x:0,y:size.height)))
            }
            for t in routes.prefix(250) {
                var path=Path()
                var previous:CGPoint?
                for k in 0...40 {
                    let c=t.waypoint(Double(k)/40)
                    let p=point(c.longitude,c.latitude)
                    if let previous,abs(p.x-previous.x)<size.width/2 {path.addLine(to:p)}
                    else {path.move(to:p)}
                    previous=p
                }
                context.stroke(path,with:.color(.white.opacity(0.68)),lineWidth:1)
                for a in [t.from,t.to] {
                    let p=point(a.lon,a.lat)
                    context.fill(Path(ellipseIn:.init(x:p.x-2,y:p.y-2,width:4,height:4)),with:.color(.yellow))
                }
            }
        }.clipped().accessibilityLabel("Completed routes").accessibilityValue("\(routes.count) flights")
    }
}

struct TravelGraphs:View {
    @EnvironmentObject var library:FlightLibrary
    @Environment(\.dismiss) var dismiss
    let stats:TripSummary
    @State private var mode=0
    @State private var series=0
    var chronological: [(String, Int)] {
        let rows = stats.ranked(by: { $0.from.time($0.departure, pattern: ["yyyy-MM","EEE","yyyy"][series]) })
        if series != 1 { return rows.sorted { $0.0 < $1.0 } }
        let weekdays = ["Mon","Tue","Wed","Thu","Fri","Sat","Sun"]
        let counts = Dictionary(uniqueKeysWithValues: rows)
        return weekdays.map { ($0, counts[$0, default: 0]) }
    }
    var ranked:[(String,Int)] {
        switch mode {
        case 1:stats.ranked(by:{$0.compact})
        case 2:stats.ranked(by:{$0.aircraft})
        default:stats.ranked(by:{$0.airline})
        }
    }
    var body:some View {
        NavigationStack {
            List {
                Section {
                    Text("\(stats.trips.count) flights").font(.title.bold())
                    Picker("Group",selection:$series) {
                        Text("Month").tag(0);Text("Weekday").tag(1);Text("Year").tag(2)
                    }.pickerStyle(.segmented)
                    let rows = chronological
                    let high = max(1, rows.map(\.1).max() ?? 1)
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack(alignment:.bottom,spacing:12) {
                            ForEach(rows,id:\.0) { label,count in
                                VStack(spacing:5){
                                    Text("\(count)").font(.caption.bold())
                                    RoundedRectangle(cornerRadius:5).fill(.purple.gradient)
                                        .frame(width:32,height:max(3,106*CGFloat(count)/CGFloat(high)))
                                    Text(label).font(.caption2).foregroundStyle(.secondary)
                                }
                            }
                        }.frame(minHeight:150,alignment:.bottom)
                    }
                }
                Section("Flight distance") {
                    Text(library.preferences.distance(stats.miles)).font(.title.bold())
                    LabeledContent("Flight time",value:duration(stats.minutes))
                    LabeledContent("Late arrivals",value:"\(stats.trips.filter{$0.arrivalDelay>0}.count)")
                    LabeledContent("Arrival delay total",value:duration(stats.lateMinutes))
                }
                Section {
                    Picker("Most flown",selection:$mode){
                        Text("Airline").tag(0);Text("Route").tag(1);Text("Aircraft").tag(2)
                    }.pickerStyle(.segmented)
                    if ranked.isEmpty { Text("No aircraft information saved.").foregroundStyle(.secondary) }
                    ForEach(ranked,id:\.0){ label,count in
                        VStack(spacing:6) {
                            LabeledContent(label,value:"\(count)")
                            ProgressView(value:Double(count),total:Double(max(1,stats.trips.count))).tint(.purple)
                        }
                    }
                } header:{Text("Most flown")}
            }.navigationTitle("Flights")
                .toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){dismiss()}}}
        }
    }
}
