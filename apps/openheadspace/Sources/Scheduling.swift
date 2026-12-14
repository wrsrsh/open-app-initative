import SwiftUI

struct AvailabilityView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var selected = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
    @State private var month = false
    @State private var filters = false
    @State private var expandedGroups = Set<String>()
    @State private var noResults = false
    private var calendar: Calendar { Calendar.current }
    private var care: CareRecords { store.journal.care }
    private var day: Date { calendar.startOfDay(for: selected) }
    private var hours: [Int] {
        var values = [7, 8, 9, 10, 11, 13, 14, 16, 18, 19, 21]
        if calendar.component(.weekday, from: day) == 1 { values = [9, 11, 18] }
        if care.region == "Alaska" || care.region == "Arizona" { values.removeAll { $0 < 9 } }
        return values.filter { hour in
            guard let slot = makeVisit(hour), slot.time > Date() else { return false }
            let timeMatches = !(care.morning || care.afternoon || care.evening) ||
            (care.morning && hour < 12) || (care.afternoon && hour >= 12 && hour < 17) || (care.evening && hour >= 17)
            let topicMatches = care.topics.isEmpty || care.topics.contains(slot.topic)
            return timeMatches && topicMatches && (!care.inNetwork || slot.person != 2)
        }
    }
    private func makeVisit(_ hour: Int) -> DemoVisit? {
        guard let time = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) else { return nil }
        return DemoVisit(id: UUID(), time: time, person: (hour + calendar.component(.day, from: day)) % 3)
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Schedule your appointment")
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Button { filters = true } label: {
                        HStack {
                            Text(care.hasFilters ? "Edit availability filters" : "Filter by availability, preferences")
                                .font(.display(15, weight: .regular)).multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "slider.horizontal.3")
                        }.padding(16).background(Color.milk, in: .rect(cornerRadius: 12))
                    }.buttonStyle(.plain).accessibilityIdentifier("care-filters")
                    VStack(spacing: 17) {
                        HStack {
                            Button { month.toggle() } label: {
                                HStack {
                                    Text(selected.formatted(.dateTime.month(.wide).year())).font(.display(16))
                                    Image(systemName: month ? "chevron.up" : "chevron.down").font(.caption)
                                }
                            }.buttonStyle(.plain).accessibilityIdentifier("calendar-expand")
                            Spacer()
                            Button { page(-1) } label: { Image(systemName: "chevron.left").frame(width: 36, height: 38) }
                                .buttonStyle(.plain).accessibilityLabel("Previous dates")
                            Button { page(1) } label: { Image(systemName: "chevron.right").frame(width: 36, height: 38) }
                                .buttonStyle(.plain).accessibilityLabel("Next dates").accessibilityIdentifier("calendar-next")
                        }
                        if month {
                            DatePicker("Choose a date", selection: $selected, in: calendar.startOfDay(for: Date())..., displayedComponents: .date)
                                .datePickerStyle(.graphical).labelsHidden().accessibilityIdentifier("calendar-month")
                        } else {
                            HStack(spacing: 3) {
                                let start = calendar.dateInterval(of: .weekOfYear, for: selected)?.start ?? selected
                                ForEach(0..<7) { index in
                                    let date = calendar.date(byAdding: .day, value: index, to: start) ?? selected
                                    let active = calendar.isDate(date, inSameDayAs: day)
                                    Button { selected = date } label: {
                                        VStack(spacing: 12) {
                                            Text(date.formatted(.dateTime.weekday(.narrow))).font(.display(12))
                                            Text(String(calendar.component(.day, from: date))).font(.display(14, weight: .medium))
                                                .frame(maxWidth: .infinity, minHeight: 38)
                                                .foregroundStyle(active ? .white : Color.ink)
                                                .background(active ? Color.action : .clear, in: Circle())
                                                .overlay { Circle().stroke(.primary.opacity(active ? 0 : 0.3)) }
                                        }.contentShape(Rectangle())
                                    }.buttonStyle(.plain).disabled(date < calendar.startOfDay(for: Date()))
                                        .opacity(date < calendar.startOfDay(for: Date()) ? 0.32 : 1)
                                        .accessibilityLabel(date.formatted(date: .complete, time: .omitted))
                                }
                            }
                        }
                    }.padding(15).background(Color.milk, in: .rect(cornerRadius: 16))
                    if hours.isEmpty {
                        EmptyShelf(art: .rain, title: "No available times", message: "Try another date or adjust your filters.")
                        OutlineButton("Clear filters") { store.journal.care.clearFilters() }.accessibilityIdentifier("care-clear")
                    } else {
                        slotGroup("Morning", "sun.max.fill", hours.filter { $0 < 12 })
                        slotGroup("Afternoon", "sun.horizon.fill", hours.filter { $0 >= 12 && $0 < 17 })
                        slotGroup("Evening", "moon.stars.fill", hours.filter { $0 >= 17 })
                    }
                }.padding(24)
            }
        }
        .overlay(alignment: .top) {
            if noResults {
                Text("No available times. Try changing the filters or date.")
                    .font(.display(14, weight: .medium)).foregroundStyle(.white)
                    .padding(15).frame(maxWidth: .infinity)
                    .background(Color.midnight, in: .rect(cornerRadius: 14))
                    .padding(.horizontal, 18).allowsHitTesting(false)
                    .accessibilityIdentifier("care-no-results")
                    .task {
                        try? await Task.sleep(for: .seconds(3))
                        if !Task.isCancelled { noResults = false }
                    }
            }
        }
        .sheet(isPresented: $filters, onDismiss: { noResults = hours.isEmpty && care.hasFilters }) {
            AvailabilityFilters(initial: care)
        }
        .onChange(of: selected) { _, _ in noResults = false }
        .onChange(of: care.hasFilters) { _, any in if !any { noResults = false } }
    }

    private func page(_ amount: Int) {
        if let next = calendar.date(byAdding: month ? .month : .weekOfYear, value: amount, to: selected) {
            selected = max(next, calendar.startOfDay(for: Date()))
        }
    }

    @ViewBuilder private func slotGroup(_ title: String, _ icon: String, _ hours: [Int]) -> some View {
        if !hours.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                let more = expandedGroups.contains(title)
                Label(title, systemImage: icon).font(.display(18))
                ForEach(Array(hours.prefix(more ? hours.count : 2)), id: \.self) { hour in
                    if let visit = makeVisit(hour) {
                        Button { store.open(.careFlow(.person(visit))) } label: {
                            HStack {
                                Text(visit.time.formatted(date: .omitted, time: .shortened)).font(.display(15, weight: .medium))
                                Spacer()
                                Text("1").font(.display(13)).frame(width: 28, height: 28).background(.white, in: Circle())
                                Image(systemName: "chevron.right").font(.system(size: 15))
                            }.padding(.horizontal, 17).frame(minHeight: 49).background(Color.milk, in: Capsule())
                        }.buttonStyle(.plain).accessibilityIdentifier("care-slot-" + String(hour))
                    }
                }
                if hours.count > 2 {
                    Button(more ? "Show fewer times" : "Show more") {
                        if more { expandedGroups.remove(title) } else { expandedGroups.insert(title) }
                    }
                        .font(.display(14, weight: .medium)).underline().buttonStyle(.plain)
                        .frame(maxWidth: .infinity, minHeight: 39)
                        .accessibilityIdentifier("expand-times-" + title)
                }
            }
        }
    }
}

struct AvailabilityFilters: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: CareRecords
    init(initial: CareRecords) { _draft = State(initialValue: initial) }

    var body: some View {
        VStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("I’d prefer a sample provider who").font(.display(20))
                    Text("All fields are optional").font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                    Toggle("Show covered examples only", isOn: $draft.inNetwork)
                        .font(.display(16, weight: .medium)).tint(.action)
                        .accessibilityIdentifier("filter-network")
                    Divider()
                    SectionHeading("Is available in the…")
                    choice("Morning", $draft.morning)
                    choice("Afternoon", $draft.afternoon)
                    choice("Evening", $draft.evening)
                    Divider()
                    SectionHeading("Focuses on…")
                    ForEach(["Stress", "Sleep", "Focus"], id: \.self) { topic in
                        choice(topic, Binding(get: { draft.topics.contains(topic) }, set: { flag in
                            if flag { draft.topics.insert(topic) } else { draft.topics.remove(topic) }
                        }))
                    }
                }.padding(24)
            }
            HStack {
                Button("Clear filters") { draft.clearFilters() }
                    .font(.display(15, weight: .medium)).buttonStyle(.plain).frame(maxWidth: .infinity)
                PrimaryButton("Save preferences") {
                    store.journal.care = draft
                    dismiss()
                }.accessibilityIdentifier("filters-save")
            }.padding(.horizontal, 22).padding(.vertical, 12)
        }.padding(.top, 10).presentationDragIndicator(.visible)
    }
    private func choice(_ name: String, _ selected: Binding<Bool>) -> some View {
        Button { selected.wrappedValue.toggle() } label: {
            Label(name, systemImage: selected.wrappedValue ? "checkmark.square.fill" : "square")
                .font(.display(16, weight: .regular)).frame(minHeight: 33)
        }.buttonStyle(.plain).accessibilityIdentifier("filter-" + name)
            .accessibilityAddTraits(selected.wrappedValue ? .isSelected : [])
    }
}

struct DemoPerson: View {
    @EnvironmentObject private var store: PracticeStore
    let visit: DemoVisit
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    VStack(spacing: 13) {
                        HStack { BackButton(filled: false); Spacer() }
                        Text("Meet \(visit.name)").font(.display(23))
                        Artwork(visit.art).frame(width: 138, height: 138).clipShape(Circle())
                    }.padding(.bottom, 24).background(Color.sunshine).padding(.horizontal,-24)
                    Label(visit.person == 2 ? "Sample out-of-network profile" : "Sample in-network profile", systemImage: "checkmark")
                        .font(.display(15)).padding(18).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.milk, in: .rect(cornerRadius: 14))
                    SectionHeading("Topic")
                    Text(visit.topic)
                    SectionHeading("About me")
                    Text("This fictional profile lets you review a time before adding it to the local schedule. It represents no licensed provider or service.")
                        .font(.display(16, weight: .regular)).lineSpacing(5)
                    Text(visit.dayText).font(.display(17))
                    Text(visit.timeText)
                }.padding(.horizontal, 24).padding(.bottom, 23)
            }
            PrimaryButton("Schedule appointment") { store.open(.careFlow(.confirm(visit))) }
                .padding(.horizontal,24).padding(.vertical, 12).accessibilityIdentifier("select-visit")
        }
    }
}

struct ConfirmVisit: View {
    @EnvironmentObject private var store: PracticeStore
    let visit: DemoVisit
    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Confirm appointment")
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 12) {
                        Text("Practice visit with \(visit.name)").font(.display(22))
                        Text(visit.dayText).font(.display(17, weight: .medium))
                        Text(visit.timeText).font(.display(16, weight: .regular))
                        Artwork(visit.art).frame(width: 127, height: 127).clipShape(Circle())
                    }.frame(maxWidth: .infinity).padding(.vertical, 26).background(Color.sunshine)
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Before you continue").font(.display(17))
                        ForEach([
                            "This creates a local sample event only.",
                            "No health service, appointment, or fee is involved.",
                            "You can change or cancel the time in the Care tab."
                        ], id: \.self) { line in
                            Label(line, systemImage: "checkmark").font(.display(15, weight: .regular))
                                .padding(15).frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color.milk, in: .rect(cornerRadius: 13))
                        }
                    }.padding(22)
                }
            }
            PrimaryButton("Confirm demo time") {
                store.journal.care.replaceSample(with: visit)
                if store.journal.care.upcoming != nil { store.choose(.care) }
                else { store.open(.careFlow(.pendingIntro)) }
            }.padding(.horizontal, 24).padding(.vertical, 11).accessibilityIdentifier("confirm-visit")
        }
    }
}

struct PendingVisitIntro: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Spacer()
                SymbolButton("xmark", "Close", filled: false) { store.choose(.care) }
            }.padding(.horizontal, 12)
            ScrollView {
                VStack(spacing: 19) {
                    Artwork(.orbit).frame(width: 195, height: 195).clipShape(Circle()).padding(.top, 21)
                    Text("Sample visit selected").font(.display(17))
                    if let visit = store.journal.care.pending {
                        Text("\(visit.dayText)\n\(visit.timeText)").font(.display(22))
                    }
                    Text("Next, review a fictional intake and an example payment method. The sample time is saved on this device while you finish setup.")
                        .font(.display(16, weight: .regular)).lineSpacing(4).padding(.horizontal, 24)
                }.frame(maxWidth: .infinity).multilineTextAlignment(.center)
            }
            PrimaryButton("Continue to setup") {
                store.path = [.careFlow(.overview)]
            }.accessibilityIdentifier("pending-continue").padding(.horizontal, 24).padding(.bottom, 12)
        }
    }
}

struct IntakeWizard: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var started = false
    @State private var checked = false
    @State private var page = 0
    @State private var populated = Set<Int>()
    @State private var showingPlan = false
    @State private var candidate = "Sample Health"
    @State private var preparing = false
    private var plans: [String] { CareRecords.plans + ["Self-pay"] }
    private var examplePage: Bool { [1,2,3,5,7].contains(page) }
    private var ready: Bool { !examplePage || populated.contains(page) || store.journal.care.intakeStep > page }
    static let steps: [(String, [(String, String)])] = [
        ("Review the sample policies", [("Privacy", "All information is fictional and local."), ("Cancellation", "No fees apply in this demonstration.")]),
        ("Review the sample address", [("Address", "100 Sample Street"), ("City", "Example City"), ("State", "Selected region"), ("ZIP code", "00000")]),
        ("Review the sample phone number", [("Phone", "(202) 555-0100"), ("Text reminders", "Off")]),
        ("Review the sample contact", [("Name", "Morgan Sample"), ("Relationship", "Friend"), ("Phone", "(202) 555-0101")]),
        ("Review the region", [("Region", "Selected region")]),
        ("Review the sample plan", [("Insurer", "Selected plan"), ("Member ID", "EXAMPLE-01")]),
        ("Check the billing preview", [("Payment", "No real charges"), ("Statements", "Disabled")]),
        ("Review the example signature", [("Name", "Alex Sample"), ("Status", "Illustrative only")]),
        ("Your intake preview is complete", [("Next", "Preview a payment method to finish setting up the sample visit.")])
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                SymbolButton("chevron.left", "Back", filled: false) {
                    if started && page > 0 { page -= 1; checked = false }
                    else { store.back() }
                }
                if started { ProgressView(value: Double(page+1), total: 9).tint(.green).padding(.horizontal, 22) }
                Spacer()
                SymbolButton("xmark", "Close", filled: false) { store.choose(.care) }
            }.padding(.horizontal, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 19) {
                    if !started {
                        Artwork(.hill).aspectRatio(1.6, contentMode: .fit).clipShape(.rect(cornerRadius: 15))
                        Text("Tell us about yourself").font(.display(26))
                        Label("Sample intake", systemImage: "clock").font(.display(14, weight: .medium))
                        Text("Review nine steps with fictional details. There are no personal fields to fill out. Nothing is sent, and the example signature has no effect.")
                            .font(.display(17, weight: .regular)).lineSpacing(4)
                        Label("No emergency service", systemImage: "info.circle")
                        Label("Sample data only", systemImage: "shield")
                        Divider()
                        Text("Before you begin").font(.display(21))
                        Text("Every address, contact, plan and signature on the following screens is an example. You don’t need to enter any private information.")
                            .font(.display(16, weight: .regular)).lineSpacing(5)
                        Text("What is saved?").font(.display(19))
                        Text("The app remembers your sample plan, selected time and last completed step on this device. Close the review and return through Care to continue.")
                            .font(.display(16, weight: .regular)).lineSpacing(5)
                        Text("No insurer, clinician or payment service receives these selections.")
                            .font(.display(15, weight: .medium)).accessibilityIdentifier("intake-privacy")
                    } else {
                        Text("\((page + 1) * 100 / 9)% COMPLETE").font(.display(12)).tracking(1.2)
                        Text(Self.steps[page].0).font(.display(23))
                        ForEach(Self.steps[page].1, id: \.0) { title, sample in
                            let value = sample == "Selected region" ? store.journal.care.region : sample == "Selected plan" ? store.journal.care.plan : sample
                            DemoField(title, ready ? value : "—")
                        }
                        if page == 5 {
                            OutlineButton(ready ? "Change sample plan" : "Choose a sample plan") {
                                candidate = store.journal.care.plan
                                showingPlan = true
                            }.accessibilityIdentifier("intake-plan")
                        } else if examplePage && !ready {
                            OutlineButton("Fill with example details") { populated.insert(page) }
                                .accessibilityIdentifier("intake-fill")
                        }
                        if page < 8 {
                            Toggle("Reviewed example", isOn: $checked)
                                .font(.display(16, weight: .medium)).tint(.action)
                                .padding(17).background(Color.milk, in: .rect(cornerRadius: 11))
                                .disabled(!ready)
                                .accessibilityIdentifier("intake-reviewed")
                        }
                    }
                }.padding(24)
            }.id(started ? page : -1)
            PrimaryButton(!started ? "Begin" : page == 8 ? "Finish" : "Next") {
                if !started { started = true; return }
                if page == 8 { preparing = true; return }
                store.journal.care.intakeStep = max(store.journal.care.intakeStep, page + 1)
                page += 1
                checked = false
            }.disabled(started && page < 8 && (!checked || !ready)).padding(.horizontal, 24).padding(.vertical, 12)
                .accessibilityIdentifier("intake-next")
        }.onAppear { page = min(8, store.journal.care.intakeStep) }
        .disabled(preparing)
        .overlay {
            if preparing {
                CareTransition(blue: true) {
                    store.journal.care.intakeStep = 9
                    store.path = [.careFlow(.overview)]
                }
            }
        }
        .sheet(isPresented: $showingPlan) {
            VStack(spacing: 4) {
                HStack {
                    Button("Cancel") { showingPlan = false }
                    Spacer()
                    Button("Done") {
                        store.journal.care.plan = candidate
                        populated.insert(5)
                        checked = false
                        showingPlan = false
                    }.accessibilityIdentifier("commit-sample-plan")
                }.font(.display(17)).padding(18)
                Divider()
                Picker("Example plan", selection: $candidate) {
                    ForEach(plans, id: \.self) { plan in Text(plan).tag(plan) }
                }.pickerStyle(.wheel).accessibilityIdentifier("sample-plans")
            }.presentationDetents([.height(300), .large])
        }
    }
}

struct PaymentPreview: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var card = false
    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Payment method")
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    Text("Preview the payment layout. There’s no charge or card entry.").font(.display(16, weight: .regular))
                    DemoField("Name on card", card ? "Alex Sample" : "—")
                    DemoField("Card number", card ? "DEMO •••• •••• 0000" : "—")
                    HStack { DemoField("Expiry", card ? "12/99" : "—"); DemoField("CVV", card ? "•••" : "—") }
                    DemoField("ZIP code", card ? "00000" : "—")
                    Toggle("Use sample card", isOn: $card).tint(.action).accessibilityIdentifier("sample-card")
                }.padding(24)
            }
            PrimaryButton("Finish preview") {
                var data = store.journal.care
                data.paymentDemo = true
                data.upcoming = data.pending
                data.pending = nil
                store.journal.care = data
                store.open(.careFlow(.success))
            }.disabled(!card || store.journal.care.pending == nil).padding(.horizontal, 24).padding(.vertical, 12)
                .accessibilityIdentifier("finish-payment")
        }
    }
}

struct CareSuccess: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "checkmark.circle.fill").font(.system(size: 117)).foregroundStyle(Color.action)
            Text("You’re all set").font(.display(28))
            Text("Your sample visit appears in Care on this device. No appointment was made.").lineSpacing(5)
            if let visit = store.journal.care.upcoming {
                Text(visit.dayText).font(.display(18))
                Text(visit.timeText)
            }
            Spacer()
            PrimaryButton("Finish") { store.choose(.care) }.accessibilityIdentifier("care-finish")
        }.multilineTextAlignment(.center).padding(24)
    }
}

struct Appointments: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var history = false
    private var past: [DemoVisit] {
        let upcoming = [store.journal.care.upcoming].compactMap { $0 }.filter { $0.end <= Date() }
        return (upcoming + (store.journal.care.archived ?? []) + store.journal.care.canceled).sorted { $0.time > $1.time }
    }
    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "All sessions")
            HStack(spacing: 0) {
                ForEach([false, true], id: \.self) { value in
                    Button { history = value } label: {
                        Text(value ? "History" : "Upcoming").font(.display(16, weight: value == history ? .bold : .regular))
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .overlay(alignment: .bottom) {
                                if value == history { Capsule().fill(Color.ink).frame(width: 80, height: 4) }
                            }
                    }.buttonStyle(.plain).accessibilityIdentifier(value ? "visits-past" : "visits-future")
                }
            }
            Divider()
            ScrollView {
                VStack(spacing: 17) {
                    if history {
                        if past.isEmpty {
                            EmptyShelf(art: .bubbles, title: "Thinking back", message: "Past practice visits will appear here.")
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("visits-history-empty")
                        } else { ForEach(past) { VisitCard(visit: $0, past: true) } }
                    } else if let visit = store.journal.care.upcoming, visit.end > Date() {
                        VisitCard(visit: visit)
                    } else {
                        BookVisitCard()
                        if let visit = store.journal.care.restorable {
                            VStack(spacing: 6) {
                                Text("Last canceled sample").font(.display(16))
                                Text(visit.dayText + " · " + visit.timeText)
                                    .font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                                Button("Undo cancellation") {
                                    store.journal.care.restoreSample(id: visit.id)
                                }
                                .font(.display(16)).frame(minHeight: 44).foregroundStyle(Color.action)
                                .accessibilityIdentifier("visits-undo")
                            }
                            .multilineTextAlignment(.center).padding(.top, 12)
                        }
                    }
                }.padding(24)
            }
        }
    }
}

struct CancellationView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var choice: String?
    @State private var dialog = false
    private let reasons = ["Scheduling conflict", "I’m not ready", "I’d prefer another time", "Something else"]
    var body: some View {
        VStack {
            TopBar()
            Text("Why are you canceling?").font(.display(23))
            Text("The reason is discarded when you leave.").font(.display(14, weight: .regular)).foregroundStyle(.secondary)
            VStack(spacing: 13) {
                ForEach(reasons, id: \.self) { reason in
                    ChoiceRow(title: reason, selected: choice == reason) { choice = reason }
                        .accessibilityIdentifier("cancel-" + reason)
                }
            }.padding(24)
            Spacer()
            PrimaryButton("Continue") { dialog = true }.disabled(choice == nil).padding(24).accessibilityIdentifier("cancel-next")
        }.fullScreenCover(isPresented: $dialog) {
            let visit = store.journal.care.upcoming
            let day = visit.map { " on " + $0.dayText } ?? ""
            PracticeDecision(title: "Confirm cancellation",
                             detail: "Confirm to remove your sample visit\(day) from upcoming sessions.",
                             primary: "Confirm", secondary: "Keep visit", removesItem: true) {
                guard let visit, visit.id == store.journal.care.upcoming?.id else { return }
                store.journal.care.cancelSample()
                store.choose(.care)
            }
        }
    }
}
