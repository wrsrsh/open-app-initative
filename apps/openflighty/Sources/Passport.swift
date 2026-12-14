import SwiftUI

private let ink=Color(red:0.085,green:0.01,blue:0.26)
private let indigo=Color(red:0.145,green:0.0,blue:0.45)

struct Passport:View {
    @EnvironmentObject var library:FlightLibrary
    @Environment(\.dismiss) var dismiss
    var onSelect:(Trip)->Void
    let onNavigate: (PassportDestination) -> Void
    @State private var nextDestination: PassportDestination?
    @State private var period="ALL TIME"
    @State private var detail=false
    @State private var sharing=false
    @State private var reports = false
    @State private var archive = PassportArchive(history: [])
    private var periods: [String] { archive.periods }
    private var active: [Trip] { archive.trips(in: period) }
    private var stats:TripSummary { TripSummary(trips:active) }
    private var summary: String {
        stats.passportSummary(period: period) { library.preferences.distance($0) }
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
                        Button { reports = true } label: {
                            Image(systemName: "chevron.down").font(.title2.bold())
                                .frame(width: 86, height: 42)
                        }
                        .accessibilityIdentifier("passport.overview")
                        .accessibilityLabel("Passport reports")
                        Button {detail=true} label:{
                            HStack {
                                Label("Flight statistics",systemImage:"chart.bar.fill")
                                Spacer();Image(systemName:"chevron.right")
                            }.font(.headline).padding().background(.white.opacity(0.1),in:.rect(cornerRadius:18))
                        }.buttonStyle(.plain).padding(.horizontal,21).padding(.top,4).accessibilityIdentifier("passport-stats")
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
        .fullScreenCover(isPresented: $reports, onDismiss: finishReports) {
            PassportReports(period: $period, archive: archive) { action in
                nextDestination = action
                reports = false
            }
        }
        .onChange(of: library.history, initial: true) { _, history in
            archive = PassportArchive(history: history)
        }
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
            if library.history.isEmpty { sharing = false; detail = false; reports = false }
        }
    }
    private func finishReports() {
        guard let destination = nextDestination else { return }
        nextDestination = nil
        if destination != .passport { onNavigate(destination) }
    }

    private var top:some View {
        HStack {
            Button {dismiss()} label:{ Image(systemName:"xmark").frame(width:43,height:43).background(.white.opacity(0.11),in:Circle()) }
                .accessibilityIdentifier("passport-close").accessibilityLabel("Close passport")
            Spacer()
            if active.isEmpty {
                Text("Flighty Passport").font(.headline)
            } else {
                Button { reports = true } label: {
                    HStack(spacing: 5) {
                        Text("Flighty Passport").font(.headline)
                        Image(systemName: "chevron.down").font(.caption.bold())
                    }.frame(minHeight: 43)
                }
                .accessibilityIdentifier("passport.reports").accessibilityHint("Opens the reports overview")
            }
            Spacer()
            if active.isEmpty { Color.clear.frame(width: 43, height: 43) }
            else {
                Button { sharing = true } label: {
                    Image(systemName: "square.and.arrow.up").frame(width:43,height:43).background(.white.opacity(0.11),in:Circle())
                }.accessibilityLabel("Share Passport").accessibilityIdentifier("passport.share")
            }
        }.padding(.horizontal,16).padding(.top,12).padding(.bottom,10)
    }
    private var periodBar:some View {
        PassportPeriodStrip(periods: periods, selection: $period, prefix: "period.", dark: true)
    }
    private var world:some View {
        let places = stats.countries
        return VStack(spacing: 6) {
            // A decorative strip must never dictate the width of the passport.
            Color.clear.frame(height:28).overlay {
                HStack(spacing: 8) {
                    ForEach(0..<26,id:\.self){ n in
                        if n%6==3 && !active.isEmpty {
                            Text(active[n%active.count].origin).font(.system(size: 10, weight: .semibold))
                        } else {Image(systemName:n%4==0 ? "globe.americas.fill" : "airplane").font(.system(size:9))}
                    }
                }
                .foregroundStyle(LinearGradient(colors:[.pink,.purple,.cyan],startPoint:.leading,endPoint:.trailing))
                .fixedSize()
            }.clipped().accessibilityHidden(true)
            WorldMap(routes: active).accessibilityIdentifier("passport.map")
                .aspectRatio(1.83, contentMode: .fit)
            if !places.isEmpty {
                HStack(spacing: places.count > 10 ? -6 : -2) {
                    ForEach(Array(places.prefix(13))) { airport in
                        Text(airport.flag).font(.system(size: 39)).fixedSize().frame(width: 25, height: 25)
                            .clipShape(Circle()).overlay(Circle().stroke(ink, lineWidth: 1.25))
                    }
                    if places.count > 13 {
                        Text("+\(places.count - 13)").font(.caption.bold()).padding(.horizontal, 5)
                            .frame(minHeight: 26).background(.indigo, in: Capsule())
                    }
                }
                .padding(.top, 5).padding(.bottom, 14)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Countries and territories")
                .accessibilityValue(String(places.count))
                .accessibilityIdentifier("passport.flags")
            }
        }.frame(maxWidth:.infinity).padding(.vertical,9)
        .background(LinearGradient(colors:[indigo,ink.opacity(0.32)],startPoint:.top,endPoint:.bottom),in:.rect(cornerRadius:30))
        .padding(.top,9).clipped()
    }
    private var passport:some View {
        VStack(alignment:.leading,spacing:20) {
            Divider().overlay(.white.opacity(0.12)).accessibilityHidden(true)
            HStack {
                VStack(alignment:.leading,spacing:4){
                    Text(period == "ALL TIME" ? "MY FLIGHTY PASSPORT" : period + " FLIGHTY PASSPORT")
                        .font(.system(size: 18, weight: .medium)).tracking(0.45)
                        .lineLimit(2).minimumScaleFactor(0.75).accessibilityIdentifier("passport.caption")
                    Label("PASSPORT · PASS · PASAPORTE",systemImage:"person.text.rectangle").font(.caption2.bold()).opacity(0.65)
                }
                Spacer()
                Image(systemName: "airplane").font(.headline).rotationEffect(.degrees(-38))
                    .foregroundStyle(ink.opacity(0.28)).frame(width: 33, height: 33)
                    .background(LinearGradient(colors: [.cyan, .white, .pink.opacity(0.86), .mint, .white],
                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                in: .rect(cornerRadius: 7))
                    .accessibilityHidden(true)
            }
            HStack(alignment:.top,spacing:12){
                VStack(alignment:.leading,spacing:20) {
                    score("FLIGHTS","\(active.count)")
                    score("FLIGHT TIME",stats.compactDuration,size:26)
                }.frame(maxWidth:.infinity,alignment:.leading)
                VStack(alignment:.leading,spacing:20) {
                    score("FLIGHT DISTANCE",library.preferences.distance(stats.miles),size:32)
                    HStack(spacing:20) {
                        score("AIRPORTS","\(stats.airports.count)",size:26)
                        score("AIRLINES","\(stats.carriers)",size:26)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            PassportSignature(period: period, trips: active, miles: stats.miles, minutes: stats.minutes)
                .padding(.top, 3)
            if active.contains(where:{$0.source == .example}) {
                Text("Includes sample flights · " + duration(stats.minutes)).font(.caption).opacity(0.7)
            }
        }.padding(.horizontal,21)
    }
    func score(_ title:String,_ value:String,size:CGFloat=37)->some View {
        VStack(alignment:.leading,spacing:4){
            Text(title).font(.caption2.weight(.semibold)).opacity(0.72)
            Text(value).font(.system(size:size,weight:.semibold,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
        }.accessibilityElement(children: .combine)
        .accessibilityIdentifier("passport.score." + title)
    }
}

/// The signature contains aggregate data and airport codes only. Seat,
/// booking, traveler and aircraft registration fields never enter the image.
private struct PassportSignature: View {
    let period: String
    let trips: [Trip]
    let miles: Int
    let minutes: Int

    var body: some View {
        let cities = trips.prefix(5).map(\.origin).joined(separator: "<<")
        let token = period.replacingOccurrences(of: " ", with: "<")
        let line1 = token + "<<OPENFLIGHTY<<" + cities
        let line2 = "\(trips.count)<<\(miles)MI<<\(minutes)MIN<<" + cities
        VStack(spacing: 1) {
            Canvas { canvas, size in
                let colors: [Color] = [.mint, .cyan, .purple, .pink, .cyan, .mint]
                let spectrum = Gradient(colors: colors)
                for n in 0..<8 {
                    let offset = CGFloat(n)
                    let edge = 12 + offset * 2
                    let y = 4 + offset * 0.8
                    var band = Path()
                    band.move(to: .init(x: edge - 9, y: 1))
                    band.addLine(to: .init(x: edge, y: size.height / 2))
                    band.addLine(to: .init(x: edge - 9, y: size.height - 1))
                    band.move(to: .init(x: edge + 7, y: y))
                    band.addLine(to: .init(x: size.width - edge - 7, y: y))
                    band.move(to: .init(x: size.width - edge + 9, y: 1))
                    band.addLine(to: .init(x: size.width - edge, y: size.height / 2))
                    band.addLine(to: .init(x: size.width - edge + 9, y: size.height - 1))
                    canvas.stroke(band, with: .linearGradient(spectrum, startPoint: .zero,
                                  endPoint: CGPoint(x: size.width, y: 0)), lineWidth: 0.36)
                }
            }
            .opacity(0.73).frame(height: 17).padding(.horizontal, -12)
            Text(verbatim: line1 + "\n" + line2)
                .font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(0.95)
                .lineLimit(2).minimumScaleFactor(0.69).multilineTextAlignment(.center)
                .foregroundStyle(LinearGradient(colors: [.white.opacity(0.68), .mint.opacity(0.78), .white.opacity(0.68)],
                                                startPoint: .leading, endPoint: .trailing))
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }
}

private struct WorldMap:View {
    let routes:[Trip]
    var body:some View {
        let density = FlightDensity(routes)
        Canvas { context,size in
            func point(_ p: WorldPoint) -> CGPoint {
                CGPoint(x: (180 + p.lon) / 360 * size.width, y: (84 - p.lat) / 150 * size.height)
            }
            let land = Gradient(colors: [Color(red: 0.44, green: 0, blue: 0.99),
                                         Color(red: 0.28, green: 0.02, blue: 0.94)])
            for ring in WorldOutline.rings {
                guard let start = ring.first else { continue }
                var path = Path()
                path.move(to: point(start))
                for p in ring.dropFirst() { path.addLine(to: point(p)) }
                path.closeSubpath()
                context.fill(path, with: .linearGradient(land, startPoint: .zero, endPoint: .init(x: 0, y: size.height)))
            }
            for t in density.routes {
                var path = Path()
                for segment in t.arc.flatSegments() {
                    guard let start = segment.first else { continue }
                    path.move(to: point(start))
                    for p in segment.dropFirst() { path.addLine(to: point(p)) }
                }
                context.stroke(path, with: .color(.white.opacity(0.16)), lineWidth: 2.5)
                context.stroke(path, with: .color(.white.opacity(0.9)), lineWidth: 0.95)
            }
            let visited = Set(density.routes.flatMap { [$0.from, $0.to] })
            for a in visited {
                let p = point(WorldPoint(a))
                let marker = Path(ellipseIn: CGRect(x: p.x - 2.3, y: p.y - 2.3, width: 4.6, height: 4.6))
                let glow = Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8))
                context.fill(glow, with: .color(.orange.opacity(0.23)))
                context.fill(marker, with: .color(.orange))
                context.stroke(marker, with: .color(.white.opacity(0.96)), lineWidth: 0.85)
            }
        }
        .clipped().accessibilityLabel("Completed routes")
        .accessibilityValue("\(routes.count) flights, \(density.routes.count) routes shown")
        if density.omitted > 0 {
            Text("Showing the \(density.routes.count) most traveled routes of \(density.frequencies.count).")
                .font(.caption).foregroundStyle(.white.opacity(0.78))
        }
    }
}

struct TravelGraphs:View {
    @EnvironmentObject var library:FlightLibrary
    @Environment(\.dismiss) var dismiss
    let stats:TripSummary
    @State private var mode = FlightReportStatistics.Rank.airline
    @State private var series = FlightReportStatistics.Group.month
    @State private var secondary = FlightReportStatistics.Rank.cabin
    private var report: FlightReportStatistics { FlightReportStatistics(trips: stats.trips) }
    private var ranked: [(String,Int)] { report.ranked(mode) }
    private var details: [FlightReportStatistics.Rank] {
        [.cabin, .seat, .registration].filter { !report.ranked($0).isEmpty }
    }
    var body:some View {
        NavigationStack {
            List {
                Section {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(stats.trips.count == 1 ? "1 flight" : "\(stats.trips.count) flights")
                                .font(.largeTitle.weight(.bold)).monospacedDigit()
                            Text("\(stats.airports.count) airports  ·  \(stats.carriers) airlines")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        ShareLink(item: report.trendSummary(series)) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }.buttonStyle(.bordered).controlSize(.small)
                    }.listRowSeparator(.hidden)
                    Picker("Group",selection:$series) {
                        ForEach(FlightReportStatistics.Group.allCases) { item in Text(item.rawValue).tag(item) }
                    }.pickerStyle(.segmented)
                    FlightTrendChart(report: report, series: series).listRowSeparator(.hidden)
                }
                Section("Flight distance") {
                    FlightDistances(stats: stats)
                    LabeledContent("Flight time",value:duration(stats.minutes))
                    LabeledContent("Late arrivals",value:"\(stats.trips.filter{$0.arrivalDelay>0}.count)")
                    LabeledContent("Arrival delay total",value:duration(report.late))
                    LabeledContent("Arrived early", value: duration(report.early))
                }
                Section {
                    Picker("Most flown",selection:$mode){
                        Text("Airline").tag(FlightReportStatistics.Rank.airline)
                        Text("Route").tag(FlightReportStatistics.Rank.route)
                        Text("Aircraft").tag(FlightReportStatistics.Rank.aircraft)
                    }.pickerStyle(.segmented)
                    if ranked.isEmpty { Text("No aircraft information saved.").foregroundStyle(.secondary) }
                    ForEach(ranked,id:\.0){ label,count in
                        VStack(spacing:6) {
                            LabeledContent(label,value:"\(count)")
                            ProgressView(value:Double(count),total:Double(max(1,stats.trips.count))).tint(.purple)
                        }
                    }
                } header:{Text("Most flown")}
                if !details.isEmpty {
                    Section {
                        Picker("Detail", selection: Binding(get: {
                            details.contains(secondary) ? secondary : details.first ?? .cabin
                        }, set: { secondary = $0 })) {
                            ForEach(details) { field in Text(field.rawValue).tag(field) }
                        }.pickerStyle(.segmented)
                        let active = details.contains(secondary) ? secondary : details.first ?? .cabin
                        ForEach(report.ranked(active), id: \.0) { value, count in
                            HStack {
                                Text(value)
                                Spacer()
                                Text("\(count)").monospacedDigit()
                                Text((Double(count) / Double(max(1, stats.trips.count))).formatted(.percent.precision(.fractionLength(0))))
                                    .foregroundStyle(.secondary).frame(width: 60, alignment: .trailing)
                            }
                        }
                    } header: { Text("Cabin and aircraft details") }
                      footer: { Text("Only recorded values appear here. Percentages use all flights in the selected period.") }
                }
            }.navigationTitle("Flights").navigationBarTitleDisplayMode(.inline)
                .toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){dismiss()}}}
        }.preferredColorScheme(.dark)
    }
}
