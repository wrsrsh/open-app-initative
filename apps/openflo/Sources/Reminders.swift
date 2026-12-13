import SwiftUI

struct RemindersScreen: View {
    @EnvironmentObject private var journal: Journal
    @State private var editor: JournalReminder?
    @State private var pendingDelete: JournalReminder?
    var body: some View {
        List {
            Section {
                ForEach(journal.prefs.reminders) { plan in
                    Button { editor=plan } label: {
                        HStack {
                            SoftIcon(symbol:plan.icon,color:.journalBlue,size:34,solid:true)
                            MoreRow(title:plan.label,value:plan.enabled ? plan.display:"Off")
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("reminder-"+plan.id)
                        .swipeActions {
                            if !JournalReminder.defaults.contains(where:{$0.id==plan.id}) {
                                Button("Delete",role:.destructive) {pendingDelete=plan}
                            }
                        }
                }
            } footer: {
                Text("Reminders are scheduled on this device. Private notifications hide your journal details. Time-limited reminders refresh when you open the app.")
            }
            Section {
                Button { editor=JournalReminder(id:UUID().uuidString,label:"My reminder") } label:{
                    Label("New reminder",systemImage:"plus.circle.fill")
                }.accessibilityIdentifier("new-reminder")
                if let url=URL(string:UIApplication.openNotificationSettingsURLString) {
                    Link("Notification settings",destination:url)
                }
            }
        }.navigationTitle("Reminders").navigationBarTitleDisplayMode(.inline)
            .sheet(item:$editor) { ReminderEditor(original:$0) }
            .alert("Delete this reminder?",isPresented:Binding(get:{pendingDelete != nil},set:{if !$0{pendingDelete=nil}})) {
                Button("Delete",role:.destructive) {
                    journal.book.profile.reminders.removeAll{$0.id==pendingDelete?.id}
                    Task {await journal.reschedule()}
                }
                Button("Cancel",role:.cancel) {}
            }
    }
}

struct WaterPreferences: View {
    @EnvironmentObject var journal: Journal
    @Environment(\.dismiss) var dismiss
    @State private var target=72
    @State private var amount=8
    @State private var editing=false
    @State private var loaded=false
    private func description(_ n:Int) -> String {
        journal.prefs.metric ? "\(Int((Double(n)*29.57352956).rounded())) mL":"\(n) fl. oz."
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Water goal",selection:$target) {
                        ForEach(1...256,id:\.self) { Text(description($0)).tag($0) }
                    }.pickerStyle(.navigationLink)
                } footer: {Text("Choose a daily goal if you want to track your intake.")}
                Picker("Container volume",selection:$amount) {
                    ForEach(1...64,id:\.self) {Text(description($0)).tag($0)}
                }.pickerStyle(.navigationLink)
                Section("Reminders") {
                    let plan=journal.reminder("water")
                    Button {editing=true} label:{
                        MoreRow(title:"Drink water",value:plan.enabled ? "On":"Off")
                        if plan.enabled {
                            Text("\(plan.display) – \(plan.endDisplay ?? plan.display) · every \(plan.interval) h")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("edit-water-reminder")
                }
            }.navigationTitle("Water intake settings").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction){ CloseFlo() }
                    ToolbarItem(placement:.confirmationAction) {
                        Button("Save") {
                            var profile=journal.prefs
                            profile.waterTarget=target
                            profile.glass=amount
                            journal.prefs=profile
                            dismiss()
                        }.accessibilityIdentifier("water-save")
                    }
                }
                .sheet(isPresented:$editing) {ReminderEditor(original:journal.reminder("water"))}
        }.tint(Color.lagoon).onAppear {
            if !loaded {
                target=journal.prefs.waterTarget
                amount=journal.prefs.glass
                loaded=true
            }
        }
    }
}

struct ReminderEditor: View {
    @EnvironmentObject private var journal: Journal
    @Environment(\.dismiss) private var dismiss
    @State private var plan: JournalReminder
    @State private var saving=false
    @State private var failure:String?
    @State private var times=1
    @State private var expandedTime: String?
    @FocusState private var nameEntry:Bool
    private let original:JournalReminder
    init(original:JournalReminder) {
        self.original=original
        _plan=State(initialValue:original)
        _times=State(initialValue:max(1,1+(original.additionalHours?.count ?? 0)))
    }
    private var water:Bool {plan.id=="water"}
    private var pill:Bool {["oral","pill"].contains(plan.id)}
    private func time(_ end:Bool=false) -> Binding<Date> {
        Binding(get:{
            let hour=end ? plan.endHour ?? 18:plan.hour
            let minute=end ? plan.endMinute ?? plan.minute:plan.minute
            return Calendar.current.date(bySettingHour:hour,minute:minute,second:0,of:.now) ?? .now
        },set:{ date in
            let hour=Calendar.current.component(.hour,from:date)
            if end {
                plan.endHour=hour
                plan.endMinute=Calendar.current.component(.minute,from:date)
            }
            else {
                if plan.endHour != nil && plan.endMinute == nil {plan.endMinute=plan.minute}
                plan.hour=hour
                plan.minute=Calendar.current.component(.minute,from:date)
            }
        })
    }
    @ViewBuilder private func timeWheel(end:Bool) -> some View {
        let key = end ? "end":"start"
        let title = end ? "End time":"Start time"
        let value = time(end)
        Button {
            withAnimation(.snappy) {expandedTime = expandedTime == key ? nil:key}
        } label:{
            HStack {
                Text(title).foregroundStyle(Color.primary)
                Spacer()
                Text(value.wrappedValue,style:.time).foregroundStyle(Color.lagoon)
            }.contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("reminder-"+key)
        .accessibilityValue(value.wrappedValue.formatted(date:.omitted,time:.shortened))
        if expandedTime == key {
            DatePicker(title,selection:value,displayedComponents:.hourAndMinute)
                .labelsHidden().datePickerStyle(.wheel)
                .frame(maxWidth:.infinity)
                .accessibilityIdentifier("time-wheel-"+key)
        }
    }
    private var valid:Bool {
        !saving && (!plan.enabled || (!plan.label.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && !plan.times.isEmpty && (!pill || times==plan.times.count)))
    }
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(water ? "Drink water":"Reminder",isOn:$plan.enabled).accessibilityIdentifier("reminder-switch")
                }
                if plan.enabled {
                    if !water {
                        Section {
                            TextField(pill ? "Pill name":"Name",text:$plan.label)
                                .focused($nameEntry).accessibilityIdentifier("reminder-name")
                            if pill {
                                Stepper("Number of reminders a day    \(times)",value:$times,in:1...6)
                                    .onChange(of:times) {_,count in
                                        var extra=Array((plan.additionalHours ?? []).prefix(count-1))
                                        while extra.count<count-1 {
                                            let next=((extra.last ?? plan.hour)+1)%24
                                            extra.append(next)
                                        }
                                        plan.additionalHours=extra.isEmpty ? nil:extra
                                    }
                            }
                        }
                    }
                    Section {
                        if water {
                            timeWheel(end:false)
                            timeWheel(end:true)
                            Picker("Interval",selection:$plan.interval) {
                                ForEach(1...12,id:\.self) { Text("\($0) h").tag($0) }
                            }
                        } else {
                            DatePicker("Reminder 1",selection:time(),displayedComponents:.hourAndMinute)
                                .accessibilityIdentifier("reminder-start")
                        }
                        if pill { extraTimes }
                    } header:{ if !water {Text("Reminder time")} }
                    footer:{
                        if plan.times.isEmpty {Text("Choose an end time after the start.").foregroundStyle(Color.raspberry)}
                        else if water {Text("A reminder every \(plan.interval) hours between the start and end time.")}
                        else if plan.id=="period" {Text("A single reminder on your next estimated start day. This needs a logged period and forecasts turned on.")}
                        else if pill && times != plan.times.count {Text("Pick a different time for each reminder.").foregroundStyle(Color.raspberry)}
                    }
                    Section {
                        Toggle("Private notification",isOn:$plan.privateText)
                        if !plan.privateText {
                            TextField("Custom reminder text",text:$plan.message,axis:.vertical)
                                .lineLimit(1...3).accessibilityIdentifier("reminder-message")
                        }
                    } footer:{Text("When private, notifications show only “A reminder you scheduled is ready.”")}
                    if !water && plan.id != "period" {
                        Section {
                            Toggle("End date",isOn:Binding(get:{plan.end != nil},set:{plan.end = $0 ? journal.today.advanced(by:7):nil}))
                            if let end=plan.end {
                                DatePicker("Last day",selection:Binding(get:{end.localNoon},set:{plan.end=JournalDay($0)}),in:journal.today.localNoon...,displayedComponents:.date)
                            }
                        } footer: {Text("No notifications will be scheduled after this date. Open the app regularly to refresh the next 28 days.")}
                    }
                    if pill { pillOptions }
                }
            }.scrollDismissesKeyboard(.interactively)
                .navigationTitle(water ? "Drink water":"Reminder").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction) {CloseFlo()}
                    ToolbarItem(placement:.confirmationAction) {
                        Button("Done") {
                            nameEntry=false
                            saving=true
                            Task {
                                if await journal.applyReminder(plan) {dismiss()}
                                else {failure=journal.message ?? "The reminder could not be saved."; journal.message=nil}
                                saving=false
                            }
                        }.disabled(!valid).accessibilityIdentifier("reminder-done")
                    }
                }.alert("Reminder unavailable",isPresented:Binding(get:{failure != nil},set:{if !$0{failure=nil}})) {
                    Button("OK",role:.cancel) {}
                } message:{ Text(failure ?? "") }
        }.tint(pill ? .journalBlue:.lagoon)
    }
    @ViewBuilder private var extraTimes:some View {
        ForEach(0..<(times-1),id:\.self) { i in
            Picker("Reminder \(i+2)",selection:Binding(get:{
                guard let hours=plan.additionalHours,hours.indices.contains(i) else {return plan.hour}
                return hours[i]
            },set:{
                if plan.additionalHours?.indices.contains(i)==true { plan.additionalHours?[i]=$0 }
            })) {
                ForEach(0..<24,id:\.self) {hour in
                    let date=Calendar.current.date(bySettingHour:hour,minute:plan.minute,second:0,of:.now) ?? .now
                    Text(date.formatted(date:.omitted,time:.shortened)).tag(hour)
                }
            }
        }
    }
    private var pillOptions:some View {
        Section("Icon for this reminder") {
            HStack(spacing:12) {
                ForEach(["pills.fill","capsule.fill","pill.fill","circle.fill"],id:\.self) { name in
                    Button {plan.icon=name} label:{
                        SoftIcon(symbol:name,color:.journalBlue,size:52,solid:true)
                            .overlay(alignment:.bottomTrailing) {
                                if plan.icon==name {Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.lagoon,.white)}
                            }
                    }.buttonStyle(.plain).selectedTrait(plan.icon==name).accessibilityIdentifier("pill-icon-"+name)
                }
            }
            Label("To log an entry, use the + button on Today and open Pills.",systemImage:"plus.circle")
                .font(.subheadline)
        }.listRowBackground(Color.clear)
    }
}
