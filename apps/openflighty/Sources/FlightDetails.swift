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
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }.accessibilityLabel("Close flight").accessibilityIdentifier("detail-close")
        }.foregroundStyle(.primary).padding(.top,17).padding(.horizontal,16).padding(.bottom,8)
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
    @Binding var sharing: FlightBrief?
    @State private var revealBooking = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var report=false
    @State private var timeline=false
    @State private var arrivals=false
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
                quickFlightActions.padding(.horizontal, 12).padding(.bottom, 6)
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
                    Button { arrivals = true } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "chart.bar.xaxis")
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Arrival History").font(.headline)
                                Text("Last 60 days · " + (t.source == .example ? "Sample flights" : "My flights"))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.padding(16)
                            .background(Color.flightBackground, in: .rect(cornerRadius: 19))
                    }.accessibilityIdentifier("history.open")
                    Text("Check gate, boarding and connection details with the airline. Time-based progress is an estimate.")
                        .foregroundStyle(.secondary).font(.footnote)
                }.padding(.horizontal,18).padding(.top,4).padding(.bottom, phase.actionsAboveClocks ? 34 : 15)
            }
            if !phase.actionsAboveClocks { toolbar }
        }
        .onChange(of: sharing?.id) { _, _ in revealBooking = false }
        .sheet(isPresented:$calendar){CalendarExport(trip:t)}
        .sheet(isPresented:$surfaces){FlightSurfacePanel(surfaces: library.surfaces, id: t.id)}
        .sheet(isPresented:$planning) {
            DeparturePlanner(trip: t, plan: library.archive.plans?[t.id] ?? DeparturePlan())
        }
        .sheet(isPresented:$report){FlightReportPanel(id:t.id)}
        .sheet(isPresented:$timeline){Chronology(trip:t)}
        .sheet(isPresented: $arrivals) { ArrivalHistoryPanel(trip: t) }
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
        GeometryReader { proxy in
            let layout = FlightActionLayout(available: proxy.size.width)
            if layout.width > proxy.size.width {
                ScrollView(.horizontal, showsIndicators: false) { actions(layout) }
            } else {
                actions(layout)
            }
        }
        .frame(height: FlightActionLayout.target)
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Color.primary)
        .buttonStyle(.plain)
    }

    private func actions(_ layout: FlightActionLayout) -> some View {
        HStack(spacing: FlightActionLayout.gap) {
            Button { showBrief() } label: {
                pill("Share", icon: "square.and.arrow.up",
                     width: phase == .scheduled ? layout.share : 82, primary: true)
            }
            .accessibilityIdentifier("flight.share")
            .accessibilityLabel("Share")
            .accessibilityHint("Preview a snapshot of the route and times. Booking details stay private.")
            if phase == .scheduled {
                Button { open(.move(t)) } label: {
                    pill(t.isFriend ? t.travelerLabel : "My Flight", icon: "person.fill", width: layout.traveler)
                }
                .accessibilityIdentifier("flight.traveler").accessibilityLabel(t.travelerLabel)
                Button { open(.alternatives(t)) } label: {
                    pill("Alternatives", icon: "arrow.triangle.branch", width: layout.alternatives)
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
        .frame(width: layout.width, height: FlightActionLayout.target)
    }

    private func pill(_ title: String, icon: String, width: CGFloat, primary: Bool = false) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                Text(title)
            }.fixedSize()
            Text(title).fixedSize()
            Image(systemName: icon).font(.system(size: 15, weight: .semibold))
        }
        .padding(.horizontal, 6)
        .frame(width: width, height: 35)
        .foregroundStyle(primary ? Color.white : .primary)
        .background(primary ? Color.flightBlue : Color.flightBackground.opacity(0.38), in: Capsule())
        .overlay(Capsule().stroke(Color.secondary.opacity(primary ? 0 : 0.18), lineWidth: 0.7))
        .frame(height: FlightActionLayout.target)
        .contentShape(Rectangle())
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
                    .frame(height: FlightActionLayout.target).contentShape(Rectangle())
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
            .frame(width: FlightActionLayout.target, height: FlightActionLayout.target).contentShape(Rectangle())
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
        }.foregroundStyle(.primary).padding(.horizontal,17).padding(.vertical,12).padding(.bottom,12)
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
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject var library: FlightLibrary
    private let original: Trip
    @State private var editing = false
    private var trip: Trip { library.trip(original.id) ?? original }

    init(trip: Trip) { original = trip }

    var body: some View {
        let assignment = AircraftAssignment(trip: trip, library: library.archive.trips)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    profile(assignment)
                    if !assignment.matches.isEmpty { AircraftMatchSummary(assignment: assignment) }
                    FlightTimetable(trip: trip)
                }.padding(.horizontal, 16).padding(.vertical, 12)
            }
            .background(Color.surface.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $editing) { AircraftRegistrationEditor(trip: trip) }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 9) {
                        AirlineMark(flight: trip.flight)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(trip.flight + "  ·  " + trip.from.time(trip.departure, pattern: "EEE, d MMM").uppercased())
                                .font(.caption.weight(.bold)).foregroundStyle(.secondary)
                            Text(trip.route).font(.headline)
                        }
                    }
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("aircraft.route")
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func profile(_ assignment: AircraftAssignment) -> some View {
        let count = typeSize.isAccessibilitySize ? 1 : typeSize > .xLarge ? 2 : 3
        let columns = Array(repeating: GridItem(.flexible(), alignment: .leading), count: count)
        return VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 5) {
                Text(trip.aircraft.isEmpty ? "Aircraft unknown" : trip.aircraft)
                    .font(.title3.bold()).accessibilityIdentifier("aircraft.model")
                Spacer(minLength: 0)
                Button { editing = true } label: {
                    Image(systemName: "pencil").font(.callout.weight(.semibold))
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Edit registration").accessibilityIdentifier("aircraft.edit-tail")
            }
            AirframeIllustration(type: trip.aircraft, neutral: true)
                .padding(.top, -13)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 13) {
                field("Registration", trip.tail.isEmpty ? "Unavailable" : trip.tail, "tail")
                field("Service", trip.flight, "service")
                field("Source", source, "source")
                field("Airline", trip.airline.isEmpty ? "Unavailable" : trip.airline, "airline")
                field("Scheduled", duration(trip.scheduledMinutes), "duration")
                field("Distance", library.preferences.distance(trip.miles), "distance")
            }
            if let previous = trip.previousTail {
                Text("Previously " + previous).font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("aircraft.previous")
            }
            if trip.tail.isEmpty {
                Text("No aircraft registration is saved.").font(.footnote)
                    .foregroundStyle(.secondary).accessibilityIdentifier("aircraft.unassigned")
            } else if assignment.matches.isEmpty {
                Text("No other saved flights use this registration.").font(.footnote)
                    .foregroundStyle(.secondary).accessibilityIdentifier("aircraft.none")
            }
        }
        .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 14)
        .overlay { RoundedRectangle(cornerRadius: 15).stroke(Color.secondary.opacity(0.2), lineWidth: 0.75) }
    }

    private var source: String {
        switch trip.source {
        case .manual: "Manual"
        case .example: "Sample"
        case .calendar: "Calendar"
        case .provider: "Provider"
        }
    }

    private func field(_ title: String, _ value: String, _ id: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.footnote.weight(.medium)).foregroundStyle(.secondary)
            Text(value).font(.subheadline)
        }
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .minimumScaleFactor(0.75)
        .accessibilityElement(children: .combine).accessibilityIdentifier("aircraft." + id)
    }
}
