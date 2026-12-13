import SwiftUI

enum EditorModal: Identifiable {
    case categories, weight, temperature, notes, sleep, test, reminder(String), water, graph(String)
    var id: String {
        switch self {
        case .categories:"categories"
        case .weight:"weight"
        case .temperature:"temperature"
        case .notes:"notes"
        case .sleep:"sleep"
        case .test:"test"
        case .reminder(let name):"reminder-\(name)"
        case .water:"water"
        case .graph(let name):"graph-\(name)"
        }
    }
}

struct EntryEditor: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var journal: Journal
    let initialGroup: String
    @State private var date: JournalDay?
    @State private var drafts = [Int:DayEntry]()
    @State private var search = ""
    @State private var modal: EditorModal?
    @State private var confirm = false
    @State private var loaded = false
    @FocusState private var typing: Bool
    private var day: JournalDay { date ?? journal.selected }
    private var entry: DayEntry {
        get { drafts[day.id] ?? journal.book.answer(day) }
        nonmutating set { drafts[day.id] = newValue }
    }
    private var pending: Bool {
        drafts.contains { key,value in value != journal.book.answer(JournalDay(ordinal:key)) }
    }
    private var groups: [TagGroup] {
        var keys = journal.prefs.suggestedCategories ? JournalPreferences().categories : journal.prefs.categories
        if journal.book.periods.contains(day.id) {keys.insert("Flow",at:0)}
        if !initialGroup.isEmpty && !keys.contains(initialGroup) {keys.append(initialGroup)}
        return keys.compactMap(TagShelf.find).filter { group in
            search.isEmpty || group.label.localizedCaseInsensitiveContains(search) ||
                group.tags.contains(where:{$0.localizedCaseInsensitiveContains(search)})
        }
    }
    private var title: String {
        if day == journal.today { return "Today" }
        if day.distance(to:journal.today) == 1 { return "Yesterday" }
        return day.formatted("MMM d, EEE")
    }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:4) {
                CircleButton("chevron.left","Previous day",id:"entry-previous"){move(-1)}
                Spacer()
                VStack(spacing:2) {
                    Text(title).font(.headline)
                    if let n = journal.history.nthDay(day) {
                        Text("Cycle day \(n)").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                CircleButton("chevron.right","Next day",id:"entry-next"){move(1)}.disabled(day>=journal.today)
            }.padding(.top,12).padding(.horizontal,6)
            InlineSearch(query:$search,id:"entry-search").focused($typing).padding(.horizontal,14).padding(.vertical,10)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:13) {
                        if search.isEmpty {
                            if !journal.book.periods.contains(day.id) {
                                suggested
                            }
                            HStack {
                                Text("Categories").floHeading(20)
                                Spacer()
                                Button("Edit"){modal = .categories}.accessibilityIdentifier("edit-categories")
                            }.padding(.vertical,5)
                        }
                        if groups.isEmpty {
                            ContentUnavailableView.search(text:search)
                        }
                        ForEach(groups) { group in
                            groupCard(group).id(group.id)
                        }
                        Text("Save with Apply. A reminder you explicitly save has its own settings.")
                            .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                            .frame(maxWidth:.infinity).padding(.vertical,9)
                    }.padding(.horizontal,15).padding(.vertical,10)
                }
                .scrollDismissesKeyboard(.immediately)
                .onAppear {
                    guard !loaded else {return}
                    loaded = true
                    if !initialGroup.isEmpty {
                        Task { @MainActor in
                            await Task.yield()
                            proxy.scrollTo(initialGroup,anchor:.top)
                        }
                    }
                }
            }
            HStack(spacing:9) {
                if pending {
                    CircleButton("xmark","Discard",id:"entry-cancel"){confirm = true}
                    FloAction("Apply",id:"entry-apply") { save() }
                } else {
                    Button("Close") {dismiss()}.frame(maxWidth:.infinity,minHeight:40)
                        .font(.headline).accessibilityIdentifier("entry-close")
                }
            }
            .padding(.horizontal,16).padding(.vertical,8).background(.ultraThinMaterial)
        }
        .background(Color.cloud)
        .interactiveDismissDisabled(pending)
        .sheet(item:$modal) { target in editor(target).presentationCornerRadius(21) }
        .confirmationDialog("Discard your entries?",isPresented:$confirm,titleVisibility:.visible) {
            Button("Discard",role:.destructive){dismiss()}
            Button("Keep editing",role:.cancel){}
        }
    }
    private var suggested: some View {
        let tags = ["Creamy","Calm","Cravings","Fatigue"]
        return JournalCard {
            Text("What are you feeling today?").font(.headline)
            HStack(alignment:.top,spacing:4) {
                ForEach(tags,id:\.self) { name in
                    SymptomChoice(tag:name,selected:entry.tags.contains(name),large:true){toggle(name)}
                }
            }
        }
    }
    @ViewBuilder private func groupCard(_ group: TagGroup) -> some View {
        JournalCard {
            switch group.id {
            case "Water": waterControls
            case "Weight": measurement(false)
            case "Temperature": measurement(true)
            case "Sleep": restCard
            case "Notes": noteCard
            default:
                Text(group.label).font(.headline).accessibilityIdentifier("group-"+group.id)
                if group.id == "Ovulation test" {
                    Button {
                        modal = .test
                    } label: {
                        Label(entry.tests.isEmpty ? "Log ovulation test":"\(entry.tests.count) saved tests",systemImage:"plus.circle.fill")
                            .font(.subheadline.weight(.medium)).padding(.horizontal,10).padding(.vertical,8)
                            .background(Color.lagoon.opacity(0.11),in:Capsule())
                    }.tint(Color.lagoon).accessibilityIdentifier("record-test")
                }
                ChipLayout(gap:10) {
                    ForEach(group.tags.filter{ search.isEmpty || group.label.localizedCaseInsensitiveContains(search) || $0.localizedCaseInsensitiveContains(search) },id:\.self) { name in
                        SymptomChoice(tag:name,selected:entry.tags.contains(name)){toggle(name)}
                    }
                }
                if ["Pills","Contraceptives"].contains(group.id) {
                    Divider()
                    let plan = journal.reminder(group.id == "Pills" ? "pill":"oral")
                    if plan.enabled {
                        Label(plan.label + " · " + plan.display,systemImage:plan.icon)
                            .font(.subheadline).foregroundStyle(Color.journalBlue)
                    }
                    Button {modal = .reminder(group.id=="Pills" ? "pill":"oral")} label:{
                        MoreRow(title:"Set up reminders",value:"")
                    }.buttonStyle(.plain).accessibilityIdentifier("remind-"+group.id)
                }
            }
        }
    }
    private func toggle(_ name:String) {
        var update = entry
        TagShelf.select(name,in:&update.tags)
        if name == "Didn’t take tests", update.tags.contains(name) { update.tests.removeAll() }
        entry = update
        typing = false
    }
    private var waterControls: some View {
        VStack(alignment:.leading,spacing:13) {
            HStack {
                Label("Water",systemImage:"drop.fill").foregroundStyle(Color.journalBlue).font(.headline)
                Spacer()
                small("minus","Remove a glass",id:"water-less") {entry.water = max(0,entry.water-journal.prefs.glass)}
                    .disabled(entry.water==0)
                small("plus","Add a glass",id:"water-more") {entry.water = min(1000,entry.water+journal.prefs.glass)}
            }
            HStack(alignment:.firstTextBaseline,spacing:4) {
                Text(waterValue(entry.water)).floHeading(36).accessibilityIdentifier("current-water")
                Text("/ \(waterValue(journal.prefs.waterTarget)) \(journal.prefs.metric ? "mL":"fl. oz.")").font(.headline)
            }
            ProgressView(value:Double(min(entry.water,journal.prefs.waterTarget)),total:Double(max(1,journal.prefs.waterTarget))).tint(Color.journalBlue)
            Button {modal = .water} label:{ MoreRow(title:"Reminders and settings") }
                .buttonStyle(.plain).accessibilityIdentifier("water-settings")
        }
    }
    private func waterValue(_ amount:Int) -> String { journal.prefs.metric ? String(Int((Double(amount)*29.57352956).rounded())) : String(amount) }
    private func measurement(_ temp:Bool) -> some View {
        let kind = temp ? "Temperature":"Weight"
        let value = temp ? entry.temperatureF:entry.pounds
        let metric = journal.prefs.metric
        let converted = value.map{ v in metric ? (temp ? (v-32)*5/9:v*0.45359237) : v }
        return VStack(alignment:.leading,spacing:12) {
            HStack {
                Label(temp ? "Basal temperature":"Weight",systemImage:temp ? "thermometer.medium":"scalemass.fill")
                    .foregroundStyle(temp ? Color.raspberry:Color.secondary).font(.headline)
                Spacer()
                if value != nil {
                    small("trash","Clear "+kind,id:"clear-"+kind) {
                        if temp {entry.temperatureF=nil} else {entry.pounds=nil}
                    }
                }
                small("pencil","Log "+kind,id:"write-"+kind){modal = temp ? .temperature:.weight}
            }
            if let converted {
                HStack(alignment:.firstTextBaseline) {
                    Text(String(format:temp ? "%.2f":"%.1f",converted)).floHeading(33)
                    Text(temp ? (metric ? "°C":"°F") : (metric ? "kg":"lbs.")).font(.headline)
                }
            } else {
                Text(temp ? "Log your temperature":"Log your weight").foregroundStyle(.secondary).font(.subheadline)
            }
            Button {modal = .graph(kind)} label:{ MoreRow(title:"View chart") }
                .buttonStyle(.plain).accessibilityIdentifier("chart-"+kind)
        }
    }
    private var restCard: some View {
        HStack {
            VStack(alignment:.leading,spacing:8) {
                Label("Sleep and energy",systemImage:"moon.stars.fill").font(.headline).foregroundStyle(Color.lavender)
                Text(entry.sleep.map{"\(hoursMinutes($0)) asleep"} ?? "Add your own sleep time").foregroundStyle(.secondary)
                if let energy = entry.energy {Text("Energy · \(energy)%").font(.subheadline)}
            }
            Spacer()
            small("pencil","Log sleep",id:"write-Sleep"){modal = .sleep}
        }
    }
    private var noteCard: some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Label("Notes",systemImage:"note.text").font(.headline).foregroundStyle(Color.lagoon)
                Spacer()
                if !entry.note.isEmpty {
                    small("trash","Clear notes",id:"clear-Notes") { entry.note = "" }
                }
                small("pencil","Edit notes",id:"write-Notes"){modal = .notes}
            }
            Text(entry.note.isEmpty ? "Add notes, symptoms or how you’ve been feeling.":entry.note)
                .font(.subheadline).foregroundStyle(entry.note.isEmpty ? Color.secondary:Color.primary)
                .lineLimit(5)
        }
    }
    private func small(_ icon:String,_ label:String,id:String,action:@escaping()->Void) -> some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:16,weight:.medium)).frame(width:39,height:39)
                .background(Color.quiet,in:Circle())
        }.buttonStyle(.plain).accessibilityLabel(label).accessibilityIdentifier(id)
    }
    @ViewBuilder private func editor(_ target: EditorModal) -> some View {
        switch target {
        case .weight,.temperature:
            let temp = target.id == "temperature"
            MeasureWheel(temperature:temp,metric:journal.prefs.metric,initial:temp ? entry.temperatureF:entry.pounds) { number in
                if temp {entry.temperatureF=number} else {entry.pounds=number}
            }.presentationDetents([.height(345)])
        case .notes: DailyNote(initial:entry.note) {entry.note=$0}
        case .sleep: RestEditor(initial:entry) {entry=$0}
        case .test:
            TestRecorder(initial:entry.tests) { tests in
                entry.tests = tests
                if !tests.isEmpty {entry.tags.remove("Didn’t take tests")}
            }.presentationDetents([.medium,.large])
        case .categories: CategoryEditor()
        case .graph(let name): GraphsScreen(initial:name,additional:drafts)
        case .reminder(let id): ReminderEditor(original:journal.reminder(id))
        case .water: WaterPreferences()
        }
    }
    private func move(_ n:Int) {
        let next = day.advanced(by:n)
        if next<=journal.today { date=next }
    }
    private func save() {
        var updated = journal.book
        for (key,value) in drafts where key <= journal.today.ordinal {
            updated.set(value,on:JournalDay(ordinal:key))
        }
        journal.book=updated
        journal.selected=day
        journal.lastLog = .now
        dismiss()
    }
}

struct DailyNote: View {
    @Environment(\.dismiss) var dismiss
    let initial: String
    let commit: (String) -> Void
    @State private var text = ""
    @FocusState private var focus: Bool
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                CloseFlo()
                Spacer()
                Button("Clear"){text=""}.disabled(text.isEmpty)
            }
            Text("My notes").floHeading(28).padding(.horizontal,10)
            TextEditor(text:$text)
                .scrollContentBackground(.hidden).focused($focus)
                .accessibilityIdentifier("private-note")
                .overlay(alignment:.topLeading) {
                    if text.isEmpty {
                        Text("Add notes, any extra symptoms, or how you’ve been feeling.")
                            .foregroundStyle(.secondary).padding(.top,8).padding(.leading,5).allowsHitTesting(false)
                    }
                }.padding(.horizontal,6)
            FloAction("Done",id:"note-done") {
                commit(text.trimmingCharacters(in:.whitespacesAndNewlines))
                dismiss()
            }.padding(.bottom,9)
        }.padding(.horizontal,16).padding(.top,9).background(Color.cloud)
            .onAppear {text=initial;focus=true}
            .interactiveDismissDisabled(text != initial)
    }
}

struct CategoryEditor: View {
    @EnvironmentObject var journal: Journal
    @Environment(\.dismiss) var dismiss
    @State private var edit = EditMode.inactive
    private var hidden: [String] {JournalPreferences().categories.filter{!journal.prefs.categories.contains($0)}}
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Suggested categories",isOn:$journal.book.profile.suggestedCategories).tint(Color.rose)
                        .accessibilityIdentifier("suggested-toggle")
                        .onChange(of:journal.prefs.suggestedCategories) { _,on in edit = on ? .inactive : .active }
                } header: {
                    Text("Add, remove and rearrange categories. Your entries stay in your journal when you hide a category.")
                        .font(.footnote).textCase(nil).padding(.bottom,6)
                }
                Section {
                    if journal.prefs.suggestedCategories {
                        ForEach(JournalPreferences().categories,id:\.self) { id in Text(TagShelf.find(id)?.label ?? id) }
                    } else {
                        ForEach(journal.prefs.categories,id:\.self) { id in
                            Text(TagShelf.find(id)?.label ?? id)
                                .accessibilityIdentifier("category-"+id)
                                .accessibilityAction(named:"Move up") {
                                    if let n=journal.prefs.categories.firstIndex(of:id), n>0 {
                                        journal.book.profile.categories.swapAt(n,n-1)
                                    }
                                }
                        }
                        .onMove { from,to in journal.book.profile.categories.move(fromOffsets:from,toOffset:to) }
                        .onDelete { index in journal.book.profile.categories.remove(atOffsets:index) }
                    }
                }
                if !journal.prefs.suggestedCategories && !hidden.isEmpty {
                    Section("Hidden categories") {
                        ForEach(hidden,id:\.self) { id in
                            Button {journal.book.profile.categories.append(id)} label:{
                                Label(TagShelf.find(id)?.label ?? id,systemImage:"plus.circle.fill")
                            }.tint(Color.lagoon)
                        }
                    }
                }
                if journal.book.periods.contains(journal.selected.id) {
                    Section {
                        Label("Menstrual flow stays at the top on period days.",systemImage:"pin.fill")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .environment(\.editMode,$edit)
            .onAppear {edit = journal.prefs.suggestedCategories ? .inactive:.active}
            .navigationTitle("Edit categories").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.cancellationAction){Button("Done"){dismiss()}.accessibilityIdentifier("category-done")} }
        }
    }
}
