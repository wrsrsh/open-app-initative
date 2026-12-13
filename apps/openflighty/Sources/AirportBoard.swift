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
                    let found=Airport.matches(query)
                    heading(query.isEmpty ? "Popular airports" : "Search results")
                    if found.isEmpty {ContentUnavailableView.search(text:query)}
                    ForEach(found) { a in row(a) }
                }.padding(.horizontal,18).padding(.bottom,44)
            }.scrollDismissesKeyboard(.immediately)
        }
    }
    func heading(_ name:String)->some View {
        Text(name).font(.headline).padding(.top,10)
    }
    @ViewBuilder func row(_ a:Airport)->some View {
        Button{ select(a) }label:{ AirportRow(a:a) }
            .buttonStyle(.plain).accessibilityIdentifier("station-"+a.code)
            .contextMenu {
                let favorite=library.preferences.favoriteAirports.contains(a.code)
                Button(favorite ? "Remove favorite" : "Add favorite",systemImage:favorite ? "star.slash" : "star") {library.toggleFavorite(a)}
            }
        Divider()
    }
}
struct AirportDetails:View {
    @EnvironmentObject var library:FlightLibrary
    @Environment(\.dismiss) var dismiss
    var airport:Airport
    var select:(Trip)->Void
    @State private var inbound=false
    @State private var station:Airport?
    var saved:Bool { library.preferences.favoriteAirports.contains(airport.code) }
    var relevant:[Trip] {
        library.sorted.filter{ inbound ? $0.destination==airport.code : $0.origin==airport.code }
            .sorted { a,b in
                let pastA=a.touchdown<library.now, pastB=b.touchdown<library.now
                if pastA != pastB {return pastB}
                return pastA ? a.takeoff>b.takeoff : a.takeoff<b.takeoff
            }
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                RouteMap(trips:[],style:library.preferences.atlas,date:library.now,focus:airport,weather:[:],reset:0,bottom:0,
                         airportTapped:{_ in},planeTapped:{_ in})
                    .frame(height:204)
                VStack(alignment:.leading,spacing:15) {
                    Text(airport.name).font(.largeTitle.bold()).minimumScaleFactor(0.7)
                    HStack {
                        Text(airport.flag+" "+airport.city).font(.headline)
                        Spacer()
                        Text(airport.code+" · "+airport.station).font(.callout.monospaced().bold())
                    }
                    TimelineView(.periodic(from:.now,by:60)){ _ in
                        LabeledContent("Local time",value:airport.time(library.now,pattern:"EEE · h:mm a z"))
                    }
                    LocalWeather(airport:airport)
                    Picker("Direction",selection:$inbound) {
                        Text("Departures").tag(false)
                        Text("Arrivals").tag(true)
                    }.pickerStyle(.segmented)
                    Text("From your itinerary").font(.caption).foregroundStyle(.secondary)
                    if relevant.isEmpty {Text("No matching flights saved.").foregroundStyle(.secondary)}
                    ForEach(relevant){ t in
                        Button {select(t)} label:{
                            HStack {
                                AirlineMark(flight:t.flight)
                                VStack(alignment:.leading,spacing:3) {
                                    Text(inbound ? t.from.city : t.to.city).font(.headline)
                                    Text(t.flight+" · "+airport.time(inbound ? t.touchdown : t.takeoff,pattern:"d MMM yyyy")).font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(airport.time(inbound ? t.touchdown : t.takeoff)).font(.headline).foregroundStyle(t.phase(at:library.now).color)
                            }.padding(.vertical,6)
                        }.buttonStyle(.plain)
                        Divider()
                    }
                }.padding(.horizontal,20).padding(.bottom,40)
            }
            .navigationTitle(airport.code).navigationBarTitleDisplayMode(.inline)
            .toolbar{
                ToolbarItem(placement:.cancellationAction){Button("Close"){dismiss()}.accessibilityIdentifier("airport-close")}
                ToolbarItem(placement:.confirmationAction){
                    Button(saved ? "Remove from favorites" : "Save airport",systemImage:saved ? "star.fill" : "star"){library.toggleFavorite(airport)}
                        .accessibilityIdentifier("favorite-airport")
                }
            }
        }
    }
}
struct LocalWeather:View {
    @EnvironmentObject var library:FlightLibrary
    var airport:Airport
    var onReading:((String)->Void)?=nil
    @State private var sample:WeatherReading?
    @State private var issue:String?
    @State private var loading=false
    @State private var showRaw=false
    var body:some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text(airport.code+" weather").font(.headline)
                    if let d=sample?.date {Text(airport.time(d,pattern:"MMM d · h:mm a z")).font(.caption).foregroundStyle(.secondary)}
                }
                Spacer()
                if let sample {
                    Image(systemName:sample.icon).symbolRenderingMode(.multicolor).font(.title2)
                    Text(sample.temperature(metric:library.preferences.metric)).font(.title.bold())
                }
            }
            if loading {ProgressView()}
            if let issue { Text(issue).font(.footnote).foregroundStyle(.secondary) }
            if let sample {
                if let wind=sample.wspd {LabeledContent("Wind",value:"\(wind.formatted()) knots").font(.subheadline)}
                DisclosureGroup("Airport observation",isExpanded:$showRaw){
                    Text(sample.rawOb).font(.caption.monospaced()).textSelection(.enabled).padding(.top,5)
                }.font(.subheadline)
            }
            Button(sample==nil ? "Get current weather" : "Refresh observation",systemImage:"arrow.clockwise") { request() }
                .disabled(loading).font(.subheadline.weight(.semibold))
            Text("Retrieves this station’s report from the US Aviation Weather Center. Observations may be delayed.").font(.caption).foregroundStyle(.secondary)
        }.padding(15).background(Color.flightBackground,in:.rect(cornerRadius:17))
    }
    func request() {
        loading=true;issue=nil
        Task {
            defer{loading=false}
            do {
                let result=try await AirlineService.shared.weather(airport)
                sample=result;onReading?(airport.code+"  "+result.temperature(metric:library.preferences.metric))
            } catch { issue=error.localizedDescription }
        }
    }
}
struct WeatherPanel:View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library:FlightLibrary
    let airports:[Airport]
    @Binding var labels:[String:String]
    var body:some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:13) {
                    Toggle("Show observations on route",isOn:$library.archive.settings.showClouds)
                        .padding(.bottom,5)
                    Text("Choose a station to load its report. Weather labels appear for airports on the current map.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    ForEach(airports) { a in
                        LocalWeather(airport:a,onReading:{ value in
                            library.preferences.showClouds=true; labels[a.code]=value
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
    @State private var csv:URL?
    @State private var delete=false
    @State private var clearSample=false
    @State private var alertInfo=""
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing:14) {
                        ProfileBadge(name:library.preferences.shortName,size:55)
                        TextField("Your name",text:$library.archive.settings.name).font(.headline).textContentType(.name)
                    }
                    LabeledContent("My flights",value:"\(library.own.count)")
                    LabeledContent("Friends’ flights",value:"\(library.friends.count)")
                }
                Section("Preferences") {
                    Picker("Appearance",selection:$library.archive.settings.theme) {
                        ForEach(["System","Light","Dark"],id:\.self){Text($0)}
                    }
                    Picker("Map",selection:$library.archive.settings.atlas) {
                        ForEach(AtlasStyle.allCases,id:\.self){Text($0.rawValue).tag($0)}
                    }
                    Toggle("24-hour time",isOn:$library.archive.settings.hour24)
                    Toggle("Kilometers and Celsius",isOn:$library.archive.settings.metric)
                    Toggle("Show history in My Flights",isOn:$library.archive.settings.showHistory)
                }
                Section {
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
                    Text("Basics schedules a reminder before departure and at arrival. All adds departure time. Sample flights are excluded. Reminders are based on the last saved schedule.")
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
                    if let csv {
                        ShareLink(item:csv){Label("Share flight CSV",systemImage:"square.and.arrow.up")}
                    } else {
                        Button("Prepare flight CSV",systemImage:"tablecells") {
                            do {csv=try library.exportCSV()} catch {alertInfo="Unable to prepare the export."}
                        }
                    }
                    Button("Clear recent searches"){library.preferences.recent=[]}
                    Button("Erase all flight data",role:.destructive){delete=true}
                }
                Section {
                    NavigationLink("About OpenFlighty") {
                        List {
                            Text("An independent, on-device travel log. Airline and airport operational notices take precedence over cached itinerary estimates.")
                            Text("MapKit handles map display. Optional live features contact the service you choose. Your library is stored on this device.")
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
            .confirmationDialog("Erase all flight data on this device?",isPresented:$delete){
                Button("Erase all flight data",role:.destructive){library.clear(examplesOnly:false);dismiss()}
                Button("Cancel",role:.cancel){}
            }
            .confirmationDialog("Remove example itineraries?",isPresented:$clearSample){
                Button("Remove examples",role:.destructive){library.clear(examplesOnly:true)}
            }
            .onDisappear {if let csv {try? FileManager.default.removeItem(at:csv);self.csv=nil}}
        }
    }
}
