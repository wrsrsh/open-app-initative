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
    private var matches:[Trip] {
        let supplied=source==0 ? RouteExample.search(routing ? "" : text,day:day) : results
        return supplied.filter{ t in
            if let original = alternativeTo, original.flight == t.flight && original.origin == t.origin &&
               original.destination == t.destination && original.from.calendar.isDate(original.departure,inSameDayAs:t.departure) {
                return false
            }
            let from=selectedOrigin?.code
            let to=selectedDestination?.code
            return !routing || ((from == nil || from==t.origin) && (to == nil || to==t.destination))
        }
    }
    var body:some View {
        NavigationStack {
            VStack(spacing:0) {
                VStack(spacing:13) {
                    Picker("Search source",selection:$source) {
                        Text("Examples").tag(0)
                        Text("Live flights").tag(1)
                    }.pickerStyle(.segmented)
                        .onChange(of:source) { _,value in
                            if value==1 { routing=false }
                            task?.cancel()
                            pending=false; results=[]; message=""
                        }
                    if routing {
                        HStack(spacing:11) {
                            airportToken(selectedOrigin,role:"From",from:true)
                            Button("Swap",systemImage:"arrow.left.arrow.right"){
                                (selectedOrigin,selectedDestination)=(selectedDestination,selectedOrigin)
                            }.labelStyle(.iconOnly)
                            airportToken(selectedDestination,role:"To",from:false)
                        }
                    } else {
                        SearchToken(title:source==0 ? "Flight number, route or airline" : "Flight number, e.g. BA178",query:$text,identifier:"flight-query")
                            .submitLabel(.search).onSubmit {if source==1 { lookup() } }
                            .onChange(of:text){ _,_ in
                                if source==1 { task?.cancel();pending=false;results=[];message="" }
                            }
                    }
                    if source==0 {
                        HStack {
                            DatePicker("Flight date",selection:$day,displayedComponents:.date).labelsHidden()
                                .accessibilityLabel("Flight date")
                            Spacer()
                            Button(routing ? "Flight number" : "Airport route",systemImage:routing ? "number" : "airplane"){
                                routing.toggle()
                            }.font(.subheadline.weight(.medium))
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
                List {
                    if !routing && text.isEmpty && !library.preferences.recent.isEmpty {
                        Section {
                            ForEach(library.preferences.recent,id:\.self) { item in
                                Button { text=item } label:{ Label(item,systemImage:"clock.arrow.circlepath") }
                            }
                        } header:{
                            HStack { Text("Recent");Spacer();Button("Clear"){library.preferences.recent=[]} }
                        }
                    }
                    Section {
                        if source==1 && results.isEmpty && !pending {
                            Text(message.isEmpty ? "Search current flights by their two-character airline code and flight number. Aviationstack returns its own scheduled dates." : message)
                                .font(.subheadline).foregroundStyle(.secondary)
                        } else if matches.isEmpty && !pending {
                            ContentUnavailableView("No examples found",systemImage:"airplane.circle",description:Text("Try a different route or enter your itinerary manually."))
                        }
                        ForEach(matches){ t in
                            Button {
                                var choice=t; choice.friend=friend
                                selection=choice
                            } label:{ SearchResultRow(trip:t) }
                                .buttonStyle(.plain).accessibilityIdentifier("result-"+t.flight.replacingOccurrences(of:" ",with:""))
                        }
                    } header:{
                        Text(source==0 ? "Sample routes · fictional times" : "Aviationstack · current flights")
                    }
                }
                .listStyle(.plain)
                .scrollDismissesKeyboard(.immediately)
                HStack {
                    Button("Add manually",systemImage:"plus") { manual() }
                        .accessibilityIdentifier("manual")
                    Spacer()
                    Button("Import calendar",systemImage:"calendar.badge.plus"){showCalendar=true}
                }.font(.subheadline.weight(.semibold)).padding(17).background(.regularMaterial)
            }
            .navigationTitle(alternativeTo == nil ? "Add Flight" : "Alternatives")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {Button("Cancel"){dismiss()}.accessibilityIdentifier("close-search")}
            }
            .onAppear {
                if let original = alternativeTo, selectedOrigin == nil && selectedDestination == nil {
                    selectedOrigin = original.from
                    selectedDestination = original.to
                    day = original.departure
                    routing = true
                } else if library.testing && alternativeTo == nil { day = library.now }
            }
            .onDisappear { task?.cancel() }
            .sheet(isPresented:$showCalendar){CalendarImport(onSave:onSave)}
            .sheet(isPresented:$showSettings){FlightSettings()}
            .sheet(isPresented:Binding(get:{pickingOrigin != nil},set:{if !$0 {pickingOrigin=nil}})){
                let origin=pickingOrigin ?? true
                ChooseAirport(title:origin ? "Departure" : "Arrival"){ airport in
                    if origin {selectedOrigin=airport} else {selectedDestination=airport}
                    pickingOrigin=nil
                }
            }
            .sheet(item:$selection) { t in
                if t.source == .manual { FlightEditor(initial:t,onSave:onSave) }
                else {
                    AddReview(trip:t) { saved in
                        library.remember(text.isEmpty ? saved.flight : text)
                        selection=nil;onSave(saved)
                    }
                }
            }
        }
    }
    func airportToken(_ airport:Airport?,role:String,from:Bool)->some View {
        Button {pickingOrigin=from} label:{
            VStack(alignment:.leading,spacing:5){
                Text(role).font(.caption).foregroundStyle(.secondary)
                Text(airport?.code ?? "Airport").font(.title3.bold()).foregroundStyle(.primary)
            }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,14).padding(.vertical,10)
                .background(Color.flightBackground,in:.rect(cornerRadius:15))
        }.foregroundStyle(.primary)
    }
    func manual() {
        let origin=selectedOrigin ?? Airport.byCode["SFO"]!
        let dest=selectedDestination ?? Airport.byCode[origin.code=="JFK" ? "LAX" : "JFK"]!
        let start=origin.instant(day:day,hour:12,minute:0)
        let number=text.first?.isNumber==true || text.contains(where:\.isNumber) ? text.uppercased() : ""
        var t=Trip(flight:number,airline:"",origin:origin.code,destination:dest.code,departure:start,arrival:start.addingTimeInterval(5*3600),source:.manual)
        t.friend=friend
        selection=t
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

struct SearchResultRow:View {
    @EnvironmentObject var library:FlightLibrary
    let trip:Trip
    var body:some View {
        HStack {
            VStack(alignment:.leading,spacing:5) {
                HStack {
                    AirlineMark(flight:trip.flight)
                    Text(trip.flight).font(.subheadline.bold())
                    Text(trip.airline).foregroundStyle(.secondary)
                }
                Text(trip.route).font(.headline)
                Text("\(trip.from.time(trip.departure,pattern:"MMM d"))   \(trip.origin) \(library.preferences.clock(trip.departure,at:trip.from))  →  \(trip.destination) \(library.preferences.clock(trip.arrival,at:trip.to))")
                    .font(.footnote).foregroundStyle(.secondary)
            }.lineLimit(1).minimumScaleFactor(0.74)
            Spacer()
            Image(systemName:"plus.circle.fill").font(.title2).foregroundStyle(Color.flightBlue)
        }.padding(.vertical,7).contentShape(Rectangle())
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
                    Button("Review details",systemImage:"slider.horizontal.3"){editor=true}
                } footer:{
                    if trip.source == .example {Text("This is a sample itinerary. Use Add manually to record an actual flight.")}
                }
                Section("Who’s flying?") {
                    TravelerFields(trip:$trip)
                }
                if let failure { Text(failure).foregroundStyle(.red) }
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
    @Binding var trip:Trip
    var body:some View {
        Picker("Traveler",selection:Binding(get:{trip.isFriend},set:{ trip.friend=$0 ? "Friend" : "" })) {
            Text("Me").tag(false)
            Text("A friend").tag(true)
        }.pickerStyle(.segmented)
        if trip.isFriend {
            TextField("Friend’s name",text:Binding(get:{trip.friend=="Friend" ? "" : trip.friend},set:{trip.friend=$0.isEmpty ? "Friend" : $0}))
                .textInputAutocapitalization(.words).accessibilityIdentifier("friend-name")
        }
    }
}
struct TravelerPicker:View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library:FlightLibrary
    @State var trip:Trip
    var onSave:(Trip)->Void
    var body:some View {
        NavigationStack {
            Form {
                Section(trip.compact) {TravelerFields(trip:$trip)}
                Button("Save"){if library.save(trip) { onSave(trip) }}
            }.navigationTitle("Who’s flying?").navigationBarTitleDisplayMode(.inline)
                .toolbar{ToolbarItem(placement:.cancellationAction){Button("Cancel"){dismiss()}}}
        }.presentationDetents([.medium,.large])
    }
}
struct CalendarImport: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library:FlightLibrary
    var onSave:(Trip)->Void
    @State private var message="Check the next six months for titles such as BA178 JFK → LHR. Only an itinerary that you approve will be saved."
    @State private var trips=[Trip]()
    @State private var busy=false
    @State private var selection:Trip?
    var body:some View {
        NavigationStack{
            List{
                Section {
                    Text(message)
                    Button("Review calendar events",systemImage:"calendar.badge.clock"){
                        busy=true
                        Task {
                            defer{ busy=false }
                            do {
                                trips=try await CalendarReader.upcoming()
                                message=trips.isEmpty ? "No matching flight titles found." : "Review each route before importing."
                            } catch {message="Calendar access is unavailable. You can change permissions in Settings or add a flight manually."}
                        }
                    }.disabled(busy)
                    if busy { ProgressView() }
                }
                ForEach(trips){ t in
                    Button {selection=t} label:{SearchResultRow(trip:t)}
                }
            }
            .navigationTitle("Import flights").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.cancellationAction){Button("Cancel"){dismiss()}}}
            .sheet(item:$selection){t in FlightEditor(initial:t,onSave:onSave)}
        }
    }
}
