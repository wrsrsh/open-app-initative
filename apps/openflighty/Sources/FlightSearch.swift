import SwiftUI

struct FlightSearch: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library:FlightLibrary
    var friend:String
    var alternativeTo: Trip? = nil
    var onSave:(Trip)->Void
    @State private var text=""
    @State private var day:Date = .now
    @State private var source=0
    @State private var selection:Trip?
    @State private var pending=false
    @State private var results=[Trip]()
    @State private var message=""
    @State private var showCalendar=false
    @State private var showSettings=false
    @State private var saving=false
    @State private var selectedOrigin:Airport?
    @State private var selectedDestination:Airport?
    @State private var routing=false
    @State private var pickingOrigin:Bool?
    @State private var task: Task<Void,Never>?
    @State private var initialDateSet = false
    @State private var choosingDate = false
    @State private var airline = ""
    private var reference: Date {
        if let airport = selectedOrigin, routing {
            return FlightLookup.dayOfFlight(library.now, at: airport)
        }
        if library.testing, let airport = Airport.byCode["JFK"] {
            return FlightLookup.dayOfFlight(library.now, at: airport)
        }
        return library.now
    }
    private var available: [Trip] {
        let supplied = source == 0 ? RouteExample.search(routing ? "" : text, day: day) : results
        return FlightLookup.results(supplied, route: routing, from: selectedOrigin,
                                    to: selectedDestination, alternativeTo: alternativeTo)
    }
    var body:some View {
        NavigationStack {
            VStack(spacing:0) {
                filters
                lookupResults
                HStack {
                    Button("Add manually",systemImage:"plus") { manual() }
                        .accessibilityIdentifier("manual")
                    Spacer()
                    Button("Import calendar",systemImage:"calendar.badge.plus"){showCalendar=true}
                }.font(.subheadline.weight(.semibold)).padding(17).background(.regularMaterial)
            }
            .navigationTitle(alternativeTo != nil ? "Alternatives" : routing || !text.isEmpty ? "Search Results" : "Add Flight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {Button("Cancel"){dismiss()}.accessibilityIdentifier("close-search")}
            }
            .onAppear {
                guard !initialDateSet else { return }
                initialDateSet = true
                if let original = alternativeTo {
                    selectedOrigin = original.from
                    selectedDestination = original.to
                    day = FlightLookup.dayOfFlight(original.departure, at: original.from)
                    routing = true
                } else { day = reference }
            }
            .onDisappear { task?.cancel() }
            .sheet(isPresented: $choosingDate) {
                FlightDateFinder(airport: routing ? selectedOrigin : nil, reference: reference, day: $day)
            }
            .sheet(isPresented:$showCalendar){CalendarImport(onSave:onSave)}
            .sheet(isPresented:$showSettings){FlightSettings()}
            .sheet(isPresented:Binding(get:{pickingOrigin != nil},set:{if !$0 {pickingOrigin=nil}})){
                let origin=pickingOrigin ?? true
                ChooseAirport(title:origin ? "Departure" : "Arrival"){ airport in
                    if origin {selectedOrigin=airport} else {selectedDestination=airport}
                    airline = ""
                    pickingOrigin=nil
                }
            }
            .sheet(item:$selection) { t in
                if t.source == .manual { FlightEditor(initial:t,onSave:onSave) }
                else {
                    AddReview(trip:t) { saved in
                        library.remember(routing || text.isEmpty ? saved.flight : text)
                        selection=nil;onSave(saved)
                    }
                }
            }
        }
    }
    private var filters: some View {
        VStack(spacing:13) {
            Picker("Search source",selection:$source) {
                Text("Examples").tag(0)
                Text("Live flights").tag(1)
            }.pickerStyle(.segmented)
                .onChange(of:source) { _,value in
                    if value==1 { routing=false }
                    airline = ""
                    task?.cancel()
                    pending=false; results=[]; message=""
                }
            if routing {
                HStack(spacing:11) {
                    airportToken(selectedOrigin,role:"From",from:true)
                    Button("Swap",systemImage:"arrow.left.arrow.right"){
                        (selectedOrigin,selectedDestination)=(selectedDestination,selectedOrigin)
                        airline = ""
                    }.labelStyle(.iconOnly).frame(width: 42, height: 40).accessibilityIdentifier("lookup.swap")
                    airportToken(selectedDestination,role:"To",from:false)
                }
            } else {
                SearchToken(title:source==0 ? "Flight number, route or airline" : "Flight number, e.g. BA178",query:$text,identifier:"flight-query")
                    .submitLabel(.search).onSubmit {if source==1 { lookup() } }
                    .onChange(of:text){ _,_ in
                        airline = ""
                        if source==1 { task?.cancel();pending=false;results=[];message="" }
                    }
            }
            if source==0 {
                HStack {
                    Button { choosingDate = true } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "calendar")
                            Text(day.formatted(.dateTime.month(.abbreviated).day().year()))
                                .font(.subheadline.weight(.medium))
                        }.foregroundStyle(.primary).padding(.horizontal, 10).frame(height: 38)
                            .background(Color.flightBackground, in: RoundedRectangle(cornerRadius: 10))
                    }.accessibilityLabel("Flight date")
                        .accessibilityValue(day.formatted(date: .complete, time: .omitted))
                        .accessibilityIdentifier("lookup.date")
                    Spacer()
                    Button(routing ? "Flight number" : "Airport route", systemImage: routing ? "number" : "airplane") {
                        routing.toggle()
                        airline = ""
                    }.font(.subheadline.weight(.medium)).accessibilityIdentifier("lookup.route-mode")
                }
            } else if library.providerKey.isEmpty {
                Button("Connect aviationstack",systemImage:"key.horizontal"){showSettings=true}
            } else {
                Button { lookup() } label: {
                    if pending { ProgressView() }
                    else { Text("Check current status").frame(maxWidth:.infinity) }
                }.buttonStyle(.borderedProminent).disabled(pending || text.trimmingCharacters(in:.whitespaces).isEmpty)
            }
        }.padding(.horizontal,17).padding(.top,9).padding(.bottom,10)
    }

    private var lookupResults: some View {
        let offered = available
        let airlines = Array(Set(offered.map(\.airline))).sorted()
        let matches = offered.filter { airline.isEmpty || $0.airline == airline }
        return List {
            if !routing && text.isEmpty && !library.preferences.recent.isEmpty {
                Section {
                    ForEach(library.preferences.recent,id:\.self) { item in
                        Button { text=item } label:{ Label(item,systemImage:"clock.arrow.circlepath") }
                    }
                } header:{
                    HStack { Text("Recent");Spacer();Button("Clear"){library.preferences.recent=[]}.accessibilityIdentifier("lookup.clear-recent") }
                }
            }
            Section {
                if source==1 && results.isEmpty && !pending {
                    Text(message.isEmpty ? "Search current flights by their two-character airline code and flight number. Aviationstack returns its own scheduled dates." : message)
                        .font(.subheadline).foregroundStyle(.secondary)
                } else if matches.isEmpty && !pending {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("No examples found", systemImage: "airplane.circle").font(.headline)
                        Text("Choose another route or use Add manually below.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }.padding(.vertical, 10).accessibilityElement(children: .combine)
                        .accessibilityIdentifier("lookup.empty")
                }
                ForEach(matches, id: \.flightKey) { t in
                    Button {
                        selection = t.reassigned(to: friend, defaultReminders: library.preferences.friendDefault)
                    } label:{ SearchResultRow(trip:t) }
                        .buttonStyle(.plain).accessibilityIdentifier("result-"+t.flight.replacingOccurrences(of:" ",with:""))
                        .accessibilityValue(SearchResultRow.summary(t))
                }
            } header:{
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(source == 0 ? "Examples · fictional times" : "Aviationstack")
                        Text(matches.count == 1 ? "1 result" : "\(matches.count) results")
                            .font(.caption2)
                    }
                    Spacer()
                    if airlines.count > 1 || !airline.isEmpty {
                        Menu {
                            Button("All airlines") { airline = "" }
                            ForEach(airlines, id: \.self) { name in
                                Button(name) { airline = name }
                            }
                        } label: {
                            Label(airline.isEmpty ? "Filter by airline" : airline, systemImage: "line.3.horizontal.decrease")
                                .font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.75)
                        }.accessibilityIdentifier("lookup.airlines")
                    }
                }.textCase(nil)
            }
        }
        .listStyle(.plain)
        .scrollDismissesKeyboard(.immediately)
    }

    func airportToken(_ airport:Airport?,role:String,from:Bool)->some View {
        Button {pickingOrigin=from} label:{
            HStack(spacing: 7) {
                Image(systemName: from ? "airplane.departure" : "airplane.arrival").foregroundStyle(Color.flightBlue)
                Text(airport?.code ?? role).font(.body.weight(.semibold)).lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.caption).foregroundStyle(.secondary)
            }.padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 45)
                .background(Color.flightBackground, in: RoundedRectangle(cornerRadius: 12))
        }.foregroundStyle(.primary)
            .accessibilityLabel(role)
            .accessibilityValue(airport?.code ?? "Choose airport")
            .accessibilityIdentifier(from ? "lookup.from" : "lookup.to")
    }
    func manual() {
        let origin=selectedOrigin ?? Airport.byCode["SFO"]!
        let dest=selectedDestination ?? Airport.byCode[origin.code=="JFK" ? "LAX" : "JFK"]!
        let start=origin.instant(day:day,hour:12,minute:0)
        let number=text.first?.isNumber==true || text.contains(where:\.isNumber) ? text.uppercased() : ""
        let t=Trip(flight:number,airline:"",origin:origin.code,destination:dest.code,departure:start,arrival:start.addingTimeInterval(5*3600),source:.manual)
        selection = t.reassigned(to: friend, defaultReminders: library.preferences.friendDefault)
    }
    func lookup() {
        guard !pending else {return}
        pending=true;message="";results=[]
        let term=text
        task=Task {
            do {
                let trips=try await AirlineService.shared.lookup(key:library.providerKey,flight:term)
                guard !Task.isCancelled && text==term else {return}
                results=trips
                if trips.isEmpty { message="No current departures were returned for this flight number." }
            } catch {
                if !Task.isCancelled {message=error.localizedDescription}
            }
            if !Task.isCancelled {pending=false}
        }
    }
}

struct AddReview: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library:FlightLibrary
    @State var trip:Trip
    var onSave:(Trip)->Void
    @State private var editor=false
    @State private var failure:String?
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment:.leading,spacing:11) {
                        HStack { AirlineMark(flight:trip.flight);Text("\(trip.airline) · \(trip.flight)").font(.subheadline.bold()); Spacer() }
                        Text(trip.route).font(.title2.bold())
                        HStack {
                            station(trip.from,trip.departure)
                            Spacer(); Image(systemName:"airplane").foregroundStyle(.tertiary);Spacer()
                            station(trip.to,trip.arrival)
                        }
                    }.padding(.vertical,10)
                    LabeledContent("Scheduled duration", value: duration(trip.scheduledMinutes))
                        .font(.subheadline).accessibilityIdentifier("lookup.duration")
                    Button("Review details",systemImage:"slider.horizontal.3"){editor=true}
                } footer:{
                    if trip.source == .example {Text("This is a sample itinerary. Use Add manually to record an actual flight.")}
                }
                Section("Who’s flying?") {
                    TravelerFields(trip:$trip)
                }
                if let failure {
                    Label(failure, systemImage: "exclamationmark.circle.fill").foregroundStyle(.red)
                        .accessibilityIdentifier("lookup.duplicate")
                }
                Button {
                    if library.save(trip){ onSave(trip) }
                    else { failure=library.error;library.error=nil }
                } label:{
                    Text(trip.isFriend ? "Add to Friends’ Flights" : "Add to My Flights")
                        .font(.headline).frame(maxWidth:.infinity).padding(.vertical,9)
                }.accessibilityIdentifier("confirm-flight")
            }
            .navigationTitle("Confirm Flight").navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Back"){dismiss()}}}
            .sheet(isPresented:$editor){ FlightEditor(initial:trip,onSave:onSave) }
        }
    }
    func station(_ airport:Airport,_ time:Date)->some View {
        VStack(alignment:.leading,spacing:3){
            Text(airport.code).font(.headline).foregroundStyle(.secondary)
            Text(library.preferences.clock(time,at:airport)).font(.title3.bold()).foregroundStyle(Color.flightGreen)
            Text(airport.time(time,pattern:"MMM d · z")).font(.caption)
        }
    }
}

struct TravelerFields:View {
    @EnvironmentObject private var library: FlightLibrary
    @Binding var trip:Trip
    var body:some View {
        Picker("Traveler", selection: Binding(get: { trip.isFriend }, set: { isFriend in
            guard trip.isFriend != isFriend else { return }
            trip = trip.reassigned(to: isFriend ? "Friend" : "", defaultReminders: library.preferences.friendDefault)
        })) {
            Text("Me").tag(false)
            Text("A friend").tag(true)
        }.pickerStyle(.segmented)
        if trip.isFriend {
            TextField("Friend’s name",text:Binding(get:{trip.friend=="Friend" ? "" : trip.friend},set:{trip.friend=$0.isEmpty ? "Friend" : $0}))
                .textInputAutocapitalization(.words).autocorrectionDisabled()
                .submitLabel(.done).accessibilityIdentifier("friend-name")
        }
    }
}
struct TravelerPicker:View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library:FlightLibrary
    @State var trip:Trip
    var onSave:(Trip)->Void
    @State private var failure = ""
    var body:some View {
        NavigationStack {
            Form {
                Section(trip.flight + "  ·  " + trip.compact) { TravelerFields(trip: $trip) }
                if trip.isFriend && !library.roster.names.isEmpty {
                    Section("Friends in this library") {
                        ForEach(library.roster.names, id: \.self) { name in
                            Button {
                                trip.friend = name
                                failure = ""
                            } label: {
                                HStack {
                                    Text(name)
                                    Spacer()
                                    if FlightRoster.same(trip.friend, name) { Image(systemName: "checkmark") }
                                }
                            }.accessibilityIdentifier("traveler.choose." + name)
                        }
                    }
                }
                if !failure.isEmpty { Text(failure).foregroundStyle(.red) }
                Section {
                    LabeledContent("Reminders", value: trip.alertLevel)
                } footer: {
                    if trip.isFriend {
                        Text("Friends’ flights stay out of your Passport. Moving a trip removes its personal departure plan.")
                    }
                }
            }.navigationTitle("Who’s flying?").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            if library.save(trip) { onSave(library.trip(trip.id) ?? trip) }
                            else { failure = library.error ?? "Unable to move this flight."; library.error = nil }
                        }.accessibilityIdentifier("traveler.save")
                    }
                }
        }.presentationDetents([.medium,.large])
    }
}
