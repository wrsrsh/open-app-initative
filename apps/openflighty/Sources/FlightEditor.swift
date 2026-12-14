import SwiftUI

struct FlightEditor: View {
    @EnvironmentObject private var library:FlightLibrary
    @Environment(\.dismiss) private var dismiss
    @State var trip:Trip
    @State private var error=""
    @State private var choice:Int?
    @State private var editableStatus="Automatic"
    @State private var showAdvanced=false
    @State private var enteringTimes = false
    var onSave:(Trip)->Void
    init(initial:Trip,onSave:@escaping (Trip)->Void) {
        _trip=State(initialValue:initial)
        _editableStatus=State(initialValue:initial.reportedPhase?.rawValue ?? "Automatic")
        self.onSave=onSave
    }
    var isSaved:Bool {library.trip(trip.id) != nil}
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Flight") { TextField("UA 123",text:$trip.flight).accessibilityIdentifier("number")
                        .multilineTextAlignment(.trailing).textInputAutocapitalization(.characters).autocorrectionDisabled() }
                    LabeledContent("Airline") { TextField("Optional",text:$trip.airline).multilineTextAlignment(.trailing).textInputAutocapitalization(.words) }
                    if trip.source == .example {
                        Label("Example itinerary",systemImage:"circle.dotted").foregroundStyle(.secondary)
                    }
                }
                Section {
                    routePicker(true)
                    routePicker(false)
                    times("Depart",airport:trip.from,instant:$trip.departure)
                    times("Arrive",airport:trip.to,instant:$trip.arrival)
                    HStack {
                        Button("Enter times", systemImage: "keyboard") { enteringTimes = true }
                            .buttonStyle(.plain).foregroundStyle(Color.flightBlue)
                            .accessibilityIdentifier("entry.gate-times")
                        Spacer()
                        if trip.isValid {
                            Text(duration(trip.scheduledMinutes)).fontWeight(.medium)
                                .accessibilityLabel("Duration " + duration(trip.scheduledMinutes))
                                .accessibilityIdentifier("entry.duration")
                        }
                    }
                    if let issue = GateTimeInput.issue(trip) {
                        Label(issue.message, systemImage: "exclamationmark.circle.fill")
                            .font(.footnote).foregroundStyle(.red)
                            .accessibilityIdentifier("entry.invalid-route")
                    }
                } header:{Text("Route")} footer:{Text("Dates and times are local to the airport on each line.")}
                Section("Traveler") {
                    TravelerFields(trip:$trip)
                    taggedField("Seat",text:$trip.seat)
                    Picker("Cabin",selection:$trip.cabin) {
                        ForEach(["","Economy","Premium Economy","Business","First","Private"],id:\.self){ c in Text(c.isEmpty ? "Unknown" : c).tag(c) }
                    }.accessibilityIdentifier("entry-cabin")
                    taggedField("Booking code",text:$trip.booking)
                    TextField("Private notes",text:$trip.note,axis:.vertical).lineLimit(2...8).accessibilityIdentifier("note")
                }
                Section {
                    DisclosureGroup("Airport and aircraft",isExpanded:$showAdvanced){
                        taggedField("Terminal",text:$trip.terminal)
                        taggedField("Departure gate",text:$trip.gate)
                        taggedField("Arrival terminal",text:$trip.arrivalTerminal)
                        taggedField("Arrival gate",text:$trip.exitGate)
                        taggedField("Baggage belt",text:$trip.baggage)
                        taggedField("Aircraft",text:$trip.aircraft)
                        taggedField("Tail number",text:$trip.tail)
                    }
                }
                if trip.source != .provider {
                    Section("Status") {
                        Picker("Status",selection:$editableStatus) {
                            ForEach(["Automatic",FlightPhase.cancelled.rawValue,FlightPhase.diverted.rawValue,FlightPhase.landed.rawValue],id:\.self){Text($0)}
                        }.accessibilityIdentifier("entry-status")
                        Stepper("Departure  \(trip.delay.formatted()) min",value:$trip.delay,in:-120...1440,step:5)
                        Stepper("Arrival  \(trip.arrivalDelay.formatted()) min",value:$trip.arrivalDelay,in:-120...1440,step:5)
                    }
                }
                Section {
                    Picker("Reminders",selection:$trip.alertLevel) {
                        ForEach(trip.isFriend ? ["All", "Basics", "Arrival only", "Off"] : ["All", "Basics", "Off"], id:\.self){Text($0)}
                    }
                } footer:{
                    Text("Enable device reminders in Profile. Notes and booking codes stay out of the share sheet.")
                }
            }
            .navigationTitle(isSaved ? "Edit Flight" : "Add Flight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button("Cancel"){dismiss()}.accessibilityIdentifier("cancel-edit")}
                ToolbarItem(placement:.confirmationAction){
                    Button("Save"){ save() }.disabled(!trip.isValid || trip.flight.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("save-edit")
                }
            }
            .alert("Check your flight",isPresented:Binding(get:{!error.isEmpty},set:{if !$0 { error="" }})){
                Button("OK"){}
            } message:{Text(error)}
            .sheet(isPresented: $enteringTimes) { GateTimeEditor(trip: $trip) }
            .sheet(isPresented:Binding(get:{choice != nil},set:{if !$0{choice=nil}})){
                let leaving=choice==0
                ChooseAirport(title:leaving ? "Departure" : "Arrival"){ airport in
                    if leaving {trip.origin=airport.code}
                    else {trip.destination=airport.code}
                    choice=nil
                }
            }
        }
    }
    func taggedField(_ title:String,text:Binding<String>)->some View {
        LabeledContent(title) {
            HStack(spacing: 6) {
                TextField("Optional",text:text).multilineTextAlignment(.trailing)
                    .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .accessibilityLabel(title).accessibilityIdentifier("entry-"+title)
                if !text.wrappedValue.isEmpty {
                    Button { text.wrappedValue = "" } label: {
                        Image(systemName: "xmark.circle.fill").font(.footnote).foregroundStyle(.tertiary)
                            .frame(width: 27, height: 32)
                    }.buttonStyle(.plain).accessibilityLabel("Clear " + title).accessibilityIdentifier("clear." + title)
                }
            }
        }
    }
    func times(_ label:String,airport:Airport,instant:Binding<Date>)->some View {
        DatePicker(selection:instant,displayedComponents:[.date,.hourAndMinute]) {
            VStack(alignment:.leading,spacing:1) {
                Text(label)
                Text(airport.time(instant.wrappedValue,pattern:"z"))
                    .font(.caption2).foregroundStyle(.secondary)
            }
        }.environment(\.timeZone,airport.timeZone).accessibilityIdentifier("time-"+label)
    }
    func routePicker(_ from:Bool)->some View {
        let a=from ? trip.from : trip.to
        return Button {
            choice=from ? 0 : 1
        } label:{
            HStack {
                Image(systemName:from ? "airplane.departure" : "airplane.arrival").frame(width:28)
                Text(a.code).font(.headline.monospaced())
                Text(a.city).foregroundStyle(Color.secondary).lineLimit(1)
                Spacer()
                Image(systemName:"chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
        }.accessibilityIdentifier(from ? "from-airport" : "to-airport")
    }
    func save() {
        trip.flight=trip.flight.trimmingCharacters(in:.whitespacesAndNewlines).uppercased()
        trip.airline=trip.airline.trimmingCharacters(in:.whitespacesAndNewlines)
        if trip.isFriend && FlightRoster.canonical(trip.friend).isEmpty { error = "Enter a friend’s name or choose Me."; return }
        trip.friend = FlightRoster.canonical(trip.friend)
        if trip.airline.isEmpty { trip.airline="Flight" }
        if trip.source != .provider {trip.reportedPhase=FlightPhase(rawValue:editableStatus)}
        if trip.source == .provider, let old=library.trip(trip.id),
           trip.flight != old.flight || trip.origin != old.origin || trip.destination != old.destination ||
           trip.departure != old.departure || trip.arrival != old.arrival {
            trip.reportedPhase=nil; trip.source = .manual; trip.refreshed=nil
            trip.latitude=nil;trip.longitude=nil;trip.altitude=nil;trip.speed=nil;trip.positionDate=nil
        }
        if library.save(trip) { onSave(trip);dismiss() }
        else { error=library.error ?? "Unable to save."; library.error=nil }
    }
}

struct AirportRow:View {
    var a:Airport
    var body:some View {
        HStack(spacing:10) {
            Text(a.flag).font(.title2)
            VStack(alignment:.leading,spacing:4) {
                Text(a.city).font(.headline)
                Text(a.name).font(.footnote).foregroundStyle(.secondary)
            }.lineLimit(1)
            Spacer()
            Text(a.code).font(.headline.monospaced()).padding(7).background(Color.flightBackground,in:.rect(cornerRadius:9))
        }
        .frame(minHeight:50)
        .contentShape(Rectangle())
    }
}
struct ChooseAirport:View {
    @Environment(\.dismiss) var dismiss
    var title:String
    var choose:(Airport)->Void
    @State private var text=""
    var body:some View {
        NavigationStack {
            List {
                let airports=Airport.matches(text)
                if airports.isEmpty { ContentUnavailableView.search(text:text) }
                ForEach(airports) { a in
                    Button {choose(a);dismiss()} label:{AirportRow(a:a)}
                        .buttonStyle(.plain).accessibilityIdentifier("choose-"+a.code)
                }
            }.listStyle(.plain)
                .searchable(text:$text,placement:.navigationBarDrawer(displayMode:.always),prompt:"Airport, city or code")
                .autocorrectionDisabled().navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar {ToolbarItem(placement:.cancellationAction){Button("Cancel"){dismiss()}}}
        }
    }
}
