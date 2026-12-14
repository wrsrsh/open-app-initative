import SwiftUI

struct DetailTitle:View {
    let t:Trip
    let close:()->Void
    var body:some View {
        HStack(spacing:9) {
            AirlineMark(flight:t.flight).scaleEffect(1.25).padding(.trailing,4)
            VStack(alignment:.leading,spacing:2) {
                Text(t.flight+"   ·   "+t.from.time(t.departure,pattern:"EEE, MMM d").uppercased())
                    .font(.system(size:12,weight:.bold,design:.rounded)).foregroundStyle(.secondary)
                Text(t.route).font(.system(size:20,weight:.bold,design:.rounded))
                    .lineLimit(1).minimumScaleFactor(0.72)
            }
            Spacer(minLength:6)
            Button(action:close){
                Image(systemName:"xmark").font(.system(size:14,weight:.bold)).frame(width:35,height:35)
                    .background(Color.flightBackground,in:Circle())
            }.accessibilityLabel("Close flight").accessibilityIdentifier("detail-close")
        }.foregroundStyle(.primary).padding(.top,22).padding(.horizontal,19).padding(.bottom,12)
    }
}
struct FlightDetails:View {
    @EnvironmentObject var library:FlightLibrary
    let t:Trip
    let open:(FlightSheet)->Void
    let select:(Trip)->Void
    let remove:(Trip)->Void
    @State private var calendar=false
    @State private var planning=false
    @State private var surfaces = false
    @State private var transfer: Trip?
    @State private var sharing: FlightBrief?
    @State private var revealBooking=false
    @State private var report=false
    @State private var timeline=false
    @State private var aircraft=false
    var phase:FlightPhase { t.phase(at:library.now) }
    var sourceCaption:String {
        switch t.source {
        case .manual: return "Manual itinerary · times based on your entry"
        case .calendar: return "Calendar import · schedule only"
        case .example: return "Sample itinerary · illustrative times"
        case .provider: return "Aviationstack" + (t.refreshed.map{" · updated "+$0.formatted(date:.abbreviated,time:.shortened)} ?? "")
        }
    }
    var body:some View {
        VStack(spacing:0){
            ScrollView {
                VStack(alignment:.leading,spacing:17){
                    if phase == .scheduled {
                        scheduled
                    } else {
                        status
                        airportBlock(departure:true)
                        rule
                        airportBlock(departure:false)
                    }
                    if let next=library.nextLeg(t){ connection(to:next) }
                    Button { report = true } label: {
                        HStack(spacing: 10) {
                            Label(sourceCaption, systemImage: t.source == .example ? "circle.dotted" : "clock")
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.font(.caption).foregroundStyle(.secondary).contentShape(Rectangle())
                    }.accessibilityIdentifier("status-about")
                    if phase == .aloft { progress }
                    booking
                    if canPlan {
                        Button { planning = true } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "figure.walk").font(.title2)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("Time to Leave").font(.headline)
                                    if let plan = library.archive.plans?[t.id] {
                                        Text(library.preferences.clock(plan.leave(before: t.takeoff), at: t.from) +
                                             " · " + duration(plan.total) + " before departure")
                                            .font(.subheadline).foregroundStyle(.secondary)
                                    } else {
                                        Text("Plan your drive and time at the airport").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Image(systemName: "airplane.circle.fill").font(.title).foregroundStyle(.white, Color.flightBlue)
                            }.padding(16).background(Color.flightBackground, in: RoundedRectangle(cornerRadius: 18))
                        }.buttonStyle(.plain).accessibilityIdentifier("open-plan")
                    }
                    tail
                    Button {timeline=true} label:{
                        HStack {
                            Label("Flight timeline",systemImage:"list.bullet.below.rectangle")
                            Spacer(); Image(systemName:"chevron.right")
                        }.font(.headline).padding(16)
                            .background(Color.flightBackground,in:.rect(cornerRadius:19))
                    }.accessibilityIdentifier("timeline")
                    Text("Check gate, boarding and connection details with the airline. Time-based progress is an estimate.")
                        .foregroundStyle(.secondary).font(.footnote)
                }.padding(.horizontal,18).padding(.top,4).padding(.bottom,15)
            }
            toolbar
        }
        .sheet(item:$sharing){FlightShare(brief:$0)}
        .sheet(isPresented:$calendar){CalendarExport(trip:t)}
        .sheet(isPresented:$surfaces){FlightSurfacePanel(surfaces: library.surfaces, id: t.id)}
        .sheet(isPresented:$planning) {
            DeparturePlanner(trip: t, plan: library.archive.plans?[t.id] ?? DeparturePlan())
        }
        .sheet(isPresented:$report){FlightReportPanel(id:t.id)}
        .sheet(isPresented:$timeline){Chronology(trip:t)}
        .sheet(item: $transfer) { ConnectionPanel(inbound: t, next: $0, open: select) }
        .sheet(isPresented:$aircraft){AircraftPage(trip:t)}
        .onDisappear { revealBooking = false }
    }
    private var canPlan: Bool { [.scheduled, .late, .boarding].contains(phase) && !t.isFriend }
    private var scheduled: some View {
        VStack(spacing: 14) {
            ScrollView(.horizontal,showsIndicators:false) {
                HStack(spacing:7) {
                    Button { sharing = FlightBrief(visible: [t], title: t.flight) } label: { Label("Share",systemImage:"square.and.arrow.up") }
                        .accessibilityIdentifier("flight.share.quick")
                        .foregroundStyle(.white).padding(.horizontal,13).frame(height:35)
                        .background(Color.flightBlue,in:Capsule())
                    Button { open(.move(t)) } label: {
                        Label(t.isFriend ? t.friend : "My Flights",systemImage:"person.fill")
                            .padding(.horizontal,11).frame(height:35).background(Color.flightBackground,in:Capsule())
                    }
                    Button { open(.alternatives(t)) } label: {
                        Label("Alternatives",systemImage:"arrow.triangle.branch")
                            .padding(.horizontal,11).frame(height:35).background(Color.flightBackground,in:Capsule())
                    }.accessibilityIdentifier("alternatives")
                }.font(.system(size:14,weight:.semibold)).buttonStyle(.plain)
            }
            Divider()
            HStack {
                Text("Gate Departure " + t.description(at:library.now))
                    .font(.system(size:19,weight:.bold,design:.rounded)).foregroundStyle(Color.flightGreen)
                    .lineLimit(1).minimumScaleFactor(0.72)
                Spacer()
                if !t.gate.isEmpty { badge("arrow.up.right",t.gate) }
            }
            Divider()
            scheduledRow(t.from,time:t.takeoff,terminal:t.terminal)
            rule
            scheduledRow(t.to,time:t.touchdown,terminal:t.arrivalTerminal)
        }
    }
    private func scheduledRow(_ place: Airport, time: Date, terminal: String) -> some View {
        let departing = place.code == t.origin
        return VStack(spacing:5) {
            HStack(alignment:.firstTextBaseline) {
                Button { open(.airport(place)) } label: {
                    HStack(spacing:5) {
                        Image(systemName:departing ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                            .font(.headline).foregroundStyle(Color.flightGreen)
                        Text(place.code).font(.system(size:35,weight:.bold,design:.rounded))
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("airport-"+place.code)
                Spacer()
                Text(library.preferences.clock(time,at:place))
                    .font(.system(size:32,weight:.semibold,design:.rounded)).foregroundStyle(Color.flightGreen)
            }
            HStack {
                Text(place.name).lineLimit(1).truncationMode(.tail)
                Spacer(minLength:12)
                Text(departing ? "On Time" : (t.arrivalDelay == 0 ? "On Time" : "\(abs(t.arrivalDelay))m \(t.arrivalDelay > 0 ? "late":"early")"))
                    .foregroundStyle(!departing && t.arrivalDelay > 0 ? Color.red : Color.flightGreen)
            }.font(.subheadline.weight(.semibold))
            HStack {
                Text(terminal.isEmpty ? "Terminal unavailable" : "Terminal \(terminal)")
                if !departing && !t.exitGate.isEmpty {Text("· Gate \(t.exitGate)")}
                Spacer()
                Text(place.time(time,pattern:"EEE d MMM · z"))
            }.font(.caption).foregroundStyle(.secondary)
        }.minimumScaleFactor(0.7)
    }
    private var status:some View {
        HStack(alignment:.top,spacing:11) {
            Image(systemName:phase == .late || phase == .cancelled ? "exclamationmark.circle.fill" : "airplane.circle.fill")
                .font(.title2).foregroundStyle(phase.color)
            VStack(alignment:.leading,spacing:4) {
                Text(phase == .scheduled ? "Gate departure "+t.description(at:library.now).lowercased() : t.description(at:library.now))
                    .font(.system(size:16,weight:.bold,design:.rounded)).foregroundStyle(phase.color)
                if phase == .late {
                    Text("Scheduled for \(library.preferences.clock(t.departure,at:t.from)). The current departure is \(t.delay) minutes later.").font(.footnote)
                } else if phase == .cancelled || phase == .diverted {
                    Text("Contact the airline for an updated itinerary.").font(.footnote)
                } else {
                    Text(t.isFriend ? "\(t.friend) · \(t.airline)" : "\(t.airline) · \(t.aircraft.isEmpty ? t.compact : t.aircraft)")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength:0)
        }.padding(13).background(phase.color.opacity(0.08),in:.rect(cornerRadius:14))
    }
    private func airportBlock(departure:Bool)->some View {
        let place=departure ? t.from : t.to
        let initial=departure ? t.departure : t.arrival
        let updated=departure ? t.takeoff : t.touchdown
        let terminal=departure ? t.terminal : t.arrivalTerminal
        let gate=departure ? t.gate : t.exitGate
        let diff=departure ? t.delay : t.arrivalDelay
        let isCancelled=phase == .cancelled
        return VStack(alignment:.leading,spacing:5){
            Button { open(.airport(place)) } label: {
                HStack(spacing:5) {
                    Image(systemName:departure ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                    Text("\(place.code) · \(place.name)").font(.system(size:14,weight:.bold,design:.rounded)).lineLimit(1)
                    Image(systemName:"chevron.right").font(.caption2.bold()).foregroundStyle(.secondary)
                }.foregroundStyle(.primary)
            }.buttonStyle(.plain).accessibilityIdentifier("airport-"+place.code)
            HStack(alignment:.center,spacing:5) {
                Text(library.preferences.clock(updated,at:place))
                    .font(.system(size:36,weight:.semibold,design:.rounded))
                    .foregroundStyle(isCancelled ? .red : Color.flightGreen)
                    .strikethrough(isCancelled)
                    .accessibilityLabel(place.city + (terminal.isEmpty ? "" : ", Terminal " + terminal) + ", " + library.preferences.clock(updated,at:place))
                if diff != 0 {
                    Text(library.preferences.clock(initial,at:place)).font(.footnote).strikethrough().foregroundStyle(.secondary)
                }
                Spacer(minLength:3)
                if !departure && !t.baggage.isEmpty { badge("suitcase.fill",t.baggage) }
                if !gate.isEmpty { badge("arrow.up.right",gate) }
            }.lineLimit(1).minimumScaleFactor(0.67)
            HStack {
                if diff != 0 {Text(diff>0 ? "\(diff)m late" : "\(-diff)m early").foregroundStyle(diff>0 ? .red : Color.flightGreen).bold()}
                Text(place.time(updated,pattern:"EEE d MMM · z"))
                Spacer()
                Text(terminal.isEmpty ? "Terminal —" : "Terminal \(terminal)")
            }.font(.caption.weight(.medium)).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.78)
        }.padding(.horizontal,3)
    }
    private func badge(_ symbol:String,_ text:String)->some View {
        HStack(spacing:3) {Image(systemName:symbol).font(.subheadline);Text(text)}
            .font(.system(size:20,weight:.bold,design:.rounded)).foregroundStyle(.black)
            .padding(.vertical,5).padding(.horizontal,7)
            .background(Color.runway,in:.rect(cornerRadius:9))
    }
    private var rule:some View {
        HStack(spacing:6){
            Image(systemName:"clock")
            Text(duration(t.scheduledMinutes)+" · "+library.preferences.distance(t.miles))
                .lineLimit(1)
            Rectangle().frame(height:0.6).foregroundStyle(.tertiary)
        }.font(.caption.weight(.medium)).foregroundStyle(.secondary)
    }
    private var progress:some View {
        VStack(alignment:.leading,spacing:9){
            let portion=t.portion(library.now)
            HStack {
                Text(t.hasPosition(at:library.now) ? "Last reported position" : "Scheduled progress").font(.headline)
                Spacer()
                Text(portion.formatted(.percent.precision(.fractionLength(0)))).font(.subheadline.bold())
            }
            ProgressView(value:portion).tint(.flightBlue)
            HStack {
                if t.hasPosition(at:library.now),let alt=t.altitude { Text("\(Int(alt*3.28084).formatted()) ft") }
                if t.hasPosition(at:library.now),let speed=t.speed{Text("\(Int(speed)) km/h")}
                if !t.hasPosition(at:library.now) {Text("Plane position estimated along the route.")}
            }.font(.caption).foregroundStyle(.secondary)
        }.padding(15).background(Color.flightBackground,in:.rect(cornerRadius:17))
    }
    private func connection(to next:Trip)->some View {
        let minutes=Int(next.takeoff.timeIntervalSince(t.touchdown)/60)
        return Button{ transfer = next } label:{
            VStack(alignment:.leading,spacing:8) {
                HStack {
                    Image(systemName:"point.topleft.down.to.point.bottomright.curvepath")
                    Text((FlightStop.kind(t, next)?.rawValue ?? "Stop") + " at " + t.destination).bold()
                    Spacer()
                    Image(systemName:"chevron.right")
                }
                Text(minutes<0 ? "Overlapping schedules" : duration(minutes)+" between flights")
                    .font(.title3.bold()).foregroundStyle(minutes<0 ? .orange : Color.primary)
                Text("\(next.flight) to \(next.to.city) · Gate \(next.gate.isEmpty ? "—" : next.gate)").font(.subheadline)
                Text("This is the time between the listed gate times. Allow for deplaning, transfers and boarding cutoffs.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding(15).background(Color.flightBackground,in:.rect(cornerRadius:17))
        }.buttonStyle(.plain).accessibilityIdentifier("connection")
    }
    private var booking:some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                Text(t.isFriend ? "Traveler details" : "My booking").font(.headline)
                Spacer()
                Button("Edit"){open(.edit(t))}.accessibilityIdentifier("edit-booking")
            }
            if t.isFriend {LabeledContent("Traveler",value:t.friend)}
            LabeledContent("Seat",value:t.seat.isEmpty ? "Add seat" : t.seat).accessibilityIdentifier("booking.seat")
            if !t.cabin.isEmpty { LabeledContent("Cabin",value:t.cabin) }
            if !t.booking.isEmpty {
                LabeledContent("Confirmation") {
                    Button(revealBooking ? t.booking : "••••••"){revealBooking.toggle()}
                        .accessibilityIdentifier("booking.reveal")
                }
            }
            if !t.note.isEmpty { Divider();Text(t.note).textSelection(.enabled) }
        }.font(.subheadline).padding(16).background(Color.flightBackground,in:.rect(cornerRadius:18))
    }
    private var tail:some View {
        Button{ aircraft=true } label:{
            HStack(spacing:13) {
                Image(systemName:"airplane").font(.largeTitle).foregroundStyle(Color.flightBlue)
                VStack(alignment:.leading,spacing:4) {
                    Text(t.aircraft.isEmpty ? "Aircraft" : t.aircraft).font(.headline)
                    Text(t.tail.isEmpty ? "Registration unavailable" : t.tail).font(.footnote).foregroundStyle(.secondary)
                }
                Spacer();Image(systemName:"chevron.right").foregroundStyle(.tertiary)
            }.padding(16).background(Color.flightBackground,in:.rect(cornerRadius:18))
        }.buttonStyle(.plain).accessibilityIdentifier("aircraft")
    }
    private var toolbar:some View {
        HStack(spacing:13){
            Menu {
                Button("Edit flight",systemImage:"pencil"){open(.edit(t))}
                Button("Flight updates",systemImage:"arrow.clockwise"){report=true}
                Button("Flight widgets",systemImage:"rectangle.3.group"){surfaces=true}
                if canPlan { Button("Time to Leave", systemImage:"figure.walk"){planning = true} }
                Button("Change traveler",systemImage:"person.crop.circle"){open(.move(t))}
                Button("Add to Calendar",systemImage:"calendar.badge.plus"){calendar=true}
                Button("Remove flight",systemImage:"trash",role:.destructive){remove(t)}
            } label:{Image(systemName:"ellipsis").frame(width:42,height:42).background(Color.flightBackground,in:Circle())}
                .accessibilityIdentifier("detail-actions").accessibilityLabel("Flight actions")
            Menu {
                ForEach(["All","Basics","Off"],id:\.self) { level in
                    Button(level,systemImage:t.alertLevel == level ? "checkmark" : "bell"){
                        var updated=t;updated.alertLevel=level;library.save(updated)
                    }
                }
                if !library.preferences.notifications {
                    Button("Enable device reminders"){open(.settings)}
                }
            } label:{Image(systemName:t.alertLevel=="Off" ? "bell.slash" : "bell").frame(width:42,height:42).background(Color.flightBackground,in:Circle())}
                .accessibilityLabel("Reminders").accessibilityIdentifier("alert-options")
            Spacer()
            Button { sharing = FlightBrief(visible: [t], title: t.flight) } label: {Label("Share",systemImage:"square.and.arrow.up").fontWeight(.semibold)}
                .accessibilityIdentifier("flight.share")
                .buttonStyle(.borderedProminent).controlSize(.large)
        }.foregroundStyle(.primary).padding(.horizontal,17).padding(.vertical,12).padding(.bottom,3)
            .background(.ultraThinMaterial)
    }
}

struct Chronology: View {
    @Environment(\.dismiss) var dismiss
    let trip: Trip

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    Label(trip.flight + "  ·  " + trip.compact, systemImage: "airplane")
                        .font(.headline)
                    FlightTimetable(trip: trip)
                    Text("Taxi, takeoff and landing times are omitted when the itinerary only supplies gate times.")
                        .font(.footnote).foregroundStyle(.secondary)
                }.padding(18)
            }
            .background(Color.flightBackground.ignoresSafeArea())
            .navigationTitle("Flight timeline").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct AircraftPage: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library: FlightLibrary
    let trip: Trip

    private var matches: [Trip] {
        guard !trip.tail.isEmpty else { return [] }
        return library.sorted.filter {
            $0.id != trip.id && $0.tail.caseInsensitiveCompare(trip.tail) == .orderedSame
        }.reversed()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(alignment: .leading, spacing: 11) {
                        Text(trip.aircraft.isEmpty ? "Aircraft unknown" : trip.aircraft)
                            .font(.title2.weight(.bold)).accessibilityIdentifier("aircraft.model")
                        AirframeIllustration()
                        HStack {
                            field("Registration", value: trip.tail.isEmpty ? "Unavailable" : trip.tail)
                            Spacer()
                            field("Service", value: trip.flight)
                            Spacer()
                            field("Source", value: source)
                        }
                    }.padding(18).background(Color.surface, in: RoundedRectangle(cornerRadius: 20))
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Where’s My Plane?").font(.title3.bold())
                        if trip.tail.isEmpty {
                            Text("No registration has been assigned in this itinerary.").foregroundStyle(.secondary)
                        } else if matches.isEmpty {
                            Text("No other flights in your library have this registration.")
                                .foregroundStyle(.secondary).accessibilityIdentifier("aircraft.none")
                        } else {
                            Text("Other flights with this registration in your library").foregroundStyle(.secondary)
                            ForEach(matches) { item in
                                Divider()
                                HStack(spacing: 11) {
                                    Image(systemName: "circle.circle").font(.subheadline).foregroundStyle(.secondary)
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(item.route).font(.subheadline.weight(.semibold))
                                        Text(item.flight + "  ·  " + item.compact)
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Text(item.from.time(item.departure, pattern: "d MMM yyyy")).font(.caption)
                                }.accessibilityIdentifier("aircraft.match." + item.flight)
                            }
                        }
                        Text("Registration matches do not confirm an inbound flight or its delay. Assignments can change.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }.font(.subheadline).padding(18).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.surface, in: RoundedRectangle(cornerRadius: 20))
                    FlightTimetable(trip: trip)
                }.padding(18)
            }
            .background(Color.flightBackground.ignoresSafeArea())
            .navigationTitle(trip.compact).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var source: String {
        switch trip.source {
        case .manual: "Manual"
        case .example: "Sample"
        case .calendar: "Calendar"
        case .provider: "Provider"
        }
    }

    private func field(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.medium))
        }.lineLimit(1).minimumScaleFactor(0.72)
    }
}
