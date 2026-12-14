import SwiftUI

@main
struct OpenFlightyApp: App {
    @StateObject private var library = FlightLibrary()
    @Environment(\.scenePhase) private var scenePhase
    var body: some Scene {
        WindowGroup {
            Group {
                if let review = library.rescue { FlightRecoveryView(review: review) }
                else { FlightHome() }
            }
                .environmentObject(library)
                .preferredColorScheme(library.preferences.colorScheme)
                .tint(.flightBlue)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active && library.rescue == nil { library.refreshClock(); library.syncSurfaces(force: true) }
                }
                .task {
                    while !Task.isCancelled {
                        do { try await Task.sleep(for: .seconds(60)) } catch { return }
                        library.refreshClock()
                        if library.preferences.glanceID != nil { library.syncSurfaces(force: true) }
                    }
                }
                .alert("OpenFlighty",isPresented:Binding(get:{library.error != nil},set:{if !$0 {library.error=nil}})){
                    Button("OK") {library.error=nil}
                } message:{Text(library.error ?? "")}
        }
    }
}

enum FlightDesk:String, CaseIterable, Identifiable {
    case personal="My Flights", friends="Friends’ Flights", past="Past Flights", airports="Airports"
    var id:String { rawValue }
    var icon:String {
        switch self {
        case .personal: "airplane"
        case .friends: "person.2.fill"
        case .past: "clock.arrow.circlepath"
        case .airports: "building.2.crop.circle.fill"
        }
    }
}
enum FlightSheet:Identifiable {
    case search, alternatives(Trip), settings, weather, airport(Airport), edit(Trip), move(Trip), importEvents
    var id:String {
        switch self {
        case .search:"search"
        case .alternatives(let trip):"alternatives"+trip.id.uuidString
        case .settings:"settings"
        case .weather:"weather"
        case .airport(let a):a.code
        case .edit(let t):"edit"+t.id.uuidString
        case .move(let t):"move"+t.id.uuidString
        case .importEvents:"calendar"
        }
    }
}
struct FlightHome: View {
    @EnvironmentObject var library:FlightLibrary
    @State private var desk=FlightDesk.personal
    @State private var selectedID:UUID?
    @State private var sheet:FlightSheet?
    @State private var passportVisible = false
    @State private var passportExit: PassportDestination?
    @State private var sharing: FlightBrief?
    @State private var snap:CGFloat=0.575
    @GestureState private var displacement:CGFloat=0
    @State private var mapReset=0
    @State private var framing = FlightFraming.automatic
    @State private var weather=[String:StationReport]()
    @State private var friend:String?
    @State private var filter=""
    @State private var deleting:Trip?
    @State private var cancelSample=false
    @State private var keyVisible = false
    @Environment(\.accessibilityReduceMotion) private var reducedMotion
    @Environment(\.dynamicTypeSize) private var textSize
    private var selected:Trip? { selectedID.flatMap(library.trip) }
    private var names: [String] { library.roster.names }
    private var visible:[Trip] {
        switch desk {
        case .personal: return library.future + (library.preferences.showHistory ? library.history : [])
        case .past: return library.history.filter { t in
            filter.isEmpty || "\(t.flight) \(t.route) \(t.compact) \(t.airline)".localizedCaseInsensitiveContains(filter)
        }
        case .friends: return library.roster.active(friend)
        case .airports: return []
        }
    }
    private var airportPins: [Airport] {
        guard desk == .airports && selected == nil else { return [] }
        return library.preferences.favoriteAirports.compactMap { Airport.byCode[$0] }
    }
    private var mapped:[Trip] {
        if let t=selected {return [t]}
        return Array(visible.filter{$0.reportedPhase != .cancelled}.prefix(10))
    }
    private func restingHeight(for trip: Trip) -> CGFloat {
        trip.phase(at: library.now).actionsAboveClocks ? 0.555 : 0.64
    }

    private func present(_ t: Trip) {
        withAnimation(reducedMotion ? nil : .snappy) {
            selectedID = t.id
            snap = restingHeight(for: t)
        }
    }
    private func follow(_ trip: Trip, showDetails: Bool) {
        let saved = library.trip(trip.id) ?? trip
        let destination: FlightDesk = saved.isFriend ? .friends : saved.phase(at: library.now) == .landed ? .past : .personal
        sheet = nil
        friend = nil
        filter = ""
        desk = destination
        if showDetails { present(saved) }
        else { back() }
    }
    private func back() {
        withAnimation(reducedMotion ? nil : .snappy) { selectedID=nil; snap=0.575 }
    }
    private func change(_ next:FlightDesk) {
        withAnimation(reducedMotion ? nil : .snappy) {
            friend=nil;filter="";desk=next;selectedID=nil;snap=0.575
        }
    }
    /// Wait for the cover to finish dismissing before opening another
    /// sheet. This keeps the destination independent of animation timing.
    private func finishPassport() {
        guard let next = passportExit else { return }
        passportExit = nil
        switch next {
        case .personal: change(.personal)
        case .friends: change(.friends)
        case .search: sheet = .search
        case .profile: sheet = .settings
        case .passport: break
        }
    }

    private var restingStop: CGFloat {
        guard let selected else { return 0.575 }
        return restingHeight(for: selected)
    }
    private var stopName: String { snap < 0.3 ? "Collapsed" : snap > 0.8 ? "Expanded" : "Resting" }
    private func movePanel(to value: CGFloat) {
        withAnimation(reducedMotion ? nil : .spring(response: 0.42, dampingFraction: 0.86)) { snap = value }
    }
    private func drag(_ total:CGFloat)->some Gesture {
        DragGesture(minimumDistance:7,coordinateSpace:.global).updating($displacement) { event,state,_ in
            state = -event.translation.height
        }.onEnded { event in
            let predicted=snap - event.predictedEndTranslation.height/total
            let options: [CGFloat] = [0.18, restingStop, 0.92]
            withAnimation(reducedMotion ? nil : .spring(response:0.42,dampingFraction:0.86)) {
                snap=options.min{ abs($0-predicted)<abs($1-predicted) } ?? 0.575
            }
        }
    }
    var body:some View {
        GeometryReader { geo in
            let h=geo.size.height
            let height=min(h*0.92,max(130,h*snap+displacement))
            let inset: CGFloat = selected != nil && geo.size.width < 620 ? 0 : 8
            let radius: CGFloat = inset == 0 ? 24 : 36
            let panel = UnevenRoundedRectangle(topLeadingRadius: radius, bottomLeadingRadius: inset == 0 ? 0 : radius,
                                               bottomTrailingRadius: inset == 0 ? 0 : radius, topTrailingRadius: radius)
            ZStack(alignment:.bottom) {
                let exposed=max(140,h-height)
                let base = library.preferences.atlas.placement(for: selected, at: library.now, framing: framing)
                let density = desk == .past && selected == nil ? FlightDensity(visible) : nil
                let water=base.style.hasDarkWater ? Color(red:0.03,green:0.09,blue:0.17):Color(red:0.24,green:0.66,blue:0.89)
                LinearGradient(colors:[water,water.opacity(0.68),Color(uiColor:.systemGray3)],startPoint:.top,endPoint:.bottom)
                TimelineView(.periodic(from:.now,by:60)) { _ in
                    let routes = density?.routes ?? mapped
                    let placement = library.preferences.atlas.placement(for: selected, at: library.now, framing: framing)
                    if placement.style == .globe {
                        FlightGlobe(trips: routes, stations: airportPins, date: library.now, weather: weatherLabels,
                                    density: density, airportTapped: { sheet = .airport($0) }, planeTapped: present)
                            .id("\(mapReset)-\(desk.rawValue)-\(routes.map(\.id))-\(airportPins.map(\.code))")
                    } else {
                        RouteMap(trips: routes, style: placement.style, date: library.now, focus: placement.focus,
                                 weather: weatherLabels, reset: mapReset, bottom: 0,
                                 airportTapped: { sheet = .airport($0) }, planeTapped: present,
                                 density: density, stations: airportPins)
                    }
                }
                // Make the actual viewport match the interactive part of the map.
                // A full-height portrait map cannot zoom far enough out to frame
                // a Pacific arc when most of its height is hidden by the sheet.
                .frame(width:geo.size.width,height:exposed)
                .clipped()
                .frame(maxHeight:.infinity,alignment:.top)
                if height < h * 0.82 && h - height >= 176 {
                    tools.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(.top, min(61, exposed - 150)).padding(.trailing, 15)
                }
                VStack(spacing:0) {
                    Group {
                        if let selected {
                            DetailTitle(t:selected,close:back)
                        } else { topBar }
                    }
                    .contentShape(Rectangle())
                    .simultaneousGesture(drag(h))
                    .accessibilityAction(named:"Expand") { snap=0.92 }
                    .accessibilityAction(named:"Collapse") { snap=0.18 }
                    if let selected {
                        FlightDetails(t:selected,open:{sheet=$0},select:present,remove:{deleting=$0}, sharing: $sharing)
                            .id(selected.id)
                    } else {
                        board(restingHeight: h * 0.575)
                    }
                }
                .frame(width: geo.size.width - 2 * inset, height: height - inset, alignment: .top)
                .background(Color(uiColor: .systemBackground), in: panel)
                .clipShape(panel)
                .shadow(color:.black.opacity(0.13),radius:13,y:3)
                .padding(.bottom, inset)
                .overlay(alignment:.top) {
                    Capsule().fill(Color.secondary.opacity(0.28)).frame(width:38,height:4)
                        .padding(.top,7).frame(width:130,height:22,alignment:.top)
                        .contentShape(Rectangle()).gesture(drag(h))
                        .onTapGesture { movePanel(to: snap > 0.8 ? restingStop : 0.92) }
                        .accessibilityElement()
                        .accessibilityLabel("Resize panel")
                        .accessibilityValue(stopName)
                        .accessibilityIdentifier("panel.handle")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { movePanel(to: snap > 0.8 ? restingStop : 0.92) }
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: movePanel(to: snap < 0.3 ? restingStop : 0.92)
                            case .decrement: movePanel(to: snap > 0.8 ? restingStop : 0.18)
                            @unknown default: break
                            }
                        }
                        .accessibilityAction(named: "Collapse") { movePanel(to: 0.18) }
                        .accessibilityAction(named: "Restore") { movePanel(to: restingStop) }
                        .accessibilityAction(named: "Expand") { movePanel(to: 0.92) }
                }
                if let selected, exposed >= 265, snap > 0.3, !textSize.isAccessibilitySize,
                   FlightBrief.offersTip(for: selected, at: library.now, focus: base.focus,
                                         dismissed: library.preferences.dismissedShareTip == true) {
                    DepartureShareTip {
                        sharing = FlightBrief(visible: [selected], title: selected.flight)
                    } dismiss: {
                        library.preferences.dismissedShareTip = true
                    }
                    .frame(maxWidth: 455)
                    .padding(.leading, 16)
                    .padding(.trailing, exposed < 350 ? 72 : 16)
                    .padding(.bottom, height + 12)
                }
            }
        }
        .ignoresSafeArea()
        .sheet(item:$sheet) { modal in modalContent(modal) }
        .fullScreenCover(isPresented: $passportVisible, onDismiss: finishPassport) {
            Passport(onSelect: { trip in
                passportVisible = false
                present(trip)
            }, onNavigate: { next in
                passportExit = next
                passportVisible = false
            })
        }
        .onChange(of: selectedID) { _, _ in framing = .automatic }
        .onChange(of: library.preferences.atlas) { _, _ in framing = .automatic }
        .onChange(of: restingStop) { _, next in
            // Preserve an explicit expansion or collapse as the flight reaches a new phase.
            if snap > 0.3 && snap < 0.8 && snap != next { movePanel(to: next) }
        }
        .onChange(of: names) { _, _ in
            if let friend { self.friend = library.roster.selected(friend) }
        }
        .onChange(of: sharing?.id) { _, id in
            if id != nil && selectedID != nil && library.preferences.dismissedShareTip != true {
                library.preferences.dismissedShareTip = true
            }
        }
        .sheet(item:$sharing) { FlightShare(brief: $0) }
        .sheet(isPresented: $keyVisible) { FlightMapKey(density: FlightDensity(visible), satellite: library.preferences.atlas.hasDarkWater) }
        .onOpenURL { url in
            guard let id = FlightGlance.tripID(url), let trip = library.trip(id) else { return }
            passportExit = nil
            passportVisible = false
            sheet = nil
            sharing = nil
            desk = trip.isFriend ? .friends : trip.phase(at: library.now) == .landed ? .past : .personal
            friend = nil
            filter = ""
            present(trip)
        }
        .alert("Remove this flight?",isPresented:Binding(get:{deleting != nil}, set:{if !$0 {deleting=nil}}),presenting:deleting) { t in
            Button("Delete \(t.flight)",role:.destructive) { if selectedID==t.id {back()}; library.remove(t) }
            Button("Cancel",role:.cancel) {}
        } message: { trip in
            Text(trip.compact + " on " + trip.from.time(trip.departure, pattern: "MMM d, yyyy") +
                 " and its pending reminders will be removed from this device.")
        }
        .confirmationDialog("Remove all examples?",isPresented:$cancelSample) {
            Button("Remove sample flights",role:.destructive){library.clear(examplesOnly:true);change(.personal)}
            Button("Cancel",role:.cancel){}
        }
    }
    @ViewBuilder private func modalContent(_ modal:FlightSheet)->some View {
        switch modal {
        case .settings: FlightSettings()
        case .search: FlightSearch(friend:desk == .friends ? (friend ?? "Friend") : "") { t in
            follow(t, showDetails: true)
        }
        case .alternatives(let original): FlightSearch(friend:original.friend,alternativeTo:original) { t in
            follow(t, showDetails: true)
        }
        case .weather: WeatherPanel(airports:weatherAirports,labels:$weather)
        case .airport(let a):
            AirportDetails(airport: a, select: { t in sheet = nil; present(t) }, observation: weather[a.code],
                           onReading: { value in weather[a.code] = value })
        case .edit(let t): FlightEditor(initial:t) { edited in
            if t.isFriend != edited.isFriend || !FlightRoster.same(t.friend, edited.friend) {
                follow(edited, showDetails: true)
            } else { sheet = nil; present(edited) }
        }
        case .move(let t): TravelerPicker(trip:t) { updated in
            follow(updated, showDetails: selectedID == updated.id)
        }
        case .importEvents: CalendarImport(onSave:{t in sheet=nil;present(t)})
        }
    }
    private var weatherLabels: [String:String] {
        guard library.preferences.showClouds else { return [:] }
        var result = [String:String]()
        let samples = library.testing || library.preferences.sampleMode
        for (code, entry) in weather {
            guard let airport = Airport.byCode[code],
                  let report = entry.replay(for: airport.station, at: library.now, allowExamples: samples) else { continue }
            result[code] = report.mapLabel(code, metric: library.preferences.metric)
        }
        return result
    }

    private var weatherAirports:[Airport] {
        var seen=Set<String>()
        let stations=mapped.flatMap{[$0.from,$0.to]}+library.preferences.favoriteAirports.compactMap{Airport.byCode[$0]}
        return stations.isEmpty ? Array(Airport.matches("").prefix(4)) : stations.filter{seen.insert($0.code).inserted}
    }
    private var mapDescription: String {
        let atlas = library.preferences.atlas
        let placement = atlas.placement(for: selected, at: library.now, framing: framing)
        let visibleStyle = atlas == .automatic ? "Automatic, " + placement.style.rawValue : placement.style.rawValue
        if let focus = placement.focus { return visibleStyle + ", " + focus.code + " airport" }
        return visibleStyle
    }

    private func framingMenu(_ trip: Trip) -> some View {
        Menu {
            ForEach(FlightFraming.allCases, id: \.self) { frame in
                Button {
                    framing = frame
                    mapReset += 1
                } label: {
                    let title = frame.title(for: trip, at: library.now)
                    if framing == frame { Label(title, systemImage: "checkmark") }
                    else { Text(title) }
                }
                .accessibilityIdentifier("camera." + frame.rawValue)
            }
        } label: {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(framing == .automatic ? Color.primary : Color.flightBlue)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Flight view, " + framing.title(for: trip, at: library.now))
        .accessibilityHint("Choose the full route or zoom to either airport")
        .accessibilityIdentifier("map.camera")
    }

    private var tools:some View {
        VStack(spacing:10) {
            VStack(spacing:0) {
                Menu {
                    Picker("Map",selection:$library.archive.settings.atlas) {
                        ForEach(AtlasStyle.allCases,id:\.self){ Text($0.rawValue).tag($0) }
                    }
                    Button("Recenter",systemImage:"scope"){mapReset+=1}
                    if selected != nil {
                        Button("Airports", systemImage: "building.2.fill") { change(.airports) }
                            .accessibilityIdentifier("airports-tool")
                    }
                } label: { Image(systemName: selected == nil ? "globe.americas.fill" : "map.fill").frame(width:44,height:44) }
                    .accessibilityLabel("Map options")
                    .accessibilityValue(mapDescription)
                    .accessibilityIdentifier("map-options")
                if let selected { framingMenu(selected) }
                Button { sheet = .weather } label: {
                    Image(systemName:library.preferences.showClouds ? "cloud.sun.fill" : "cloud.fill").frame(width:44,height:44)
                }.accessibilityLabel("Weather").accessibilityIdentifier("weather")
            }.background(.regularMaterial,in:Capsule())
            if selected == nil {
                Button { change(.airports) } label: {
                    Image(systemName:"building.2.fill").font(.body).frame(width:44,height:44)
                        .background(.regularMaterial,in:Circle())
                }.accessibilityLabel("Airports").accessibilityIdentifier("airports-tool")
            }
        }
        .font(.system(size:21,weight:.semibold))
        .foregroundStyle(.primary)
        .shadow(color:.black.opacity(0.12),radius:6,y:2)
    }

    private var topBar:some View {
        HStack(spacing:8) {
            Menu {
                ForEach(FlightDesk.allCases){ tab in
                    Button(tab.rawValue,systemImage:desk==tab ? "checkmark" : tab.icon){change(tab)}
                        .accessibilityIdentifier("desk-"+tab.id)
                }
                Divider()
                Button("Flighty Passport",systemImage:"book.closed.fill"){passportVisible = true}.accessibilityIdentifier("passport")
                Button("Import Calendar",systemImage:"calendar.badge.plus"){sheet = .importEvents}
                if library.archive.trips.contains(where:{$0.source == .example}) {
                    Button("Clear examples",systemImage:"minus.circle",role:.destructive){cancelSample=true}
                } else {
                    Button("Load sample flights",systemImage:"airplane.circle"){library.appendSamples();change(.personal)}
                }
            } label:{
                HStack(spacing:6) {
                    Text(desk.rawValue).font(.system(size:26,weight:.bold,design:.rounded))
                        .minimumScaleFactor(0.68).lineLimit(1)
                    Image(systemName:"chevron.down").font(.system(size:12,weight:.heavy))
                }
                .frame(height:46).contentShape(Rectangle())
            }.accessibilityIdentifier("flight-desk").accessibilityValue(desk.rawValue)
            Spacer(minLength:4)
            if desk != .airports && !visible.isEmpty {
                Button { sharing = FlightBrief(visible: visible, title: desk.rawValue) } label: {
                    Image(systemName:"square.and.arrow.up").font(.system(size:18,weight:.semibold)).frame(width:36,height:36)
                        .background(Color.flightBackground,in:Circle())
                }.accessibilityLabel("Share displayed flights").accessibilityIdentifier("share-visible")
            }
            Button{ sheet = .settings } label:{
                ProfileBadge(name:library.preferences.shortName)
            }.accessibilityIdentifier("profile").accessibilityLabel("Profile and settings")
                .accessibilityValue(library.preferences.name)
        }.foregroundStyle(.primary)
            .padding(.horizontal,16).padding(.top,13).padding(.bottom,9)
    }

    @ViewBuilder private func board(restingHeight: CGFloat) -> some View {
        // Keep row height steady during the drag. On a compact phone, reserve
        // room for the three itinerary rows before allowing larger margins.
        let spacing = max(6, min(22, (restingHeight - 352) / 6))
        if desk == .airports {
            AirportDirectory(select:{sheet = .airport($0)}, beginSearch:{
                withAnimation(reducedMotion ? nil : .snappy) { snap = 0.92 }
            })
        } else {
            if desk == .past {
                HStack(spacing: 10) {
                    SearchToken(title:"Filter flights",query:$filter)
                    Button { keyVisible = true } label: {
                        Image(systemName: "map").frame(width: 44, height: 44)
                            .background(Color.flightBackground, in: Circle())
                    }.accessibilityIdentifier("map.key").accessibilityLabel("Map key")
                }.padding(.horizontal,15).padding(.bottom,5)
                    .onChange(of:filter) { _,value in
                        if !value.isEmpty { withAnimation(reducedMotion ? nil : .snappy) { snap = 0.92 } }
                    }
            } else {
                Button { sheet = .search } label:{
                    HStack(spacing:10) {
                        Image(systemName:"magnifyingglass").font(.system(size:16,weight:.semibold))
                        Text(friend.map { "Add a flight for " + $0 } ?? "Search to add flights")
                            .font(.system(size:16,weight:.medium)).lineLimit(1).minimumScaleFactor(0.7)
                        Spacer()
                    }.foregroundStyle(.secondary).padding(.horizontal,14)
                        .frame(height:47).background(Color.flightBackground,in:.rect(cornerRadius:14))
                }.buttonStyle(.plain).accessibilityIdentifier("search-open").padding(.horizontal,15)
                    .accessibilityValue(desk == .friends ? friend ?? desk.rawValue : desk.rawValue)
            }
            ScrollView {
                LazyVStack(alignment:.leading,spacing:0) {
                    if desk == .friends && !names.isEmpty {
                        ScrollView(.horizontal,showsIndicators:false) {
                            HStack {
                                friendFilter(nil)
                                ForEach(names, id: \.self) { name in friendFilter(name) }
                            }.padding(.horizontal,15)
                        }.padding(.top,12)
                    }
                    if visible.isEmpty { emptyBoard }
                    if desk == .personal && !visible.isEmpty {
                        Color.clear.frame(height: 12).accessibilityHidden(true)
                    }
                    ForEach(visible) { t in
                        Button { present(t) } label: {
                            if desk == .past { PastFlightRow(trip: t) }
                            else {
                                FlightRow(trip: t, day: library.now, preferences: library.preferences, rowSpacing: spacing)
                                    .accessibilityElement(children: .ignore)
                                    .accessibilityLabel(FlightDay.boardLabel(for: t, at: library.now, hour24: library.preferences.hour24))
                            }
                        }.buttonStyle(.plain).accessibilityIdentifier("flight-"+t.flight.replacingOccurrences(of:" ",with:""))
                            .contextMenu {
                                Button("Edit Flight",systemImage:"pencil"){sheet = .edit(t)}
                                Button(t.isFriend ? "Move to My Flights" : "Move to Friends",systemImage:"arrow.left.arrow.right"){
                                    if t.isFriend {
                                        let copy = t.reassigned(to: "", defaultReminders: library.preferences.friendDefault)
                                        if library.save(copy) { follow(copy, showDetails: false) }
                                    } else { sheet = .move(t) }
                                }
                                Button("Share",systemImage:"square.and.arrow.up") { sharing = FlightBrief(visible:[t],title:t.flight) }
                                Button("Delete Flight",systemImage:"trash",role:.destructive){deleting=t}
                            }
                        Divider().padding(.leading,desk == .past ? 63 : 92)
                    }
                    if !visible.isEmpty || !library.history.isEmpty {
                        Button {passportVisible = true} label:{
                            HStack {
                                Image(systemName:"book.closed.fill")
                                Text("Flighty Passport")
                                Spacer()
                                Text("\(library.history.count) flights").font(.footnote)
                                Image(systemName:"chevron.right").font(.caption.bold())
                            }.font(.callout.weight(.semibold))
                                .foregroundStyle(.white).padding()
                                .background(LinearGradient(colors:[Color.indigo,Color.purple],startPoint:.topLeading,endPoint:.bottomTrailing),in:.rect(cornerRadius:18))
                        }.accessibilityIdentifier("passport-card").padding(16)
                            .padding(.top, desk == .personal && !visible.isEmpty ? 20 : 0)
                        if visible.contains(where:{$0.source == .example}) {
                            Text("Sample flights are marked with a dotted circle. Times and routes are examples.")
                                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal,19)
                        }
                    }
                }.padding(.bottom,40)
            }.scrollDismissesKeyboard(.immediately)
        }
    }
    private func friendFilter(_ name: String?) -> some View {
        let selected = friend == name
        let label = name ?? "All"
        return Button { friend = name } label: {
            HStack(spacing: 5) {
                if let name { TravelerBadge(person: name, size: 23) }
                Text(label).font(.footnote.weight(.semibold))
            }
            .padding(.horizontal, 10).frame(minHeight: 34)
            .background(selected ? Color.flightBackground : Color.clear, in: Capsule())
        }
        .foregroundStyle(.primary)
        .accessibilityLabel(name ?? "All friends")
        .accessibilityIdentifier(name == "All" ? "friend-filter-person.All" : "friend-filter-" + label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
    @ViewBuilder private var emptyBoard:some View {
        if desk == .past {
            ContentUnavailableView("No past flights",systemImage:"clock.arrow.circlepath",description:Text(filter.isEmpty ? "Previous journeys appear here." : "Try a different route or airline."))
        } else {
            VStack(alignment:.leading,spacing:8) {
                HStack {
                    Text(desk == .friends ? "Track a friend’s journey" : "Welcome aboard")
                        .font(.headline.weight(.bold))
                    Image(systemName:desk == .friends ? "person.2" : "airplane")
                }
                Text(desk == .friends ? "Search for a flight, then choose who’s traveling." : "Add your next flight to see local times, gates and your route on the map.")
                    .font(.subheadline)
            }
            .foregroundStyle(.white).frame(maxWidth:.infinity,alignment:.leading).padding(21)
            .background(Color(white:0.075),in:.rect(cornerRadius:29))
            .overlay(alignment:.top) {
                RoundedRectangle(cornerRadius:3).fill(Color(white:0.075)).frame(width:19,height:19)
                    .rotationEffect(.degrees(45)).offset(y:-9)
            }.padding(.horizontal,16).padding(.top,18)
            if !library.archive.trips.contains(where:{$0.source == .example}) {
                Button { library.appendSamples() } label:{
                    Text("Try sample flights").font(.subheadline.weight(.semibold)).frame(maxWidth:.infinity).padding(19)
                }.accessibilityIdentifier("samples")
            }
        }
    }
}

struct ProfileBadge:View {
    let name:String
    var size:CGFloat=38
    var body:some View {
        ZStack {
            if name.isEmpty {
                Circle().fill(Color.flightBackground)
                Image(systemName:"person.fill").font(.system(size:size*0.56))
                    .foregroundStyle(.tertiary)
            } else {
                Circle().fill(LinearGradient(colors:[.cyan.opacity(0.65),.indigo],startPoint:.topLeading,endPoint:.bottomTrailing))
                Text(name.uppercased()).font(.system(size:size*0.38,weight:.bold,design:.rounded)).foregroundStyle(.white)
            }
        }.frame(width:size,height:size)
    }
}

struct SearchToken: View {
    var title:String
    @Binding var query:String
    var identifier="filter"
    var body:some View {
        HStack(spacing:9) {
            Image(systemName:"magnifyingglass").foregroundStyle(.secondary)
            TextField(title,text:$query)
                .autocorrectionDisabled().textInputAutocapitalization(.characters).accessibilityIdentifier(identifier)
            if !query.isEmpty {
                Button {query=""} label:{Image(systemName:"xmark.circle.fill").foregroundStyle(.tertiary)}.accessibilityLabel("Clear")
            }
        }.padding(.horizontal,14).frame(height:46)
            .background(Color.flightBackground,in:.rect(cornerRadius:14))
    }
}

/// Small original carrier marks. The number remains readable independently
/// of color, and an unknown flight still gets a neutral plane glyph.
struct AirlineMark: View {
    let flight: String

    private var palette: (Color, Color, Int) {
        switch flight.prefix(2).uppercased() {
        case "JL": (.red, .orange, 1)
        case "AA": (.blue, .red, 2)
        case "UA": (.indigo, .cyan, 3)
        case "BA": (.indigo, .red, 0)
        case "6E": (.indigo, .blue, 1)
        case "DL", "AI": (.red, .indigo, 2)
        case "EK": (.red, .green, 0)
        case "QF": (.red, .pink, 3)
        case "SQ": (.indigo, .yellow, 2)
        case "AS": (.indigo, .teal, 1)
        case "AF", "B6", "LH", "AY": (.blue, .indigo, 0)
        default: (.gray, .secondary, 4)
        }
    }

    var body: some View {
        let (first, second, style) = palette
        ZStack {
            if style == 1 { Circle().fill(first.gradient) }
            else { RoundedRectangle(cornerRadius: 3.5).fill(first.gradient) }
            if style == 4 {
                Image(systemName: "airplane").font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white).rotationEffect(.degrees(-35))
            } else {
                Canvas { graphics, size in
                    let w = size.width
                    let h = size.height
                    func mark(_ points: [(CGFloat, CGFloat)], _ color: Color) {
                        var shape = Path()
                        shape.addLines(points.map { CGPoint(x: $0.0 * w, y: $0.1 * h) })
                        shape.closeSubpath()
                        graphics.fill(shape, with: .color(color))
                    }
                    switch style {
                    case 1:
                        mark([(0.11,0.52),(0.44,0.50),(0.78,0.18),(0.65,0.60),(0.42,0.71)], .white)
                        mark([(0.24,0.77),(0.67,0.67),(0.87,0.44),(0.79,0.73),(0.46,0.87)], second)
                    case 2:
                        mark([(0,0.72),(0.58,0.10),(0.43,0.60),(0.85,0.96),(0,1)], .white)
                        mark([(0,0.95),(0.42,0.64),(0.90,1),(0,1)], second)
                    case 3:
                        mark([(0.10,0.30),(0.92,0.15),(0.47,0.48)], .white)
                        mark([(0.20,0.56),(0.84,0.34),(0.41,0.71)], second)
                        mark([(0.25,0.83),(0.76,0.53),(0.49,0.92)], .white)
                    default:
                        mark([(0,1),(0.18,0.53),(0.97,0.23),(0.76,0.58),(0.34,0.73)], .white)
                        mark([(0.15,1),(0.48,0.75),(1,0.47),(1,1)], second)
                    }
                }.clipShape(RoundedRectangle(cornerRadius: style == 1 ? 8 : 3.5))
            }
        }.frame(width: 16, height: 16).accessibilityHidden(true)
    }
}

struct FlightRow:View {
    var trip:Trip
    var day:Date
    var preferences:TravelSettings
    let rowSpacing: CGFloat
    var body:some View {
        let status=trip.phase(at:day)
        let countdown = FlightDay.Countdown(until: trip.takeoff, from: day)
        let late=trip.delay>0
        let original = status == .cancelled || status == .diverted
        VStack(alignment:.leading,spacing:6) {
            HStack(spacing:12) {
                VStack(spacing:1) {
                    if trip.isFriend {
                        TravelerBadge(person: trip.friend, size: 38)
                        Text(trip.friend).font(.caption2.weight(.medium)).foregroundStyle(.secondary)
                            .lineLimit(1).minimumScaleFactor(0.75).padding(.top, 3)
                    } else if status == .cancelled || status == .diverted {
                        Image(systemName: status == .cancelled ? "xmark.circle.fill" : "arrow.triangle.branch")
                            .font(.title2.bold()).foregroundStyle(.red)
                        Text(status.rawValue.uppercased()).font(.system(size: 10, weight: .bold, design: .rounded))
                            .lineLimit(1).minimumScaleFactor(0.68)
                    } else if status == .aloft {
                        Image(systemName:"airplane").foregroundStyle(Color.flightBlue).font(.system(size:25))
                        Text("IN FLIGHT").font(.system(size:9,weight:.bold)).foregroundStyle(.secondary)
                    } else if let countdown, status != .landed {
                        Text(countdown.amount).font(.system(size:32,weight:.semibold,design:.rounded))
                        Text(countdown.caption).font(.system(size:10,weight:.medium))
                    } else {
                        Text(trip.from.time(trip.takeoff,pattern:"d")).font(.system(size:31,weight:.semibold,design:.rounded))
                        Text(trip.from.time(trip.takeoff,pattern:"MMM yyyy").uppercased()).font(.system(size:10,weight:.medium))
                    }
                }.frame(width:68)
                VStack(alignment:.leading,spacing:6) {
                    HStack(spacing:5) {
                        AirlineMark(flight:trip.flight)
                        Text(trip.flight).foregroundStyle(.secondary)
                        if trip.source == .example { Image(systemName:"circle.dotted").accessibilityLabel("Sample").foregroundStyle(.secondary) }
                        Spacer(minLength:2)
                        if status == .scheduled || status == .late {
                            Text("Departs").foregroundStyle(.secondary)
                            Text(trip.delay == 0 ? "On Time" : FlightDay(trip, at: day).departure.changeText)
                                .foregroundStyle(late ? Color.red : Color.flightGreen).bold()
                        } else {
                            Text(trip.description(at:day)).foregroundStyle(status.color).bold()
                        }
                    }.font(.system(size:12)).lineLimit(1).minimumScaleFactor(0.75)
                    Text(trip.route).font(.system(size:16.5,weight:.semibold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.7)
                        .strikethrough(status == .cancelled)
                    HStack(spacing:13) {
                        ticketTime(trip.origin, original ? trip.departure : trip.takeoff,
                                   trip.from, delay: trip.delay, departing: true)
                        ticketTime(trip.destination, original ? trip.arrival : trip.touchdown,
                                   trip.to, delay: trip.arrivalDelay, departing: false)
                    }.font(.system(size:14,weight:.medium)).lineLimit(1).minimumScaleFactor(0.73)
                }
            }
        }
        .padding(.vertical, trip.isFriend ? 19 : rowSpacing).padding(.leading, 10).padding(.trailing, 16)
        .contentShape(Rectangle())
    }
    func ticketTime(_ code:String,_ time:Date,_ airport:Airport,delay:Int,departing:Bool)->some View {
        HStack(spacing:4) {
            Image(systemName:departing ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
            Text(code).foregroundStyle(Color.secondary)
            Text(preferences.clock(time,at:airport)).fontWeight(.semibold)
        }
        .strikethrough(trip.reportedPhase == .cancelled || (!departing && trip.reportedPhase == .diverted), color: .red)
        .foregroundStyle(trip.reportedPhase == .cancelled || trip.reportedPhase == .diverted ? Color.secondary : delay > 0 ? Color.red : Color.flightGreen)
    }
}
