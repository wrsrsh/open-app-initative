import SwiftUI

struct ForecastSettings:View {
    @EnvironmentObject private var journal:Journal
    var body:some View {
        Form {
            Section {
                Picker("Cycle length",selection:$journal.book.profile.preferredLength) {
                    ForEach(2...100,id:\.self) {Text("\($0) days").tag($0)}
                }
                Picker("Period length",selection:$journal.book.profile.preferredDuration){
                    ForEach(1...30,id:\.self){Text("\($0) days").tag($0)}
                }
                Toggle("Use logged history",isOn:$journal.book.profile.adapt)
            } footer:{
                Text("Use the middle value from up to six completed cycles. The lengths you choose here apply when relevant history is missing or turned off.")
            }
            Section {
                Toggle("Show period estimates",isOn:$journal.book.profile.forecasts).accessibilityIdentifier("forecasts")
                if journal.prefs.forecasts {
                    LabeledContent("Cycle used",value:"\(journal.history.typical) days")
                    LabeledContent("Period used",value:"\(journal.history.typicalDuration) days")
                }
            } footer:{
                Text("An estimate can’t determine fertility. Do not use calendar dates as birth control.")
            }
            Section {
                Toggle("Display cycle sequence",isOn:Binding(get:{journal.prefs.useSequence==true},set:{journal.book.profile.useSequence=$0}))
                    .accessibilityIdentifier("sequence-toggle")
                HStack(spacing:8) {
                    ForEach(0..<7,id:\.self){i in
                        Text(String(i+(journal.prefs.useSequence==true ? 1:12))).font(.footnote.bold())
                            .foregroundStyle(i<3 ? .white:Color.primary).frame(width:32,height:32)
                            .background(i<3 ? Color.rose:Color.quiet,in:Circle())
                    }
                }
            } footer:{Text("Show the day of your cycle when known on the week strip in Today. Calendar months keep their original dates.")}
            Link("Read about fertility tracking",destination:URL(string:JournalSources.method)!)
        }.navigationTitle("Cycle and estimates").navigationBarTitleDisplayMode(.inline).tint(Color.lagoon)
            .onDisappear { Task {await journal.reschedule()} }
    }
}

struct StyleSettings:View {
    @EnvironmentObject var journal:Journal
    var body:some View {
        List {
            Section {
                NavigationLink {AppearancePanel()} label:{Label("App design settings",systemImage:"paintpalette.fill")}
                    .accessibilityIdentifier("appearance")
                NavigationLink {HealthConnection()} label:{Label("The Health app",systemImage:"heart.fill")}
                    .accessibilityIdentifier("health-connection")
                NavigationLink {LanguagePanel()} label:{Label("Change language",systemImage:"globe")}
                    .accessibilityIdentifier("language")
            }.listRowBackground(Color.raisedPaper)
            Section {
                Toggle("Metric system",isOn:$journal.book.profile.metric).accessibilityIdentifier("metric")
            } footer: { Text("Update the units for weight, temperature and water without changing your original entries.") }
            .listRowBackground(Color.raisedPaper)
        }
        .scrollContentBackground(.hidden).background(Color.cloud)
        .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline).tint(Color.lagoon)
    }
}

struct AppearancePanel:View {
    @EnvironmentObject var journal:Journal
    var body:some View {
        Form {
            Section("APPEARANCE") {
                HStack(spacing:30) {
                    ForEach(["Light","Dark"],id:\.self) { name in
                        let dark=name=="Dark"
                        Button {journal.book.profile.style=name} label:{
                            VStack(spacing:18) {
                                VStack(spacing:13) {
                                    HStack {ForEach(1...7,id:\.self){_ in Circle().fill(.white.opacity(0.7))}}.padding(.top,17)
                                    Spacer()
                                    Capsule().fill(Color.white).frame(width:45,height:13).padding(.bottom,25)
                                    HStack(spacing:3) {
                                        ForEach([Color.white,Color(rose:0xffb7c9),Color(rose:0xd2b8ea),Color(rose:0xa1dfe9)],id:\.self){color in
                                            RoundedRectangle(cornerRadius:4).fill(color).frame(height:47)
                                        }
                                    }
                                    Rectangle().fill(dark ? Color(white:0.18):Color.white).frame(height:50)
                                }.padding(9).frame(maxWidth:.infinity).frame(height:260)
                                    .background(LinearGradient(colors:[dark ? Color.black:Color(rose:0xffe0e3),Color.rose,dark ? Color.black:Color(white:0.93)],startPoint:.top,endPoint:.bottom),in:.rect(cornerRadius:15))
                                Text(name).font(.callout)
                                Image(systemName:journal.prefs.style==name ? "checkmark.circle.fill":"circle")
                                    .font(.title3).foregroundStyle(journal.prefs.style==name ? Color.rose:Color.secondary)
                            }
                        }.buttonStyle(.plain).selectedTrait(journal.prefs.style==name).accessibilityIdentifier("style-"+name)
                    }
                }.padding(.vertical,10)
            }.listRowBackground(Color.raisedPaper)
            Section {
                Button {journal.book.profile.style="System"} label:{
                    HStack {Text("Use device appearance");Spacer();if journal.prefs.style=="System"{Image(systemName:"checkmark")}}
                }.accessibilityIdentifier("style-System")
            }.listRowBackground(Color.raisedPaper)
        }
        .scrollContentBackground(.hidden).background(Color.cloud)
        .navigationTitle("App design settings").navigationBarTitleDisplayMode(.inline)
    }
}

struct LanguagePanel:View {
    @EnvironmentObject var journal:Journal
    @State private var choice:String?
    static let names=["Dansk","Deutsch","繁體中文","简体中文","English","English (US)","Español","Français","日本語","Indonesia","Italiano","한국어","Norsk bokmål","Polski","Português","Русский","Svenska","Suomi","ไทย","Türkçe","Українська","Tiếng Việt"]
    var body:some View {
        List {
            Section {
                ForEach(Self.names,id:\.self){name in
                    Button {
                        if name.hasPrefix("English"){journal.book.profile.language=name}
                        else {choice=name}
                    } label:{
                        HStack(spacing:12) {
                            Image(systemName:"globe").foregroundStyle(Color.lagoon)
                            Text(name).foregroundStyle(.primary)
                            Spacer()
                            if journal.prefs.language==name {Image(systemName:"checkmark").foregroundStyle(Color.lagoon)}
                        }.frame(maxWidth:.infinity,minHeight:44,alignment:.leading).contentShape(.rect)
                    }.buttonStyle(.plain).selectedTrait(journal.prefs.language==name)
                }
            } footer:{Text("This edition currently includes English text. Other languages are preview entries.")}
        }.navigationTitle("Change language").navigationBarTitleDisplayMode(.inline)
            .alert("Translation unavailable",isPresented:Binding(get:{choice != nil},set:{if !$0{choice=nil}})){
                Button("OK",role:.cancel){}
            } message:{Text("\(choice ?? "") isn’t included in this local edition. Your current language is unchanged.")}
    }
}

struct CodeSettings:View {
    @EnvironmentObject var journal:Journal
    @State private var action:CodeGoal?
    @State private var requesting=false
    private var on:Bool {journal.prefs.codeHash != nil}
    var body:some View {
        Form {
            Section {
                Toggle("Secure access",isOn:Binding(get:{on},set:{action=$0 ? .enable:.disable})).accessibilityIdentifier("secure-access")
                if on {Button("Change code"){action = .change}.accessibilityIdentifier("change-code")}
            } footer:{Text("A four-digit code locks this journal when you put the app in the background. There is no online recovery for a forgotten code.")}
            Section {
                Toggle("Device authentication",isOn:Binding(get:{journal.prefs.deviceLock},set:{ desire in
                    requesting=true
                    let previous=journal.routeVersion
                    Task {
                        if await journal.authorizeDeviceLock(), previous==journal.routeVersion, !journal.locked {journal.book.profile.deviceLock=desire}
                        requesting=false
                    }
                })).disabled(requesting)
                Toggle("Cover app preview",isOn:$journal.book.profile.hideInSwitcher)
            } footer:{Text("When enabled, device authentication can reopen the journal. A covered preview hides journal details in the app switcher.")}
            if journal.canLock {
                Button("Lock now"){journal.locked=true}.accessibilityIdentifier("lock-now")
            }
        }.navigationTitle("Access code").navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(item:$action){CodeEntry(mode:$0)}
    }
}

enum CodeGoal:String,Identifiable {case enable,change,disable;var id:String{rawValue}}
struct CodeEntry:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    let mode:CodeGoal
    @State private var buffer=""
    @State private var first=""
    @State private var verified=false
    @State private var note=""
    private var verify:Bool {mode != .enable && !verified}
    private var prompt:String {verify ? "Enter your current access code":first.isEmpty ? "Enter new access code":"Confirm new access code"}
    private func complete(_ input:String) {
        buffer="";note=""
        if verify {
            if journal.matchesCode(input) {
                if mode == .disable {journal.setCode(nil);dismiss()}
                else {verified=true}
            } else {note=journal.lockNotice ?? "Try again"}
        } else if first.isEmpty {first=input}
        else if input==first {journal.setCode(input);first="";dismiss()}
        else {first="";note="The codes didn’t match. Choose your new code again."}
    }
    var body:some View {
        VStack(spacing:13) {
            HStack {CloseFlo();Spacer()}
            Text(prompt).font(.headline).accessibilityIdentifier("code-prompt")
            Spacer()
            PassDots(code:buffer)
            if !note.isEmpty {Text(note).font(.footnote).foregroundStyle(Color.raspberry).multilineTextAlignment(.center)}
            Spacer()
            PassKeys(code:$buffer,complete:complete)
        }.padding(16).background(Color.cloud.ignoresSafeArea())
    }
}

struct ManageJournal:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @State private var removing=false
    @State private var loggedOut=false
    @State private var warning=false
    @State private var panel:FloPanel?
    var body:some View {
        List {
            Section {
                Button {panel = .report} label:{
                    MoreRow(title:"Request information",icon:"info.circle")
                    Text("Review your logged dates and tags in a local PDF.").font(.subheadline).foregroundStyle(.secondary)
                }.buttonStyle(.plain)
                NavigationLink { PrivacyAnswers() } label:{Label("App privacy",systemImage:"lock.shield")}
                Button {loggedOut=true} label:{Label("Sign out",systemImage:"person.crop.circle.badge.minus")}
                    .accessibilityIdentifier("manage-logout")
                Button(role:.destructive) {warning=true} label:{
                    VStack(alignment:.leading,spacing:7) {
                        Label("Delete my journal",systemImage:"trash")
                        Text("Permanently erase the local journal, its profile image, reminders and saved entries.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                }.accessibilityIdentifier("delete-journal")
            }
            Section {
                LabeledContent("Entries",value:String(journal.book.entries.count))
                LabeledContent("Recorded period days",value:String(journal.book.periods.count))
                LabeledContent("Saved items",value:String(journal.prefs.saved.count))
                LabeledContent("Storage",value:journal.book.sample ? "Example journal":"On this device")
            } footer:{Text("Deleting this journal cannot remove copies that you exported or shared. No external account is affected.")}
        }
        .navigationTitle("Manage my data").navigationBarTitleDisplayMode(.inline)
        .signOutAlert($loggedOut)
        .fullScreenCover(item:$panel){PanelContent(panel:$0)}
        .alert("Delete this journal?",isPresented:$warning) {
            Button("Cancel",role:.cancel){}
            Button("Delete journal",role:.destructive){removing=true}
        } message:{Text("All entries in this local journal will be erased permanently. This can’t be undone.")}
        .disabled(removing)
        .overlay {
            if removing {
                ZStack {
                    Color.black.opacity(0.26).ignoresSafeArea()
                    ProgressView("Processing…").padding(26).background(Color.paper,in:.rect(cornerRadius:17))
                        .accessibilityIdentifier("delete-processing")
                }.task {
                    do {try await Task.sleep(for:.milliseconds(journal.testing ? 2100:750))}catch{removing=false;return}
                    journal.erase()
                }
            }
        }
    }
}

struct PrivacyAnswers:View {
    static let answers:[(String,String)] = [
        ("What data do you collect about me?","Your journal stores what you choose to enter. Local settings, chats, report inputs and a selected avatar are kept on your iPhone. This app does not send them to an analytics service."),
        ("How is my data used?","Your entries populate the calendar, your charts, and the reminders you choose. Local conversation cards use your own observations. The sample community and partner profiles are separate from your private entries."),
        ("How can I protect the journal?","Use a device passcode, keep your phone locked and enable Secure access. The journal file uses authenticated encryption with a key stored in the device Keychain. A short journal code is an additional screen lock."),
        ("Who can see my data?","A person with access to an unlocked journal can view it. A report you share is visible to the destination you choose. Privacy controls in this app cannot recall an exported copy."),
        ("How can I manage my data?","Choose Today → Settings to edit your profile, change a goal or manage reminders. Choose a calendar date and open its daily entry to edit or remove a value. Open Manage my data to review or delete the entire local journal."),
        ("How do I change my mind about reminders?","Open Reminders and turn off the schedule. To change iOS permissions, open Notification settings. Private notifications hide details. A custom alert you type may be visible on the lock screen."),
        ("What happens when I sign out?","The journal remains on the device. Reopening it requires the journal code or device authentication if either lock is active. Signing out stops pending journal reminders."),
        ("What about backup and recovery?","This journal is excluded from device backups and there is no remote recovery service. If you delete the app, lose the encryption key or lose the device, your local records may be unrecoverable.")
    ]
    var body:some View {
        List {
            JournalCover(item:JournalLesson.get("privacy")).frame(height:157).listRowInsets(.init()).listRowBackground(Color.clear)
            ForEach(["Data collection","Sharing your data","Managing your data","Additional questions"].indices,id:\.self) {i in
                Section(["Data collection","Sharing your data","Managing your data","Additional questions"][i]){
                    ForEach((i*2)..<(i*2+2),id:\.self){n in
                        let a=Self.answers[n]
                        NavigationLink {
                            ScrollView {
                                VStack(alignment:.leading,spacing:18) {
                                    Text(a.0).floHeading(25)
                                    Text(a.1).lineSpacing(5)
                                }.padding(20)
                            }.navigationTitle("Privacy & security")
                        } label:{ Text(a.0).underline().font(.callout).fixedSize(horizontal:false,vertical:true) }
                            .accessibilityIdentifier("privacy-answer-\(n)")
                    }
                }
            }
        }.navigationTitle("Privacy & security").navigationBarTitleDisplayMode(.inline)
    }
}
