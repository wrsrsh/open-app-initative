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
extension FlightPhase {
    var actionsAboveClocks: Bool { self == .scheduled || self == .landed }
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
    @State private var revealBooking = false
    @Environment(\.scenePhase) private var scenePhase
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
            if phase.actionsAboveClocks {
                quickFlightActions.padding(.horizontal, 14).padding(.bottom, 6)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:17){
                    FlightClockCard(trip: t) { open(.airport($0)) }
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
            if !phase.actionsAboveClocks { toolbar }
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
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { revealBooking = false }
        }
        .onChange(of: t.booking) { revealBooking = false }
    }
    private var canPlan: Bool { [.scheduled, .late, .boarding].contains(phase) && !t.isFriend }
    private var quickFlightActions: some View {
        HStack(spacing: 5) {
            Button { showBrief() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.arrow.up")
                    Text("Share")
                }.padding(.horizontal, 10).frame(height: 35)
                    .foregroundStyle(.white).background(Color.flightBlue, in: Capsule())
            }
            .accessibilityIdentifier("flight.share")
            .fixedSize()
            if phase == .scheduled {
                Button { open(.move(t)) } label: {
                    pill(t.isFriend ? t.travelerLabel : "My Flight", icon: "person.fill")
                }
                .accessibilityIdentifier("flight.traveler").accessibilityLabel(t.travelerLabel)
                Button { open(.alternatives(t)) } label: {
                    pill("Alternatives", icon: "arrow.triangle.branch")
                }
                .accessibilityLabel("Alternatives").accessibilityIdentifier("alternatives")
                reminders
                flightActions
            } else {
                flightActions
                Spacer(minLength: 0)
                reminders
            }
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Color.primary)
        .frame(minHeight: 42)
        .buttonStyle(.plain)
    }

    private func pill(_ title: String, icon: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold))
            Text(title).lineLimit(1).minimumScaleFactor(0.78)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, minHeight: 35)
        .background(Color.flightBackground.opacity(0.38), in: Capsule())
        .overlay(Capsule().stroke(Color.secondary.opacity(0.18), lineWidth: 0.7))
        .contentShape(Capsule())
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
            let day = FlightDay(t, at: library.now)
            HStack {
                Text(duration(day.elapsed) + " elapsed")
                Spacer()
                Text(duration(day.remaining) + " left")
            }.font(.footnote.weight(.medium)).monospacedDigit()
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
    private func showBrief() {
        revealBooking = false
        sharing = FlightBrief(visible: [t], title: t.flight)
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
                HStack(spacing: 8) {
                    Text("Confirmation")
                    Spacer()
                    if revealBooking {
                        Text(verbatim: t.booking)
                            .font(.system(.subheadline, design: .monospaced))
                            .textSelection(.disabled)
                            .privacySensitive()
                            .accessibilityIdentifier("booking.code")
                    } else {
                        Text(verbatim: "••••••")
                            .font(.system(.subheadline, design: .monospaced))
                            .accessibilityLabel("Confirmation code hidden")
                            .accessibilityIdentifier("booking.concealed")
                    }
                    Button {
                        revealBooking.toggle()
                    } label: {
                        Image(systemName: revealBooking ? "eye.slash" : "eye")
                            .font(.body)
                            .foregroundStyle(Color.flightBlue)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(revealBooking ? "Hide confirmation code" : "Show confirmation code")
                    .accessibilityValue(revealBooking ? "Visible" : "Hidden")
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
    private var flightActions: some View {
        Menu {
            Button("Edit flight", systemImage: "pencil") { open(.edit(t)) }
            Button("Flight updates", systemImage: "arrow.clockwise") { report = true }
            Button("Flight widgets", systemImage: "rectangle.3.group") { surfaces = true }
            if canPlan { Button("Time to Leave", systemImage: "figure.walk") { planning = true } }
            Button("Change traveler", systemImage: "person.crop.circle") { open(.move(t)) }
            Button("Add to Calendar", systemImage: "calendar.badge.plus") { calendar = true }
            Button("Remove flight", systemImage: "trash", role: .destructive) { remove(t) }
        } label: {
            if phase == .landed {
                Label("More", systemImage: "ellipsis").padding(.horizontal, 12).frame(height: 35)
                    .background(Color.flightBackground.opacity(0.45), in: Capsule())
                    .overlay(Capsule().stroke(Color.secondary.opacity(0.18), lineWidth: 0.7))
            } else {
                menuIcon("ellipsis")
            }
        }
        .accessibilityIdentifier("detail-actions").accessibilityLabel("Flight actions")
    }

    private func menuIcon(_ symbol: String) -> some View {
        let side: CGFloat = phase.actionsAboveClocks ? 35 : 42
        return Image(systemName: symbol)
            .frame(width: side, height: side)
            .background(Color.flightBackground, in: Circle())
            .frame(height: 42).contentShape(Rectangle())
    }

    private var reminders: some View {
        Menu {
            ForEach(t.isFriend ? ["All", "Basics", "Arrival only", "Off"] : ["All", "Basics", "Off"], id: \.self) { level in
                Button(level, systemImage: t.alertLevel == level ? "checkmark" : "bell") {
                    var updated = t
                    updated.alertLevel = level
                    library.save(updated)
                }
            }
            if !library.preferences.notifications {
                Button("Enable device reminders") { open(.settings) }
            }
        } label: {
            menuIcon(t.alertLevel == "Off" ? "bell.slash" : "bell")
        }
        .accessibilityLabel("Reminders").accessibilityValue(t.alertLevel).accessibilityIdentifier("alert-options")
    }

    private var toolbar:some View {
        HStack(spacing:13){
            flightActions
            reminders
            Spacer()
            Button { showBrief() } label: {Label("Share",systemImage:"square.and.arrow.up").fontWeight(.semibold)}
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
    private let original: Trip
    @State private var editing = false
    private var trip: Trip { library.trip(original.id) ?? original }

    init(trip: Trip) { original = trip }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(alignment: .leading, spacing: 11) {
                        Text(trip.aircraft.isEmpty ? "Aircraft unknown" : trip.aircraft)
                            .font(.title2.weight(.bold)).accessibilityIdentifier("aircraft.model")
                        AirframeIllustration(type: trip.aircraft)
                        HStack {
                            field("Registration", value: trip.tail.isEmpty ? "Unavailable" : trip.tail)
                                .accessibilityElement(children: .combine).accessibilityIdentifier("aircraft.tail")
                            Spacer()
                            field("Service", value: trip.flight)
                            Spacer()
                            field("Source", value: source)
                        }
                        Divider()
                        HStack(spacing: 8) {
                            if let previous = trip.previousTail {
                                Text("Previously " + previous).font(.footnote).foregroundStyle(.secondary)
                                    .accessibilityIdentifier("aircraft.previous")
                            }
                            Spacer(minLength: 0)
                            Button("Edit registration", systemImage: "pencil") { editing = true }
                                .font(.subheadline.weight(.medium)).accessibilityIdentifier("aircraft.edit-tail")
                        }
                    }.padding(18).background(Color.surface, in: RoundedRectangle(cornerRadius: 20))
                    AircraftMatchSummary(assignment: AircraftAssignment(trip: trip, library: library.archive.trips))
                    FlightTimetable(trip: trip)
                }.padding(18)
            }
            .background(Color.flightBackground.ignoresSafeArea())
            .navigationTitle(trip.compact).navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $editing) { AircraftRegistrationEditor(trip: trip) }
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
