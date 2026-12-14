import SwiftUI

/// All Care data is fictional and generated locally. The forms never accept
/// unrestricted personal, insurance, payment, or signature text.
enum CareDestination: Hashable {
    case registration, overview, calendar, person(DemoVisit), confirm(DemoVisit)
    case pendingIntro, intake, payment, sessions, cancellation, success
}

struct DemoVisit: Codable, Hashable, Identifiable {
    let id: UUID
    let time: Date
    let person: Int
    var end: Date { time.addingTimeInterval(3600) }
    var name: String { ["River Park", "Taylor Lake", "Sky Harper"][person] }
    var art: SceneArt { [.hill, .blossom, .cloud][person] }
    var topic: String { ["Stress", "Sleep", "Focus"][person] }
    var dayText: String { time.formatted(.dateTime.weekday(.wide).month(.wide).day().year()) }
    var timeText: String { time.formatted(date: .omitted, time: .shortened) + " – " + end.formatted(date: .omitted, time: .shortened) }

    /// Create an explicitly labeled private calendar preview. No attendee,
    /// calendar write, contact information, or scheduling request is included.
    func calendarFile() throws -> URL {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(secondsFromGMT: 0)
        format.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        let lines = [
            "BEGIN:VCALENDAR", "VERSION:2.0", "PRODID:-//OpenHeadspace//Care Demo//EN",
            "BEGIN:VEVENT", "UID:\(id.uuidString)@openheadspace.invalid",
            "DTSTAMP:\(format.string(from: Date()))", "DTSTART:\(format.string(from: time))",
            "DTEND:\(format.string(from: end))", "SUMMARY:OpenHeadspace demo (no appointment)",
            "DESCRIPTION:Private sample event. No provider has been booked.",
            "TRANSP:TRANSPARENT", "END:VEVENT", "END:VCALENDAR", ""
        ]
        let file = URL.temporaryDirectory.appending(path: "OpenHeadspace-Demo-\(id.uuidString).ics")
        try lines.joined(separator: "\r\n").write(to: file, atomically: true, encoding: .utf8)
        return file
    }
}

struct CareRecords: Codable {
    static let plans = ["Acorn Health", "Example Insurance", "Morning Health", "Pine Coverage", "Sample Health", "Valley Plan"]
    var registrationComplete = false
    var readIntroduction: Bool?
    var region = "California"
    var plan = "Sample Health"
    var pending: DemoVisit?
    var upcoming: DemoVisit?
    var intakeStep = 0
    var paymentDemo = false
    var canceled: [DemoVisit] = []
    private var mostRecentCancellation: UUID?
    var restorable: DemoVisit? {
        guard pending == nil, upcoming == nil, let last = canceled.first,
              last.id == mostRecentCancellation, last.time > Date() else { return nil }
        return last
    }

    mutating func cancelSample() {
        guard let visit = upcoming else { return }
        canceled.insert(visit, at: 0)
        mostRecentCancellation = visit.id
        upcoming = nil
        intakeStep = 0
        paymentDemo = false
    }

    mutating func restoreSample(id: UUID) {
        guard let visit = restorable, visit.id == id else { return }
        canceled.removeFirst()
        mostRecentCancellation = nil
        upcoming = visit
        intakeStep = 9
        paymentDemo = true
    }

    mutating func replaceSample(with visit: DemoVisit) {
        mostRecentCancellation = nil
        if upcoming == nil { pending = visit }
        else { upcoming = visit }
    }

    var archived: [DemoVisit]?
    var morning = false
    var afternoon = false
    var evening = false
    var inNetwork = false
    var topics = Set<String>()

    var intakeComplete: Bool { intakeStep == 9 }
    var hasFilters: Bool { morning || afternoon || evening || inNetwork || !topics.isEmpty }
    mutating func clearFilters() {
        morning = false; afternoon = false; evening = false; inNetwork = false; topics = []
    }
    mutating func archiveElapsedVisits(_ now: Date = Date()) {
        guard let existing = upcoming, existing.end <= now else { return }
        archived = [existing] + (archived ?? [])
        upcoming = nil
        intakeStep = 0
        paymentDemo = false
    }
}

struct DemoLabel: View {
    var body: some View {
        Text("Practice only · No real appointment or charge")
            .font(.display(12, weight: .medium)).multilineTextAlignment(.center)
            .padding(.vertical, 7).padding(.horizontal, 14)
            .frame(maxWidth: .infinity).background(Color(hex: 0xffefb4))
            .foregroundStyle(Color.ink).accessibilityIdentifier("care-disclaimer")
    }
}

struct CareView: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.scenePhase) private var phase
    @State private var introduction = false
    private var care: CareRecords { store.journal.care }
    var body: some View {
        VStack(spacing: 0) {
            DemoLabel()
            if care.registrationComplete { dashboard } else { welcome }
        }
        .sheet(isPresented: $introduction) {
            CareIntroduction(action: "Mark as read") {
                store.journal.care.readIntroduction = true
                introduction = false
            }
        }
        .onAppear { if care.upcoming != nil { store.journal.care.archiveElapsedVisits() } }
        .onChange(of: phase) { _, next in
            if next == .active && care.upcoming != nil { store.journal.care.archiveElapsedVisits() }
        }
    }

    private var welcome: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 13) {
                    Text("Explore a sample\nCare journey").font(.display(32)).tracking(-0.6)
                    Text("See how scheduling works using a fictional profile, example coverage, and a local calendar.")
                        .font(.display(17, weight: .regular)).lineSpacing(4)
                    Button("Check sample coverage") { store.open(.careFlow(.registration)) }
                        .font(.display(15)).buttonStyle(.plain).padding(.horizontal, 20).frame(height: 49)
                        .background(Color.ink, in: Capsule()).accessibilityIdentifier("care-start")
                    ZStack(alignment: .bottomTrailing) {
                        Artwork(.hill).frame(width: 267, height: 176).clipShape(.ellipse)
                        Image(systemName: "sparkle").font(.system(size: 49)).foregroundStyle(Color.sunshine)
                            .offset(x: -245, y: -124)
                    }.frame(maxWidth: .infinity, alignment: .trailing).offset(x: 22, y: 25)
                }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(.white).background(Color.action).clipped()
                VStack(alignment: .leading, spacing: 19) {
                    SectionHeading("A guided preview")
                    Text("Walk through availability filters, choose a time, and see how a visit appears in the app. No clinician is involved.")
                        .font(.display(16, weight: .regular)).lineSpacing(5)
                    SectionHeading("Example plans")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                        ForEach(["Acorn Health", "Morning Health", "Pine Coverage", "Sample Health"], id: \.self) { name in
                            Text(name).font(.display(15)).multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity, minHeight: 63)
                                .background(Color.milk, in: .rect(cornerRadius: 13))
                        }
                    }
                    SectionHeading("How it works")
                    ForEach(["Select a fictional plan", "Choose a sample provider", "Review a time", "Complete a sample intake"], id: \.self) { line in
                        Label(line, systemImage: "checkmark.circle.fill").font(.display(16, weight: .medium))
                    }
                    PrimaryButton("Start preview") { store.open(.careFlow(.registration)) }
                        .accessibilityIdentifier("care-start-lower")
                }.padding(24)
            }
        }
    }

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                SectionHeading("Your sessions", link: "View all") { store.open(.careFlow(.sessions)) }
                if let visit = care.upcoming {
                    VisitCard(visit: visit)
                } else {
                    BookVisitCard()
                }
                SectionHeading("Your care team")
                HStack(spacing: 26) {
                    Button { store.open(.contact) } label: {
                        VStack(spacing: 9) {
                            Image(systemName: "heart.fill").font(.system(size: 27)).foregroundStyle(Color.zest)
                                .frame(width: 68, height: 68).background(Color.milk, in: Circle())
                            Text("Member Support").font(.display(14, weight: .medium))
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("care-support")
                    Button { store.open(.careFlow(.calendar)) } label: {
                        VStack(spacing: 9) {
                            Artwork(care.upcoming?.art ?? .cloud).frame(width: 68, height: 68).clipShape(Circle())
                            Text("Demo team").font(.display(14, weight: .medium))
                        }
                    }.buttonStyle(.plain)
                }
                SectionHeading(care.upcoming == nil ? "Pick up where you left off" : "Next steps")
                Button { store.open(.careFlow(care.upcoming == nil ? .overview : .sessions)) } label: {
                    HStack {
                        Text(care.upcoming == nil ? "Finish setting up a sample visit" : "Review your practice visit").font(.display(17))
                        Spacer()
                        Image(systemName: "chevron.right")
                    }.padding(21).background(Color.sunshine, in: .rect(cornerRadius: 14))
                }.buttonStyle(.plain)
                SectionHeading("Next steps from your team")
                if care.readIntroduction == true {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Nothing new for now").font(.display(16))
                            Text("Review the introduction").font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Artwork(.sunrise).frame(width: 58, height: 49).clipShape(.rect(cornerRadius: 12))
                    }.padding(12).contentShape(Rectangle())
                        .background(Color.milk, in: .rect(cornerRadius: 14))
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("care-empty-next")
                    Button("Read again") { introduction = true }
                        .buttonStyle(.plain).font(.display(14)).foregroundStyle(Color.action)
                        .accessibilityIdentifier("care-read-again")
                } else {
                    Button { introduction = true } label: {
                        HStack(spacing: 13) {
                            Artwork(.cloud).frame(width: 56, height: 56).clipShape(.rect(cornerRadius: 9))
                            VStack(alignment: .leading, spacing: 4) {
                                Text("How this preview works").font(.display(16))
                                Text("Read · 1 minute").font(.display(13, weight: .regular)).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.padding(13).background(Color.milk, in: .rect(cornerRadius: 14))
                    }.buttonStyle(.plain).accessibilityIdentifier("care-read-intro")
                }
                SectionHeading("More ways to get support")
                LinkRow("questionmark.circle", "Frequently asked questions") { store.open(.contact) }
                LinkRow("calendar", "View sample schedule") { store.open(.careFlow(.calendar)) }
                    .accessibilityIdentifier("care-calendar")
            }.padding(24)
        }
        .background(alignment: .top) {
            LinearGradient(colors: [.sunshine, .white], startPoint: .top, endPoint: .bottom).frame(height: 305)
        }
    }
}

struct BookVisitCard: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        VStack(spacing: 13) {
            Image(systemName: "calendar").font(.system(size: 46)).foregroundStyle(.orange)
            let pending = store.journal.care.pending
            Text(pending == nil ? "Book a sample session" : "Finish setting up").font(.display(19))
            Text(pending.map { "\($0.dayText)\n\($0.timeText)" } ?? "Try the scheduling steps with a fictional care team.")
                .font(.display(15, weight: .regular)).lineSpacing(3)
            Button(pending == nil ? "Schedule now" : "Continue setup") { store.open(.careFlow(.overview)) }.font(.display(15)).buttonStyle(.plain)
                .foregroundStyle(.white).padding(.horizontal, 22).frame(height: 43).background(Color.action, in: Capsule())
                .accessibilityIdentifier("care-schedule")
        }.multilineTextAlignment(.center).padding(25).frame(maxWidth: .infinity)
            .background(Color.milk, in: .rect(cornerRadius: 22))
    }
}

struct VisitCard: View {
    @EnvironmentObject private var store: PracticeStore
    let visit: DemoVisit
    var past = false
    @State private var calendar: URL?
    @State private var cancel = false
    @State private var failed = false
    @State private var prepared = false
    var body: some View {
        VStack(spacing: 11) {
            Artwork(visit.art).frame(width: 72, height: 72).clipShape(Circle())
            Text(visit.dayText).font(.display(19))
            Text(visit.timeText).font(.display(16, weight: .medium))
            Text("Demo with \(visit.name)").font(.display(15, weight: .regular))
            if !past {
                if let calendar {
                    ShareLink(item: calendar) { Label("Share .ics file", systemImage: "square.and.arrow.up") }
                        .buttonStyle(.plain).foregroundStyle(Color.action).accessibilityIdentifier("care-share")
                } else {
                    Button {
                        do { calendar = try visit.calendarFile(); prepared = true } catch { failed = true }
                    } label: {
                        Label("Prepare calendar file", systemImage: "calendar.badge.plus")
                            .font(.display(15)).foregroundStyle(.white).padding(.horizontal, 18).frame(height: 42)
                            .background(Color.action, in: Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("care-calendar-file")
                }
                HStack(spacing: 20) {
                    Button("Reschedule") { store.open(.careFlow(.calendar)) }.accessibilityIdentifier("care-reschedule")
                    Divider().frame(height: 23)
                    Button("Cancel") { cancel = true }.accessibilityIdentifier("care-cancel")
                }.buttonStyle(.plain).font(.display(15, weight: .medium)).frame(minHeight: 41)
            } else {
                let canceled = store.journal.care.canceled.contains { $0.id == visit.id }
                Text(canceled ? "Canceled" : "Past preview").font(.display(14)).foregroundStyle(.secondary)
                    .accessibilityIdentifier(canceled ? "visit-canceled" : "visit-completed")
            }
        }.padding(21).frame(maxWidth: .infinity).background(Color.milk, in: .rect(cornerRadius: 20))
            .alert("Cancel the sample visit?", isPresented: $cancel) {
                Button("Next") { store.open(.careFlow(.cancellation)) }
                Button("Keep visit", role: .cancel) {}
            } message: { Text("It stays in your local schedule until you confirm.") }
            .alert("Couldn’t prepare calendar file", isPresented: $failed) { Button("OK") {} }
            .fullScreenCover(isPresented: $prepared) {
                PracticeDecision(title: "Calendar file ready",
                                 detail: "Share the file to add this sample visit to your calendar. Nothing has been added yet.",
                                 primary: "OK")
            }
    }
}

struct CareScreen: View {
    let destination: CareDestination
    var body: some View {
        VStack(spacing: 0) {
            DemoLabel()
            switch destination {
            case .registration: RegistrationWizard()
            case .overview: IntakeOverview()
            case .calendar: AvailabilityView()
            case .person(let visit): DemoPerson(visit: visit)
            case .confirm(let visit): ConfirmVisit(visit: visit)
            case .intake: IntakeWizard()
            case .payment: PaymentPreview()
            case .sessions: Appointments()
            case .cancellation: CancellationView()
            case .success: CareSuccess()
            case .pendingIntro: PendingVisitIntro()
            }
        }
    }
}

struct RegistrationWizard: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var page = 0
    @State private var usesProfile = false
    @State private var birthday = false
    @State private var birthCheck = false
    @State private var region: String?
    @State private var insurer: String?
    @State private var query = ""
    private let companies = CareRecords.plans
    @State private var preparing = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if page > 0 { SymbolButton("chevron.left", "Back", filled: false) { page -= 1 } }
                Spacer()
                SymbolButton("xmark", "Close", filled: false) { store.back() }.accessibilityIdentifier("registration-close")
            }.overlay { Text("Care preview").font(.display(17)) }.padding(.horizontal, 12)
            ScrollView {
                VStack(spacing: 19) {
                    switch page {
                    case 0:
                        heading("Whose name is on the profile?", "Use the sample details below. No personal information is needed.")
                        DemoField("First name", "Alex")
                        DemoField("Last name", "Sample")
                        Toggle("Use this fictional profile", isOn: $usesProfile).font(.display(15, weight: .medium))
                            .accessibilityIdentifier("sample-confirm")
                        next(enabled: usesProfile)
                    case 1:
                        heading("What’s the sample birthdate?", "Choose the date from the fictional profile.")
                        Button { birthday = true } label: {
                            DemoField("MM/DD/YYYY", birthday ? "02/18/1995" : "Choose example date")
                        }.buttonStyle(.plain).accessibilityIdentifier("sample-birthdate")
                        PrimaryButton("Continue", color: .ink) { birthCheck = true }
                            .disabled(!birthday).accessibilityIdentifier("registration-next")
                    case 2:
                        heading("Choose a state", "Sample availability changes with your selection.")
                        ForEach(["Alabama", "Alaska", "Arizona", "Arkansas", "California", "Colorado"], id: \.self) { value in
                            ChoiceRow(title: value, selected: region == value) { region = value }
                                .accessibilityIdentifier("state-" + value)
                        }
                        next(enabled: region != nil)
                    case 3:
                        Artwork(.hill).frame(width: 211, height: 211).clipShape(Circle()).padding(.top, 61)
                        heading("Great news", "Sample appointments are available in \(region ?? "your state").")
                        next()
                    case 4:
                        heading("Who’s the sample provider?", "Choose a fictional insurer to see how coverage is displayed.")
                        TextField("Search…", text: $query).padding(16).overlay(RoundedRectangle(cornerRadius: 11).stroke(.gray.opacity(0.4)))
                            .autocorrectionDisabled().accessibilityIdentifier("coverage-query")
                        ForEach(companies.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }, id: \.self) { value in
                            ChoiceRow(title: value, selected: insurer == value) { insurer = value }
                                .accessibilityIdentifier("plan-" + value)
                        }
                        next(enabled: insurer != nil)
                        Button("Preview self-pay") { insurer = "Self-pay"; page += 1 }.font(.display(16))
                    case 5:
                        Label("\(insurer ?? "Sample Health") selected", systemImage: "checkmark.circle.fill")
                            .font(.display(16)).padding(18).frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("example-benefits")
                            .foregroundStyle(.white).background(Color(hex: 0x136735), in: .rect(cornerRadius: 14))
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Illustrative visit cost").font(.display(16))
                            Text("No payment").font(.display(28))
                            Text("This walkthrough does not verify coverage, estimate bills, or submit claims.")
                        }.padding(21).frame(maxWidth: .infinity, alignment: .leading).background(Color.sunshine, in: .rect(cornerRadius: 15))
                        SectionHeading("What’s included")
                        Label("Time and topic filters", systemImage: "slider.horizontal.3")
                        Label("A fictional team", systemImage: "person.2")
                        Label("A local practice schedule", systemImage: "calendar")
                        Divider()
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeading("How the preview works")
                            Text("The sample plan changes labels in the intake preview. The dates and visit times are generated by this app, using your device’s calendar.")
                            Text("Nothing is sent to an insurer. The same walkthrough is available for every example plan and the self-pay choice.")
                        }.font(.display(16, weight: .regular)).lineSpacing(4).multilineTextAlignment(.leading)
                        next()
                    default:
                        Artwork(.sunrise).frame(width: 203, height: 203).clipShape(Circle()).padding(.top, 50)
                        heading("Thanks, Alex", "Next, choose a visit and review the sample intake.")
                        PrimaryButton("I’m ready") { preparing = true }
                            .accessibilityIdentifier("registration-done")
                    }
                }.padding(.horizontal, 28).padding(.vertical, 28).id(page)
            }.scrollDismissesKeyboard(.interactively)
        }
        .disabled(preparing)
        .overlay {
            if preparing {
                CareTransition(blue: false) {
                    var record = store.journal.care
                    record.registrationComplete = true
                    record.region = region ?? "California"
                    record.plan = insurer ?? "Sample Health"
                    store.journal.care = record
                    store.path = [.careFlow(.overview)]
                }
            }
        }
        .alert("Confirm the sample birthdate", isPresented: $birthCheck) {
            Button("It’s correct") { page = 2 }
            Button("Edit", role: .cancel) { birthday = false }
        } message: { Text("February 18, 1995") }
    }

    private func heading(_ title: String, _ subtitle: String) -> some View {
        VStack(spacing: 13) {
            Text(title).font(.display(22)).accessibilityAddTraits(.isHeader)
            Text(subtitle).font(.display(16, weight: .regular)).lineSpacing(4).foregroundStyle(.secondary)
        }.multilineTextAlignment(.center).padding(.bottom, 12)
    }
    private func next(enabled: Bool = true) -> some View {
        PrimaryButton("Continue", color: .ink) { page += 1 }.disabled(!enabled).accessibilityIdentifier("registration-next")
    }
}

struct DemoField: View {
    let label: String
    let value: String
    init(_ label: String, _ value: String) { self.label = label; self.value = value }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.display(13, weight: .regular)).foregroundStyle(.secondary)
            Text(value).font(.display(16, weight: .medium))
        }.padding(15).frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.black.opacity(0.25)))
            .accessibilityElement(children: .combine)
            .accessibilityLabel(label)
            .accessibilityValue(value)
            .accessibilityIdentifier("example-field-" + label)
    }
}

struct IntakeOverview: View {
    @EnvironmentObject private var store: PracticeStore
    private var care: CareRecords { store.journal.care }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Therapy preview")
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    SkyArt(.course).frame(height: 142).padding(.horizontal, -24)
                    Text("How to set up an appointment").font(.display(24)).padding(.vertical, 8)
                    step("Schedule a sample session", "Browse sample availability.", .calendar,
                         completed: care.pending != nil, enabled: true, key: "schedule")
                    step("Review the intake", "Follow the fictional profile.", .intake,
                         completed: care.intakeComplete, enabled: care.pending != nil, key: "intake")
                    step("Preview payment", "Use an example card only.", .payment,
                         completed: care.paymentDemo, enabled: care.intakeComplete && care.pending != nil, key: "payment")
                }.padding(.horizontal, 24).padding(.bottom, 24)
            }
        }
    }
    private func step(_ title: String, _ detail: String, _ target: CareDestination, completed: Bool, enabled: Bool, key: String) -> some View {
        Button { store.open(.careFlow(target)) } label: {
            HStack(spacing: 17) {
                Image(systemName: completed ? "checkmark.circle.fill" : enabled ? "circle.fill" : "circle")
                    .foregroundStyle(completed ? .green : enabled ? Color.zest : .gray)
                VStack(alignment: .leading, spacing: 6) {
                    Text(title).font(.display(16))
                    Text(detail).font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).multilineTextAlignment(.leading)
                if enabled { Image(systemName: "chevron.right") }
            }.padding(17).background(enabled && !completed ? Color.milk : .clear, in: .rect(cornerRadius: 15))
        }.buttonStyle(.plain).disabled(!enabled).accessibilityIdentifier("care-step-" + key)
    }
}
