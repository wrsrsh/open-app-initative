import SwiftUI

struct AirportDirectory:View {
    @EnvironmentObject var library:FlightLibrary
    var select:(Airport)->Void
    var beginSearch:()->Void
    @State private var query=""
    var body:some View {
        VStack(spacing:7){
            SearchToken(title:"City, airport or code",query:$query,identifier:"airport-search")
                .padding(.horizontal,15)
                .onChange(of:query) { _,value in
                    if !value.isEmpty { beginSearch() }
                }
            ScrollView {
                LazyVStack(alignment:.leading,spacing:9) {
                    if query.isEmpty && !library.preferences.favoriteAirports.isEmpty {
                        heading("Saved airports")
                        ForEach(library.preferences.favoriteAirports.compactMap{Airport.byCode[$0]}) { a in row(a) }
                    }
                    let found=Airport.matches(query).filter { !query.isEmpty || !library.preferences.favoriteAirports.contains($0.code) }
                    heading(query.isEmpty ? "Popular airports" : "Search results")
                    if found.isEmpty && !query.isEmpty { ContentUnavailableView.search(text:query).accessibilityIdentifier("airport.empty") }
                    ForEach(found) { a in row(a) }
                }.padding(.horizontal,18).padding(.bottom,44)
            }.scrollDismissesKeyboard(.immediately)
        }
    }
    func heading(_ name:String)->some View {
        Text(name).font(.headline).padding(.top,10)
    }
    @ViewBuilder func row(_ a: Airport) -> some View {
        let favorite = library.preferences.favoriteAirports.contains(a.code)
        HStack(spacing: 5) {
            Button { select(a) } label: { AirportRow(a: a) }
                .buttonStyle(.plain).accessibilityIdentifier("station-" + a.code)
                .accessibilityValue(favorite ? "Saved" : "Not saved")
                .contextMenu {
                    Button(favorite ? "Remove favorite" : "Add favorite", systemImage: favorite ? "star.slash" : "star") {
                        library.toggleFavorite(a)
                    }
                }
            Button { library.toggleFavorite(a) } label: {
                Image(systemName: favorite ? "star.fill" : "star")
                    .foregroundStyle(favorite ? Color.orange : Color.secondary)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel((favorite ? "Remove favorite " : "Save ") + a.code)
            .accessibilityIdentifier("station.favorite." + a.code)
        }
        Divider()
    }
}

struct AirportDetails: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    var airport: Airport
    var select: (Trip) -> Void
    var observation: StationReport?
    var onReading: ((StationReport?) -> Void)?
    @State private var inbound = false
    @State private var coverage = false
    private var saved: Bool { library.preferences.favoriteAirports.contains(airport.code) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    panorama
                    station
                    board
                    LocalWeather(airport: airport, saved: observation, onReading: onReading)
                        .padding(.horizontal, 17)
                }
                .padding(.bottom, 40)
            }
            .navigationTitle(airport.code)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }.accessibilityIdentifier("airport-close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saved ? "Remove from favorites" : "Save airport", systemImage: saved ? "star.fill" : "star") {
                        library.toggleFavorite(airport)
                    }
                    .foregroundStyle(saved ? Color.orange : Color.flightBlue)
                    .accessibilityIdentifier("favorite-airport")
                }
            }
            .sheet(isPresented: $coverage) { scope }
        }
    }

    private var panorama: some View {
        RouteMap(trips: [], style: library.preferences.atlas, date: library.now, focus: airport,
                 weather: [:], reset: 0, bottom: 0, airportTapped: { _ in }, planeTapped: { _ in })
            .frame(height: 162)
            .overlay(alignment: .bottomTrailing) {
                let local = airport.time(library.now, pattern: library.preferences.hour24 ? "EEE · HH:mm z" : "EEE · h:mm a z")
                Label(local, systemImage: "clock")
                    .font(.subheadline.weight(.medium)).monospacedDigit()
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(.regularMaterial, in: Capsule()).padding(10)
                    .accessibilityLabel("Local time, " + local)
                    .accessibilityIdentifier("airport.clock")
            }
    }

    private var station: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(airport.name).font(.title.bold()).lineLimit(2).minimumScaleFactor(0.72)
                .accessibilityIdentifier("airport.name")
            HStack {
                Text(airport.flag).accessibilityHidden(true)
                let country = Locale.current.localizedString(forRegionCode: airport.country) ?? airport.country
                Text(airport.city + ", " + country).lineLimit(2)
                Spacer()
                Text(airport.station).monospaced().fontWeight(.bold)
            }.font(.subheadline).foregroundStyle(.secondary)
        }.padding(.horizontal, 19)
    }

    private var board: some View {
        let events = FlightDay.board(for: airport, arrivals: inbound, trips: library.archive.trips, at: library.now)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Your itinerary").font(.headline)
                Spacer()
                Button { coverage = true } label: {
                    Label("Saved flights only", systemImage: "info.circle")
                        .font(.footnote.weight(.medium)).padding(.vertical, 6)
                }
                .accessibilityIdentifier("airport.scope")
            }
            Picker("Direction", selection: $inbound) {
                Text("Departures").tag(false)
                Text("Arrivals").tag(true)
            }.pickerStyle(.segmented)
            if events.isEmpty {
                Label(inbound ? "No saved arrivals" : "No saved departures", systemImage: "calendar")
                    .font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 16)
                    .accessibilityIdentifier("airport.no-flights")
            }
            ForEach(events) { t in
                eventRow(t)
                if t.id != events.last?.id { Divider() }
            }
            Text("Airport-wide traffic and delay information is unavailable.")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(15)
        .background(Color.flightBackground, in: .rect(cornerRadius: 17))
        .padding(.horizontal, 17)
    }

    private func eventRow(_ t: Trip) -> some View {
        let day = FlightDay(t, at: library.now)
        let stop = inbound ? day.arrival : day.departure
        let counterpart = inbound ? t.from : t.to
        let info = t.phase(at: library.now)
        let inactive = day.originalOnly
        let gates = FlightGateDraft(t)
        let detail = stop.change != 0 && !inactive ? stop.changeText : info.rawValue
        let color = inactive || stop.change > 0 ? Color.red : info.color
        let clock = stop.clock(hour24: library.preferences.hour24, original: inactive)
        let spoken = inactive ? stop.originalSpoken(hour24: library.preferences.hour24)
                              : stop.spoken(hour24: library.preferences.hour24)
        let belt = inbound && !inactive ? ", " + gates.label(.baggage, spoken: true) : ""
        let savedBy = t.isFriend ? " · " + t.friend : ""
        return Button { select(t) } label: {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    AirlineMark(flight: t.flight)
                    Text(t.flight + savedBy).font(.subheadline.weight(.medium))
                    Spacer()
                    Text(detail).font(.footnote.bold()).foregroundStyle(color)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text(counterpart.city).font(.headline).lineLimit(1).minimumScaleFactor(0.72)
                    Text(counterpart.code).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                    Spacer(minLength: 3)
                    Text(clock).font(.title3.bold()).monospacedDigit()
                        .foregroundStyle(color).strikethrough(inactive, color: .red)
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top) {
                        Text(airport.time(inactive ? stop.scheduled : stop.current, pattern: "EEE d MMM yyyy"))
                        Spacer()
                        if !inactive { gateLines(gates, alignment: .trailing).fixedSize() }
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(airport.time(inactive ? stop.scheduled : stop.current, pattern: "EEE d MMM yyyy"))
                        if !inactive { gateLines(gates, alignment: .leading) }
                    }
                }.font(.caption).foregroundStyle(.secondary)
            }
            .padding(.vertical, 4).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(t.flight)\(savedBy), \(inbound ? "from" : "to") \(counterpart.city), \(detail), \(spoken)\(belt)")
        .accessibilityIdentifier("airport.trip." + t.flight)
    }

    private func gateLines(_ gates: FlightGateDraft, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(gates.label(inbound ? .arrivalTerminal : .terminal) + " · " + gates.label(inbound ? .exitGate : .gate))
            if inbound { Text(gates.label(.baggage)) }
        }
    }

    private var scope: some View {
        NavigationStack {
            List {
                Section("Your itinerary") {
                    Text("Departures and arrivals at \(airport.code) come from your saved trips, including friends’ flights. All times here use the airport’s local time zone.")
                    LabeledContent("Time zone", value: airport.zone)
                }
                Section("Airport-wide conditions") {
                    Label("No traffic report", systemImage: "antenna.radiowaves.left.and.right.slash")
                        .font(.headline).accessibilityIdentifier("airport.no-report")
                    Text("There is no airport-wide data source for this board. Your itinerary and station weather cannot establish delays, cancellations or disruption causes for the whole airport.")
                }
            }
            .navigationTitle("About this board").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("Done") { coverage = false }.accessibilityIdentifier("airport.scope-close")
            } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct LocalWeather: View {
    @EnvironmentObject var library: FlightLibrary
    let airport: Airport
    var saved: StationReport?
    var onReading: ((StationReport?) -> Void)?
    @State private var restored = false
    @State private var report: StationReport?
    @State private var issue: String?
    @State private var loading = false
    @State private var showRaw = false
    @State private var scenario: ExampleWeather?
    @State private var examples = ObservationCache()
    @State private var requestID = UUID()
    private var mode: ExampleWeather? { library.testing ? (scenario ?? .reported) : scenario }
    private var suffix: String { "." + airport.code }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(airport.code + " weather").font(.headline)
                    if let date = report?.reading.date {
                        Text(airport.time(date, pattern: library.preferences.hour24 ? "MMM d · HH:mm z" : "MMM d · h:mm a z")).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let report {
                    Image(systemName: report.reading.icon).symbolRenderingMode(.multicolor).font(.title2)
                    Text(report.reading.temperature(metric: library.preferences.metric)).font(.title.bold())
                        .accessibilityIdentifier("weather.temp" + suffix)
                }
            }
            if loading { ProgressView() }
            if let issue {
                Text(issue).font(.footnote).foregroundStyle(.orange)
                    .accessibilityIdentifier("weather.error" + suffix)
            }
            if let report {
                if report.cached {
                    Label("Cached for up to 10 minutes", systemImage: "clock.arrow.circlepath")
                        .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("weather.cache" + suffix)
                }
                if let wind = report.reading.wspd {
                    LabeledContent("Wind", value: "\(wind.formatted()) knots").font(.subheadline)
                }
                DisclosureGroup("Airport observation", isExpanded: $showRaw) {
                    Text(report.reading.rawOb).font(.caption.monospaced()).textSelection(.enabled).padding(.top, 5)
                }.font(.subheadline)
            }
            if library.testing || library.preferences.sampleMode {
                Menu {
                    if !library.testing {
                        Button("Use current observations") { reset(nil) }
                    }
                    ForEach(ExampleWeather.allCases) { choice in
                        Button(choice.rawValue) { reset(choice) }
                    }
                } label: {
                    HStack {
                        Text(mode?.rawValue ?? "Station examples")
                        Image(systemName: "chevron.up.chevron.down").font(.caption)
                    }
                }.font(.subheadline).accessibilityIdentifier("weather.mode" + suffix)
            }
            Button(mode == nil ? (report == nil ? "Get current weather" : "Refresh observation") : "Check example",
                   systemImage: "arrow.clockwise") { request() }
                .disabled(loading).font(.subheadline.weight(.semibold)).accessibilityIdentifier("weather.fetch" + suffix)
            Text(mode == nil ? "US Aviation Weather Center · Station reports can be delayed." :
                 "Fictional observation. No live request is sent.").font(.caption).foregroundStyle(.secondary)
        }
        .padding(15).background(Color.flightBackground, in: RoundedRectangle(cornerRadius: 17))
        .onAppear(perform: restore)
        .onChange(of: airport.code) { _, _ in
            restored = false
            reset(nil, clearMap: false)
            restore()
        }
    }

    private func restore() {
        guard !restored else { return }
        restored = true
        let samples = library.testing || library.preferences.sampleMode
        guard let prior = saved?.replay(for: airport.station, at: library.now, allowExamples: samples),
              !library.testing || prior.synthetic else { return }
        if prior.synthetic { scenario = prior.reading.temp == nil ? .missing : .reported }
        report = prior
    }

    private func reset(_ choice: ExampleWeather?, clearMap: Bool = true) {
        requestID = UUID()
        scenario = choice
        report = nil
        issue = nil
        loading = false
        showRaw = false
        if clearMap { onReading?(nil) }
    }

    private func request() {
        let token = UUID()
        requestID = token
        loading = true
        issue = nil
        Task {
            do {
                let next: StationReport
                if let mode {
                    next = try mode.resolve(airport.station, at: library.now, cache: &examples)
                } else {
                    guard !library.testing else { throw FlightError.noWeather }
                    next = try await AirlineService.shared.weather(airport)
                }
                guard token == requestID else { return }
                report = next
                onReading?(next)
            } catch {
                guard token == requestID else { return }
                issue = error.localizedDescription
                report = nil
                onReading?(nil)
            }
            loading = false
        }
    }
}
struct WeatherPanel:View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library:FlightLibrary
    let airports:[Airport]
    @Binding var labels:[String:StationReport]
    var body:some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:13) {
                    Toggle("Show observations on route",isOn:$library.archive.settings.showClouds)
                        .padding(.bottom,5)
                    Text("Choose a station to load its report. Weather labels appear for airports on the current map.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    ForEach(airports) { a in
                        LocalWeather(airport: a, saved: labels[a.code], onReading: { value in
                            if value != nil { library.preferences.showClouds = true }
                            labels[a.code] = value
                        })
                    }
                }.padding(.horizontal,18)
            }
            .navigationTitle("Weather")
            .toolbar {ToolbarItem(placement:.confirmationAction){Button("Done"){dismiss()}}}
        }
    }
}
struct FlightSettings:View {
    @EnvironmentObject var library:FlightLibrary
    @Environment(\.dismiss) var dismiss
    @State private var delete=false
    @State private var clearSample=false
    @State private var alertInfo=""
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing:14) {
                        ProfileBadge(name:library.preferences.shortName,size:55)
                        TextField("Your name",text:$library.archive.settings.name)
                            .font(.headline).textInputAutocapitalization(.words).autocorrectionDisabled()
                            .submitLabel(.done).accessibilityIdentifier("profile.name")
                        if !library.preferences.name.isEmpty {
                            Button("Clear name", systemImage: "xmark.circle.fill") {
                                library.preferences.name = ""
                            }.buttonStyle(.plain).labelStyle(.iconOnly).foregroundStyle(.tertiary)
                                .accessibilityIdentifier("profile.clear-name")
                        }
                    }
                    LabeledContent("My flights",value:"\(library.own.count)")
                    LabeledContent("Friends’ flights",value:"\(library.friends.count)")
                }
                Section("Preferences") {
                    Picker("Appearance",selection:$library.archive.settings.theme) {
                        ForEach(["System","Light","Dark"],id:\.self){Text($0)}
                    }.accessibilityIdentifier("profile.appearance")
                    Picker("Map",selection:$library.archive.settings.atlas) {
                        ForEach(AtlasStyle.allCases,id:\.self){Text($0.rawValue).tag($0)}
                    }
                    Toggle("24-hour time",isOn:$library.archive.settings.hour24)
                    Toggle("Kilometers and Celsius",isOn:$library.archive.settings.metric)
                    Toggle("Show history in My Flights",isOn:$library.archive.settings.showHistory)
                }
                Section {
                    NavigationLink {
                        ReminderPreview()
                    } label: {
                        Label("Preview reminders", systemImage: "bell.badge")
                    }.accessibilityIdentifier("alerts.preview")
                    Picker("Friends’ flights", selection: Binding(get: {
                        library.preferences.friendDefault
                    }, set: { level in
                        library.setFriendReminders(level)
                    })) {
                        ForEach(["Off", "Arrival only", "Basics", "All"], id: \.self) { Text($0) }
                    }.accessibilityIdentifier("profile.friend-reminders")
                    Toggle("Flight reminders",isOn:$library.archive.settings.notifications)
                        .onChange(of:library.preferences.notifications){ _,_ in
                            Task{ await library.updateNotifications(); if let message=library.error {alertInfo=message;library.error=nil} }
                        }
                    if library.preferences.notifications {
                        Picker("Before departure",selection:$library.archive.settings.minutesBefore){
                            ForEach([15,30,60,90,120,180],id:\.self){Text(duration($0)).tag($0)}
                        }.onChange(of:library.preferences.minutesBefore){_,_ in Task{await library.updateNotifications()} }
                    }
                    if !alertInfo.isEmpty {Text(alertInfo).font(.footnote).foregroundStyle(.orange)}
                } header:{Text("Alerts")} footer:{
                    Text("Basics schedules reminders before departure and at arrival. All adds departure time. Changing Friends’ flights applies to all active friends and sets their default. Sample flights are excluded. Times follow the last saved schedule.")
                }
                Section {
                    SecureField("Aviationstack key",text:$library.providerKey).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .accessibilityIdentifier("service-key")
                    if !library.providerKey.isEmpty {Button("Forget key",role:.destructive){library.providerKey=""}}
                    Link("Provider documentation",destination:URL(string:"https://aviationstack.com/documentation")!)
                } header:{Text("Optional live data")} footer:{
                    Text("The key stays in memory while this app is open. Live search and refresh send the flight number and key directly to aviationstack. Requests count toward your plan. Route search and manual entry work without a key.")
                }
                Section("Library") {
                    if library.archive.trips.contains(where:{$0.source == .example}) {
                        Button("Remove examples",role:.destructive){clearSample=true}
                    } else {
                        Button("Try sample flights"){library.appendSamples();dismiss()}
                    }
                    NavigationLink {
                        FlightTransfer()
                    } label: {
                        Label("Import and export CSV", systemImage: "tablecells")
                    }.accessibilityIdentifier("archive.csv")
                    Button("Clear recent searches"){library.preferences.recent=[]}
                    if !library.preserved.isEmpty {
                        NavigationLink {
                            PreservedFlightArchives()
                        } label: {
                            LabeledContent("Preserved files", value: String(library.preserved.count))
                        }.accessibilityIdentifier("profile.preserved")
                    }
                    Button("Erase all flight data",role:.destructive){delete=true}
                        .accessibilityIdentifier("profile.erase")
                }
                Section {
                    NavigationLink("About OpenFlighty") {
                        List {
                            Text("An independent, on-device travel log. Airline and airport operational notices take precedence over cached itinerary estimates.")
                            Text("Globe uses bundled coastlines and airports. Close-up maps and other map styles use MapKit. Optional live features contact the service you choose. Your library is stored on this device.")
                            Link("Airport dataset by mwgg",destination:URL(string:"https://github.com/mwgg/Airports")!)
                            if let file=Bundle.main.url(forResource:"Airports-license",withExtension:"txt"),let text=try? String(contentsOf:file,encoding:.utf8) {
                                Text(text).font(.footnote)
                            }
                        }.navigationTitle("About")
                    }
                } footer:{Text("OpenFlighty 0.1 · Independent study")}
            }
            .navigationTitle("Profile")
            .toolbar{ToolbarItem(placement:.confirmationAction){Button("Done"){dismiss()}.accessibilityIdentifier("settings-done")}}
            .alert("Erase all flight data on this device?", isPresented: $delete) {
                Button("Cancel", role: .cancel) {}
                Button("Erase library", role: .destructive) { library.clear(examplesOnly: false); dismiss() }
            } message: {
                Text("Your flights, profile, reminders and all preserved recovery files will be removed. Files previously saved elsewhere remain unchanged.")
            }
            .confirmationDialog("Remove example itineraries?",isPresented:$clearSample){
                Button("Remove examples",role:.destructive){library.clear(examplesOnly:true)}
            }
        }
    }
}
