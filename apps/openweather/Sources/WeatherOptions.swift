import SwiftUI

struct WeatherOptions: View {
    let desk: ForecastDesk
    @State private var showUnits = false
    @State private var sources = false
    private var divider: some View { Rectangle().fill(.white.opacity(0.23)).frame(height:1) }

    var body: some View {
        VStack(spacing:0) {
            HStack {
                Button { desk.pane = .upgrade } label: {
                    Image(systemName:"sparkles").foregroundStyle(.yellow).frame(width:42,height:42)
                }.accessibilityLabel("Demo plans").accessibilityIdentifier("options-plans")
                Spacer()
                Text("OPENWEATHER").font(.narrow(21))
                Spacer()
                Button { desk.pane = nil } label: { Image(systemName:"xmark").frame(width:42,height:42) }
                    .accessibilityLabel("Close options").accessibilityIdentifier("options-close")
            }
            .padding(.horizontal,12).padding(.top,4)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:20).onEnded { drag in
                if drag.translation.height > 38 && drag.translation.height > abs(drag.translation.width) {
                    desk.pane = nil
                }
            })
            divider.padding(.horizontal,16)
            ScrollView {
                VStack(spacing:0) {
                    Text("SKINS").font(.weatherMono(11)).tracking(1.0).padding(.top,6).padding(.bottom,19)
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:7),count:4),spacing:20) {
                        ForEach(WeatherSkin.allCases) { skin in
                            Button { desk.pane = .skin(skin) } label: {
                                VStack(spacing:2) {
                                    FacetedBadge(skin:skin).frame(width:60,height:60)
                                        .overlay {
                                            if skin == desk.atlas.skin {
                                                Gem().stroke(.white,lineWidth:1).padding(-5)
                                            }
                                        }
                                        .padding(.vertical,5)
                                    Text(skin.rawValue.uppercased()).font(.weatherMono(11.5,bold:true)).tracking(0.45)
                                    Text(skin.label.uppercased()).font(.weatherMono(10.5)).tracking(0.55).foregroundStyle(.secondary)
                                }
                                .lineLimit(1).minimumScaleFactor(0.63)
                                .frame(maxWidth:.infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(skin.rawValue)
                            .accessibilityValue(skin.label)
                            .accessibilityAddTraits(desk.atlas.skin == skin ? .isSelected : [])
                            .accessibilityIdentifier("skin-"+skin.rawValue)
                        }
                    }
                    .padding(.horizontal,5).padding(.bottom,40)
                    divider
                    row("Location","location.fill",.blue,value:desk.place.name.uppercased()) { desk.pane = .places }
                    row("Units","ruler.fill",.orange,value:unitLine) { showUnits = true }
                    row("Source","antenna.radiowaves.left.and.right",.yellow,value:desk.sample ? "EXAMPLE" : "OPEN-METEO") { sources = true }
                    toggle("Example alerts","exclamationmark.circle.fill",.red,value:Binding(get:{desk.atlas.alertExamples},set:{ show in
                        desk.change { $0.alertExamples = show; $0.dismissed = false }
                    }))
                    toggle("Haptics","waveform",.blue,value:flag(\.effects))
                    toggle("Reduce motion","figure.walk",.mint,value:flag(\.reduced))
                    toggle("Offline mode","cloud.slash",.gray,value:Binding(get:{ desk.atlas.examplesOnly },set:{ value in
                        desk.change { $0.examplesOnly = value }
                        desk.requestRefresh()
                    }))
                    row("Compare plans","sparkles",.yellow,value:"DEMO") { desk.pane = .upgrade }
                    if desk.sample {
                        Button {
                            desk.change { $0.alertExamples = true; $0.dismissed = false; $0.period = .hours }
                            desk.choose(.seattle)
                            desk.select(desk.reference+5)
                        } label: {
                            Label("Show a dated alert example",systemImage:"exclamationmark.triangle")
                                .font(.subheadline.weight(.medium)).foregroundStyle(.orange)
                                .frame(maxWidth:.infinity,minHeight:55)
                        }.accessibilityIdentifier("demo-alert")
                    }
                    Text("Forecasts are provided by Open-Meteo. Local examples use fixed dates. Alerts and plans are demonstrations.")
                        .font(.caption).foregroundStyle(.secondary)
                        .padding(.vertical,19)
                }.padding(.horizontal,15)
            }.scrollIndicators(.hidden)
        }
        .foregroundStyle(.white)
        .background(.black)
        .clipShape(.rect(topLeadingRadius:15,topTrailingRadius:15))
        .padding(.top,10)
        .background(alignment:.top) {
            RoundedRectangle(cornerRadius:13).fill(Color(white:0.88)).frame(height:42)
                .padding(.horizontal,17)
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Color.black.ignoresSafeArea())
        .sheet(isPresented:$showUnits) { UnitsPanel(desk:desk) }
        .sheet(isPresented:$sources) { SourcePanel(desk:desk) }
    }

    private var unitLine: String {
        let u = desk.atlas.units
        return "\(u.degree) · \(u.speed.rawValue.uppercased()) · \(u.distanceUnit)"
    }

    private func flag(_ path: WritableKeyPath<WeatherAtlas,Bool>) -> Binding<Bool> {
        Binding(get:{desk.atlas[keyPath:path]},set:{ target in desk.change { $0[keyPath:path] = target } })
    }

    private func row(_ title: String,_ icon: String,_ color: Color,value: String,action: @escaping () -> Void) -> some View {
        VStack(spacing:0) {
            Button(action:action) {
                HStack(spacing:12) {
                    Image(systemName:icon).font(.system(size:18,weight:.bold))
                        .foregroundStyle(color).frame(width:24)
                    Text(title.uppercased()).font(.weatherMono(12,bold:true))
                    Spacer()
                    Text(value).font(.weatherMono(12)).foregroundStyle(.secondary).lineLimit(1)
                }.frame(height:56).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("options-"+title)
            divider
        }
    }

    private func toggle(_ name: String,_ icon: String,_ color: Color,value: Binding<Bool>) -> some View {
        VStack(spacing:0) {
            Toggle(isOn:value) {
                HStack(spacing:12) {
                    Image(systemName:icon).font(.system(size:18,weight:.bold))
                        .foregroundStyle(color).frame(width:24)
                    Text(name.uppercased()).font(.weatherMono(12,bold:true))
                }
            }
            .tint(Color(white:0.76)).frame(height:56)
            .accessibilityIdentifier("options-"+name)
            divider
        }
    }
}

private struct UnitsPanel: View {
    let desk: ForecastDesk
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("Temperature") {
                    Picker("Temperature",selection:setting(\.fahrenheit)) {
                        Text("Celsius").tag(false); Text("Fahrenheit").tag(true)
                    }.pickerStyle(.segmented)
                }
                Section("Wind") {
                    Picker("Wind",selection:setting(\.speed)) {
                        ForEach(SpeedUnit.allCases,id:\.self) { unit in Text(unit.rawValue).tag(unit) }
                    }.pickerStyle(.segmented)
                }
                Section("Distance & precipitation") {
                    Picker("Distances",selection:setting(\.imperial)) {
                        Text("km · mm").tag(false); Text("mi · in").tag(true)
                    }.pickerStyle(.segmented)
                }
            }
            .navigationTitle("Units").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() }.accessibilityIdentifier("units-done") }
        }
        .presentationDetents([.medium,.large])
    }

    private func setting<T>(_ path: WritableKeyPath<WeatherUnits,T>) -> Binding<T> {
        Binding(get:{desk.atlas.units[keyPath:path]},set:{ next in desk.change { $0.units[keyPath:path] = next } })
    }
}

private struct SourcePanel: View {
    let desk: ForecastDesk
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section(desk.place.name) {
                    Text(desk.sourceNote).font(.weatherMono(13,bold:true))
                    if desk.sample {
                        Text("This saved illustration uses a fixed forecast for October 26, 2026. Search a city to request weather data.")
                    } else {
                        Text("The current hour is a model forecast. Saved forecasts carry a timestamp, and stale data is marked.")
                        if let error = desk.failure { Text(error).foregroundStyle(.orange) }
                        Button("Refresh forecast") { dismiss(); desk.requestRefresh() }
                    }
                }
                Section("Providers") {
                    Link("Forecast data by Open-Meteo",destination:URL(string:"https://open-meteo.com/en/docs")!)
                    Link("Air quality by CAMS ENSEMBLE via Open-Meteo",destination:URL(string:"https://open-meteo.com/en/docs/air-quality-api")!)
                    Link("GeoNames via Open-Meteo",destination:URL(string:"https://open-meteo.com/en/docs/geocoding-api")!)
                    Link("Data license · CC BY 4.0",destination:URL(string:"https://creativecommons.org/licenses/by/4.0/")!)
                    Text("OpenWeather converts units and aligns the hourly data with local dates. A dash indicates unavailable data.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }.navigationTitle("Source").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() } }
        }
    }
}

struct WeatherPlaces: View {
    let desk: ForecastDesk
    @State private var search = ""
    @State private var searching = false
    @State private var matches: [Place] = []
    @State private var loading = false
    @State private var locating = false
    @State private var locator = LocalForecastLocation()
    @State private var issue: String?
    @State private var queryError: String?
    private var term: String { search.trimmingCharacters(in:.whitespacesAndNewlines) }
    private var examples: [Place] {
        Place.examples.filter { candidate in
            !desk.atlas.places.contains(where:{ $0.id == candidate.id }) &&
            (term.isEmpty || candidate.name.localizedCaseInsensitiveContains(term))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        if desk.testing {
                            issue = "Location access is off. Find a city instead."
                            return
                        }
                        locating = true
                        locator.request { result in
                            locating = false
                            switch result {
                            case .success(let place): desk.choose(place)
                            case .failure: issue = "Location is unavailable. Search for a place or enable location in Settings."
                            }
                        }
                    } label: {
                        HStack {
                            Label("Nearby",systemImage:"location.fill")
                            Spacer()
                            if locating { ProgressView() }
                        }
                    }
                    .disabled(locating || desk.atlas.examplesOnly && !desk.testing)
                    .accessibilityIdentifier("place-nearby")
                    if let issue { Text(issue).font(.footnote).foregroundStyle(.orange) }
                } footer: {
                    Text("Nearby uses one rounded location. Searches and forecast coordinates go to Open-Meteo when online.")
                }
                if !term.isEmpty {
                    Section("Search results") {
                        if loading { ProgressView() }
                        ForEach(matches) { place in placeRow(place) }
                        if let queryError { Text(queryError).font(.footnote).foregroundStyle(.secondary) }
                        if !loading && queryError == nil && matches.isEmpty && examples.isEmpty {
                            Text("No matching places").foregroundStyle(.secondary)
                        }
                    }
                }
                if term.isEmpty {
                    Section("Saved") {
                        ForEach(desk.atlas.places) { place in
                            placeRow(place).swipeActions(allowsFullSwipe:false) {
                                if desk.atlas.places.count > 1 {
                                    Button("Remove",role:.destructive) { desk.remove(place) }
                                }
                            }
                        }
                    }
                }
                if !examples.isEmpty {
                    Section("Fixed examples") { ForEach(examples) { place in placeRow(place) } }
                }
            }
            .navigationTitle("Places").navigationBarTitleDisplayMode(.inline)
            .searchable(text:$search,isPresented:$searching,placement:.navigationBarDrawer(displayMode:.always),prompt:"Search a city")
            .toolbar { Button("Done") { desk.pane = nil }.accessibilityIdentifier("places-close") }
            .task(id:term) { await find(term) }
            .onDisappear { locator.cancel() }
        }
    }

    private func placeRow(_ place: Place) -> some View {
        Button {
            searching = false
            desk.choose(place)
        } label: {
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:4) {
                    Text(place.name).font(.headline)
                    Text(place.region+(place.example ? "  ·  EXAMPLE" : "")).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if place.id == desk.atlas.selected { Image(systemName:"checkmark") }
                else if !desk.atlas.places.contains(where: { $0.id == place.id }) { Image(systemName:"plus.circle") }
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier((desk.atlas.places.contains(where: { $0.id == place.id }) ? "saved-place-" : "place-")+place.id)
    }

    @MainActor private func find(_ query: String) async {
        matches = []
        loading = false
        queryError = nil
        guard query.count >= 2 else { return }
        if desk.atlas.examplesOnly || desk.testing { queryError = "Offline search includes examples."; return }
        loading = true
        defer { if !Task.isCancelled { loading = false } }
        do {
            try await Task.sleep(for:.milliseconds(400))
            let result = try await WeatherProvider.cities(query)
            if !Task.isCancelled { matches = result }
        } catch {
            if !Task.isCancelled { queryError = error.localizedDescription }
        }
    }
}

struct AdvisoryExample: View {
    let desk: ForecastDesk

    var body: some View {
        NavigationStack {
            VStack(alignment:.leading,spacing:24) {
                if let notice = desk.alert {
                    Label("DEMONSTRATION",systemImage:"exclamationmark.triangle.fill")
                        .font(.weatherMono(14,bold:true)).foregroundStyle(.orange)
                    Text(notice.name).font(.display(38)).minimumScaleFactor(0.68).lineLimit(1)
                    Text("This fictional alert is part of a saved forecast example for \(desk.place.name). It provides no information about current hazards.")
                    Group {
                        LabeledContent("Starts",value:desk.place.local(notice.starts,"MMM d, yyyy · h:mm a"))
                        LabeledContent("Ends",value:desk.place.local(notice.ends,"MMM d, yyyy · h:mm a"))
                    }.font(.weatherMono(12))
                    Button("Move beyond the example") {
                        if let report = desk.report { desk.select(report.index(at:notice.ends)) }
                        desk.pane = nil
                    }
                    .accessibilityIdentifier("alert-expire")
                    Button("Dismiss example",role:.destructive) {
                        desk.change { $0.dismissed = true }
                        desk.pane = nil
                    }.accessibilityIdentifier("alert-dismiss")
                } else {
                    Text("The example has ended.").font(.title)
                }
                Spacer()
            }.padding(25)
            .navigationTitle("Example alert").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { desk.pane = nil } }
        }
    }
}
