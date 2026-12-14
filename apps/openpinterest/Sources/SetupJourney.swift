import SwiftUI

struct SetupJourney: View {
    let desk: DiscoveryDesk
    @State private var countryPicker = false
    @State private var nicknamePreview = false
    @State private var reminders = false
    @State private var phase = 0
    @State private var saveFailed = false
    @FocusState private var field: SetupStep?
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var setup: DiscoverySetup { desk.archive.setup }
    private var step: SetupStep { setup.step }
    private var textStep: Bool { [.address,.handle,.age].contains(step) }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            switch step {
            case .welcome: welcome
            case .topics: TopicPicker(desk:desk,editing:false)
            case .arranging: preparing
            case .preferences:
                IdeaHome(desk:desk).allowsHitTesting(false).accessibilityHidden(true)
            default: form.allowsHitTesting(!desk.savingAddress)
            }
        }
        .foregroundStyle(Color.pinText)
        .buttonStyle(.plain)
        .sheet(isPresented:$countryPicker) {
            CountrySelector(desk:desk)
        }
        .alert("Profile not saved", isPresented: $saveFailed) {
            Button("OK", role: .cancel) { field = .address }
        } message: {
            Text(desk.readOnly ? "Your saved library could not be opened. It has been left untouched." :
                "We couldn’t save this example on your device. Check available storage and try again.")
        }
        .alert("Local reminders",isPresented:$reminders) {
            Button("Skip",role:.cancel) { desk.edit { $0.includeReminders = false } }
            Button("Include") { desk.edit { $0.includeReminders = true } }
        } message: {
            Text("Include activity suggestions in this app’s Notifications tab? This never sends system notifications.")
        }
        .alert("Personalize this device?",isPresented:Binding(get:{ step == .preferences },set:{_ in})) {
            Button("No thanks",role:.cancel) { acceptActivity(false) }
            Button("Allow locally") { acceptActivity(true) }
        } message: {
            Text("Use pins viewed in this app for suggestions? Your history stays here. OpenPinterest never tracks you across apps.")
        }
        .task(id:step) {
            if textStep { field = step }
            else { field = nil }
            if step == .arranging {
                phase = 0
                do {
                    try await Task.sleep(for:.seconds(1.9))
                    withAnimation(reduced ? nil : .easeInOut(duration:0.3)) { phase = 1 }
                    try await Task.sleep(for:.seconds(2.2))
                    desk.edit { $0.next() }
                } catch {}
            }
        }
    }

    private func acceptActivity(_ value: Bool) {
        desk.edit { $0.suggestedFromActivity = value; $0.next() }
    }

    private var welcome: some View {
        GeometryReader { geometry in
            let h = geometry.size.height
            let wide = geometry.size.width > h * 1.2 && geometry.size.width >= 540
            let small = h < 660
            if wide {
                HStack(spacing: 16) {
                    WelcomeGrid(desk: desk)
                        .mask(LinearGradient(stops: [
                            .init(color: .white, location: 0.67),
                            .init(color: .clear, location: 1)
                        ], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geometry.size.width * 0.42)
                        .ignoresSafeArea(.container, edges: [.vertical, .leading])
                    ScrollView {
                        VStack(spacing: 9) {
                            PinMedallion(size: min(72, h * 0.18))
                            welcomeActions(small: true)
                        }.frame(minHeight: h)
                    }.scrollBounceBehavior(.basedOnSize)
                }
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ZStack(alignment: .bottom) {
                            WelcomeGrid(desk: desk)
                                .mask(LinearGradient(stops: [
                                    .init(color: .white, location: 0.64),
                                    .init(color: .clear, location: 0.96)
                                ], startPoint: .top, endPoint: .bottom))
                                .padding(.horizontal, 16)
                                .padding(.top, -geometry.safeAreaInsets.top)
                            PinMedallion(size: small ? 74 : 98)
                        }
                        .frame(height: max(108, min(h * (small ? 0.58 : 0.73), h - (small ? 190 : 216))))
                        welcomeActions(small: small)
                    }
                    .frame(maxWidth: 720, minHeight: h)
                    .frame(maxWidth: .infinity)
                }
                .scrollClipDisabled()
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private func welcomeActions(small: Bool) -> some View {
        VStack(spacing: 0) {
            Text("Welcome to OpenPinterest")
                .font(.system(.title, design: .default, weight: .semibold))
                .tracking(-0.7).lineLimit(3).minimumScaleFactor(0.79)
                .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
                .padding(.top, small ? 8 : 13).padding(.horizontal, 14)
            Spacer(minLength: small ? 12 : 19)
            VStack(spacing: 8) {
                Button("Sign up") { desk.edit { $0.next() } }
                    .buttonStyle(PinCapsuleStyle(ink: .white, color: .pinRed, height: small ? 45 : 49, full: true))
                    .accessibilityIdentifier("signup")
                Button("Explore as guest") { desk.guest() }
                    .buttonStyle(PinCapsuleStyle(height: small ? 45 : 49, full: true))
                    .accessibilityIdentifier("guest")
            }.padding(.horizontal, 14).frame(maxWidth: 520)
            Spacer(minLength: small ? 10 : 16)
            Text("Explore with a fictional profile.\nNo account, password or tracking is required.")
                .font(.footnote.weight(.medium)).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 6).padding(.horizontal, 16)
        }
    }

    private var form: some View {
        VStack(spacing:0) {
            HStack {
                Button {
                    field = nil
                    desk.edit { $0.step = $0.step.back }
                } label: {
                    Image(systemName:"chevron.backward").font(.system(size:20,weight:.semibold))
                        .frame(width:44,height:44)
                }.accessibilityLabel("Back").accessibilityIdentifier("setup-back")
                Spacer()
                Text(textStep ? "Sign up" : step == .identity ? "What’s your gender?" : "Pick your country")
                    .font(.system(size:20,weight:.semibold))
                Spacer()
                if step == .identity {
                    Button("Skip") { desk.edit { $0.identity = ""; $0.next() } }
                        .font(.body.weight(.semibold)).frame(width:50,height:44)
                        .accessibilityIdentifier("profile-skip")
                } else {
                    Color.clear.frame(width:44,height:44)
                }
            }
            .padding(.horizontal,7)
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    if textStep { profileField }
                    else if step == .identity { gender }
                    else { region }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,25).padding(.top,14)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
            .contentShape(Rectangle())
            if step != .identity {
                VStack(spacing:14) {
                    if textStep {
                        HStack {
                            if field != nil {
                                Button {
                                    field = nil
                                } label: {
                                    Image(systemName:"keyboard.chevron.compact.down").frame(width:44,height:25)
                                }
                                .accessibilityLabel("Dismiss keyboard").accessibilityIdentifier("keyboard-close")
                            }
                            Spacer()
                            Text("\(step.order) of 3").font(.body.weight(.medium))
                        }
                        GeometryReader { geo in
                            Capsule().fill(Color.pinGray)
                            Capsule().fill(.black).frame(width:geo.size.width*CGFloat(step.order)/3)
                        }.frame(height:9)
                        .overlay {
                            if desk.savingAddress {
                                ProgressView()
                                    .tint(.white)
                                    .frame(width: 59, height: 59)
                                    .background(.gray, in: Circle())
                                    .accessibilityLabel("Saving example profile")
                                    .accessibilityIdentifier("profile-saving")
                            }
                        }
                        .zIndex(1)
                    }
                    Button("Next") { proceed() }.buttonStyle(.actionPin)
                        .disabled(!setup.canContinue)
                        .accessibilityIdentifier("setup-next")
                }.padding(.horizontal,24).padding(.bottom,18)
            }
        }
        .frame(maxWidth:560)
    }

    @ViewBuilder private var profileField: some View {
        if step == .age {
            Button { desk.edit { $0.step = .handle } } label: {
                Label("Hi \(setup.handle)",systemImage:"pencil").font(.system(size:20,weight:.semibold))
            }
        }
        Text(step == .address ? "What’s your email?" : step == .handle ? "Pick a profile name" : "How old are you?")
            .font(.system(size:36,weight:.bold)).tracking(-0.9).minimumScaleFactor(0.75).lineLimit(2)
        if step == .age {
            Text("Use a fictional adult age from 18 to 120. It stays private on this device.")
                .foregroundStyle(.secondary)
        }
        HStack(spacing:5) {
            TextField(placeholder,text:value)
                .font(.system(size:25)).textFieldStyle(.plain).autocorrectionDisabled()
                .textInputAutocapitalization(step == .handle ? .words : .never)
                .keyboardType(step == .address ? .emailAddress : step == .age ? .numberPad : .default)
                .submitLabel(.next)
                .focused($field,equals:step)
                .id(step)
                .accessibilityIdentifier("setup-field")
                .onSubmit { proceed() }
                .onTapGesture { field = step }
            if !value.wrappedValue.isEmpty {
                Button { value.wrappedValue = ""; field = step } label: {
                    Image(systemName:"xmark.circle.fill").font(.system(size:24)).foregroundStyle(.tertiary)
                        .frame(width:36,height:40)
                }
                .accessibilityLabel("Clear").accessibilityIdentifier("setup-clear")
            }
        }
        if step == .address {
            Button {
                value.wrappedValue = "sage@example.com"
            } label: {
                Text("Demo only. Use **sage@example.com** or another @example.com address.")
                    .font(.system(size:15)).foregroundStyle(.secondary).multilineTextAlignment(.leading)
            }.accessibilityIdentifier("example-address")
        }
        if step == .handle {
            Button { nicknamePreview.toggle() } label: {
                Label("Preview name",systemImage:nicknamePreview ? "checkmark.circle.fill" : "circle")
                    .font(.system(size:16)).foregroundStyle(.secondary)
            }.accessibilityIdentifier("preview-name")
            if nicknamePreview {
                HStack {
                    PinAvatar(desk:desk,diameter:32)
                    Text(setup.handle.isEmpty ? "Your sample profile" : setup.handle).font(.body.weight(.semibold))
                }
            }
            Text("Choose a fictional display name with 2 to 24 characters. No password is needed.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var placeholder: String {
        step == .address ? "Email address" : step == .handle ? "Profile name" : "Age"
    }

    private var value: Binding<String> {
        Binding(get:{
            step == .address ? setup.address : step == .handle ? setup.handle : setup.age
        },set:{ fresh in
            guard !desk.savingAddress else { return }
            let current = step
            desk.edit {
                switch current {
                case .address: $0.address = String(fresh.trimmingCharacters(in:.whitespacesAndNewlines).prefix(60))
                case .handle: $0.handle = String(fresh.prefix(24))
                case .age: $0.age = String(fresh.filter(\.isNumber).prefix(3))
                default: break
                }
            }
        })
    }

    private func proceed() {
        guard setup.canContinue, !desk.savingAddress else { return }
        if step == .address {
            Task {
                do { try await desk.continueFromAddress() }
                catch { saveFailed = true }
            }
            return
        }
        let prior = step
        field = nil
        desk.edit { $0.next() }
        if prior == .age { reminders = true }
    }

    private var gender: some View {
        VStack(spacing:12) {
            Text("This is optional. Your choice is only shown on your local profile.")
                .foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,16)
            ForEach(["Female","Male","Another identity"],id:\.self) { name in
                Button(name) {
                    desk.edit { $0.identity = name; $0.next() }
                }.buttonStyle(PinCapsuleStyle(height:60,full:true))
            }
        }
    }

    private var region: some View {
        VStack(spacing:22) {
            Text("Set a region for your fictional profile. This does not change your device settings.")
                .foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
            Button {
                countryPicker = true
            } label: {
                HStack {
                    Text(Locale.current.localizedString(forRegionCode:setup.country) ?? setup.country)
                        .font(.system(size:28,weight:.semibold)).tracking(-0.6)
                    Spacer()
                    Image(systemName:"chevron.forward").foregroundStyle(.secondary)
                }
            }
            .accessibilityIdentifier("country-select")
        }
    }

    private var preparing: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack(alignment:.top) {
                if phase == 0 {
                    HStack(alignment:.top,spacing:11) {
                        ForEach(0..<2,id:\.self) { col in
                            VStack(spacing:12) {
                                ForEach(0..<4,id:\.self) { n in
                                    RoundedRectangle(cornerRadius:19)
                                        .fill(Color(pin:0xDFD8FA))
                                        .frame(height:h*(n%2 == col ? 0.27 : 0.34))
                                }
                            }.offset(y:CGFloat(col)*72)
                        }
                    }
                    .padding(.horizontal, 10).padding(.top, 56)
                    .frame(width: w, height: h, alignment: .top)
                    .accessibilityHidden(true)
                } else if let featured = desk.visible.first(where:{ !$0.asset.hasPrefix("poster:") }) {
                    PinPicture(desk:desk,pin:featured)
                        .frame(width:w*0.64,height:h*0.42)
                        .clipShape(.rect(cornerRadius:25))
                        .position(x:w*0.5,y:h*0.53)
                }
                VStack(spacing:33) {
                    GeometryReader { bar in
                        Capsule().fill(.black.opacity(0.08))
                        Capsule().fill(.black).frame(width:bar.size.width*(phase == 0 ? 0.37 : 0.91))
                    }.frame(height:7).accessibilityHidden(true)
                    Text(phase == 0 ? "Your picks shape the ideas in your feed" : "Save the ideas you want to revisit")
                        .font(.system(size:29,weight:.medium)).tracking(-0.5).multilineTextAlignment(.center)
                        .foregroundStyle(Color(pin:0x375FA5))
                        .accessibilityIdentifier(phase == 0 ? "preparing-first" : "preparing-second")
                }.padding(.horizontal,14).padding(.top,9)
            }
            .frame(width: w, height: h, alignment: .top)
            .clipped()
            .background(Color(pin: 0xEBE8FF).ignoresSafeArea())
        }
    }
}

private struct WelcomeGrid: View {
    let desk: DiscoveryDesk
    private let columns = [
        ["l8","f39","l31","f17"],
        ["l52","l56","f7","l46"],
        ["l54","f0","f32","f52"]
    ]

    var body: some View {
        GeometryReader { geo in
            let gap:CGFloat = 9
            let width = (geo.size.width-2*gap)/3
            let unit = geo.size.height/5.62
            HStack(alignment:.top,spacing:gap) {
                ForEach(columns.indices,id:\.self) { i in
                    VStack(spacing:gap) {
                        ForEach(columns[i].indices,id:\.self) { n in
                            if let idea = desk.pin("pin-"+columns[i][n]) {
                                let factor = (i+n)%3 == 0 ? 1.78 : (i+n)%3 == 1 ? 1.92 : 1.54
                                PinPicture(desk:desk,pin:idea)
                                    .frame(width:width,height:unit*factor)
                                    .clipShape(.rect(cornerRadius:18))
                            }
                        }
                    }
                }
            }
            .frame(width:geo.size.width,height:geo.size.height,alignment:.top)
            .clipped()
        }.accessibilityHidden(true)
    }
}

private struct CountrySelector: View {
    let desk: DiscoveryDesk
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var regions: [String] {
        Locale.Region.isoRegions.map(\.identifier).filter { code in
            code.count == 2 && (query.isEmpty || name(code).localizedCaseInsensitiveContains(query))
        }.sorted { name($0).localizedCaseInsensitiveCompare(name($1)) == .orderedAscending }
    }

    private func name(_ region: String) -> String { Locale.current.localizedString(forRegionCode:region) ?? region }

    var body: some View {
        NavigationStack {
            List(regions,id:\.self) { code in
                Button {
                    desk.edit { $0.country = code }
                    dismiss()
                } label: {
                    HStack {
                        Text(name(code)).foregroundStyle(.primary)
                        Spacer()
                        if code == desk.archive.setup.country { Image(systemName:"checkmark").foregroundStyle(Color.pinRed) }
                    }
                    .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("region-"+code)
            }
            .searchable(text:$query,placement:.navigationBarDrawer(displayMode:.always),prompt:"Search countries")
            .navigationTitle("Pick your country").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

struct TopicPicker: View {
    let desk: DiscoveryDesk
    let editing: Bool
    @State private var local: [String] = []
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    private var topics: [String] {
        let order = ["Drawings","Style","Interiors","Travel","Photography","Design","Art","Astronomy","Animals",
                     "Botanical","Food and drink","Ocean","Outdoors","Architecture","Ceramics","Gardens"]
        return order.filter { desk.shelf.topics.contains($0) }
    }
    // Topic covers are independent of feed ranking. Prefer images whose
    // subject still reads in a square and when most of the tile is shaded.
    private func cover(for topic: String) -> PhotoIdea? {
        let preferred = [
            "Drawings": "pin-f25", "Style": "pin-l28", "Travel": "pin-f63",
            "Photography": "pin-f11", "Art": "pin-f23", "Astronomy": "pin-l24",
            "Ocean": "pin-l40", "Architecture": "pin-l38"
        ]
        if let id = preferred[topic], let idea = desk.pin(id), idea.category == topic { return idea }
        return desk.shelf.ideas.first { $0.category == topic }
    }

    private var selected: [String] { editing ? local : desk.archive.setup.topics }

    var body: some View {
        VStack(spacing:0) {
            HStack {
                Button {
                    if editing { dismiss() }
                    else { desk.edit { $0.step = .region } }
                } label: {
                    Image(systemName:editing ? "xmark" : "chevron.backward")
                        .font(.system(size:19,weight:.semibold))
                        .frame(width:44,height:44)
                }.accessibilityLabel("Back").accessibilityIdentifier("topics-back")
                Spacer()
                Text("\(selected.count) selected").font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary).accessibilityIdentifier("topic-count")
                Spacer()
                Button(editing ? "Done" : "Next") {
                    if editing {
                        desk.edit { $0.topics = local }
                        desk.selectedHome = nil
                        dismiss()
                    } else { desk.edit { $0.next() } }
                }
                .buttonStyle(PinCapsuleStyle(ink:selected.count >= DiscoverySetup.topicMinimum ? .white : .black,
                                             color:selected.count >= DiscoverySetup.topicMinimum ? .pinRed : .pinGray,height:44))
                .disabled(selected.count < DiscoverySetup.topicMinimum)
                .accessibilityIdentifier("topics-next")
            }
            .padding(.horizontal,12)
            ScrollView {
                VStack(alignment:.leading,spacing:6) {
                    Text(editing ? "Your interests" : "Welcome to OpenPinterest")
                        .font(.title.weight(.semibold)).tracking(-0.7)
                        .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text("Pick 5 or more topics").font(.title3)
                }
                .frame(maxWidth:.infinity,alignment:.leading)
                .padding(.horizontal,23).padding(.top,13).padding(.bottom,10)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8),
                                          count: textSize.isAccessibilitySize ? 2 : 3), spacing: 8) {
                    ForEach(topics,id:\.self) { topic in
                        if let idea = cover(for: topic) {
                            topicButton(topic,idea)
                        }
                    }
                }.padding(.horizontal,14).padding(.bottom,25)
            }
        }.frame(maxWidth:720)
        .buttonStyle(.plain).onAppear { local = desk.archive.setup.topics }
    }

    private func topicButton(_ topic:String,_ idea:PhotoIdea) -> some View {
        let picked = selected.contains(topic)
        return Button {
            if editing {
                if let n = local.firstIndex(of:topic) { local.remove(at:n) }
                else { local.append(topic) }
            } else { desk.edit { $0.toggle(topic) } }
        } label: {
            Color.clear.aspectRatio(1,contentMode:.fit)
                .overlay {
                    PinPicture(desk: desk, pin: idea)
                        .scaleEffect(picked && !reduceMotion ? 1.04 : 1)
                }
                .overlay {
                    LinearGradient(stops: [
                        .init(color: .black.opacity(picked ? 0.34 : 0.13), location: 0),
                        .init(color: .black.opacity(picked ? 0.42 : 0.22), location: 0.47),
                        .init(color: .black.opacity(0.79), location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
                .overlay(alignment:.bottomLeading) {
                    Text(topic).font(.subheadline.weight(.bold)).multilineTextAlignment(.leading)
                        .lineLimit(textSize.isAccessibilitySize ? 4 : 2)
                        .minimumScaleFactor(0.72).padding(10)
                }
                .overlay(alignment:.topTrailing) {
                    if picked {
                        Image(systemName:"checkmark").font(.system(size:14,weight:.bold))
                            .frame(width:27,height:27).background(.black,in:Circle())
                            .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 1.25))
                            .padding(7).accessibilityHidden(true)
                    }
                }
                .foregroundStyle(.white)
                .clipShape(.rect(cornerRadius:15))
                .contentShape(.rect(cornerRadius: 15))
                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: picked)
        }.accessibilityLabel(topic)
            .accessibilityAddTraits(picked ? .isSelected : [])
            .accessibilityIdentifier("topic-"+topic)
    }
}
