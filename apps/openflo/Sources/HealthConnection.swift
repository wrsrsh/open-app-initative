import SwiftUI
import HealthKit

private enum StepReader {
    enum Problem:Error {case unsupported,dayChanged}
    /// Read only, for this one review. An empty result can mean denial or a day with no data.
    static func readToday(_ day:JournalDay) async throws -> Int? {
        guard HKHealthStore.isHealthDataAvailable() else {throw Problem.unsupported}
        let stepCount = HKQuantityType(.stepCount)
        let store = HKHealthStore()
        try await store.requestAuthorization(toShare:[],read:[stepCount])
        try Task.checkCancellation()
        guard JournalDay(.now) == day else { throw Problem.dayChanged }
        var calendar=Calendar(identifier:.gregorian)
        calendar.timeZone = .current
        let start=calendar.startOfDay(for:.now)
        let times=HKQuery.predicateForSamples(withStart:start,end:Date.now,options:.strictStartDate)
        let descriptor=HKStatisticsQueryDescriptor(predicate:.quantitySample(type:stepCount,predicate:times),options:.cumulativeSum)
        let stats=try await descriptor.result(for:store)
        return stats?.sumQuantity().map{Int($0.doubleValue(for:.count()).rounded())}
    }
}

struct HealthConnection:View {
    @EnvironmentObject private var journal:Journal
    @State private var permission=false
    @State private var status:String?
    @State private var preview:Int?
    @State private var previewDay:JournalDay?
    @State private var task:Task<Void,Never>?
    @State private var scenario = "Available"
    private var connected:Bool { journal.prefs.healthPreference == true }
    private func disconnect(){
        task?.cancel()
        task=nil
        preview=nil
        previewDay=nil
        journal.book.profile.healthPreference=false
        status="Disconnected. Saved entries are unchanged. You can remove system permission separately in Health."
    }
    private func read(){
        task?.cancel()
        preview=nil
        previewDay=nil
        status=nil
        let day=journal.today
        task = Task {@MainActor in
            defer {if !Task.isCancelled {task=nil}}
            do {
                let value:Int?
                if journal.testing || journal.book.sample {
                    // A sample journal cannot query the Health store, including outside of tests.
                    switch scenario {
                    case "Available": value=6248
                    case "Unavailable": throw StepReader.Problem.unsupported
                    case "Partial": value=1244
                    default: value=nil
                    }
                } else { value=try await StepReader.readToday(day) }
                try Task.checkCancellation()
                guard day==journal.today else {throw StepReader.Problem.dayChanged}
                journal.book.profile.healthPreference=true
                if let value {
                    preview=value
                    previewDay=day
                    let sample=journal.book.sample || journal.testing
                    status=sample ? (scenario=="Partial" ? "Partial sample. Other sources are unavailable.":"Example data only. No system access was requested."):"Review today’s count before saving it."
                } else {
                    if journal.testing || journal.book.sample {status="Example — \(scenario). No values are available for review."}
                    else {status="No steps were available. This can mean there is no data for today or the Health app isn’t sharing it."}
                }
            } catch {
                guard !Task.isCancelled else {return}
                switch error {
                case StepReader.Problem.unsupported: status="Health is unavailable on this device."
                case StepReader.Problem.dayChanged: status="A new day has begun. Request a fresh review."
                default: status="The request could not be completed. You can keep using the journal offline."
                }
            }
        }
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:20) {
                Toggle("Connect to the Health app",isOn:Binding(get:{connected},set:{on in if on {permission=true} else {disconnect()}}))
                    .tint(Color.lagoon).padding().background(Color.raisedPaper).accessibilityIdentifier("health-toggle")
                VStack(alignment:.leading,spacing:19) {
                    Text(connected ? "Review your connection":"Why connect to Health?").font(.callout).foregroundStyle(.secondary)
                    if connected {
                        hint("heart.fill","Open Health to check sharing settings.")
                        hint("person.crop.circle","Select your profile and choose Apps.")
                        hint("leaf.fill","Choose OpenFlo and check permission to read Steps.")
                        Text("The switch records your preference. It can’t verify whether you gave access. Steps are requested only when you tap Review.").font(.footnote).foregroundStyle(.secondary)
                    } else {
                        hint("shoeprints.fill","Review today’s steps in the journal.")
                        hint("hand.raised.fill","You choose whether to save the count. The journal writes nothing to Health.")
                        hint("lock.fill","No background sync or upload.")
                    }
                    if journal.testing || journal.book.sample {
                        Picker("Example connection",selection:$scenario){
                            ForEach(["Available","Unavailable","Declined","Partial","Revoked"],id:\.self){ Text($0) }
                        }.pickerStyle(.menu).accessibilityIdentifier("health-scenario")
                        Text("Demo mode uses invented data only.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if task != nil {ProgressView("Reviewing…")}
                    if let status {Text(status).font(.callout).accessibilityIdentifier("health-notice")}
                    if let preview, let day=previewDay {
                        JournalCard {
                            Text("\(preview) steps").floHeading(26)
                            if let old=journal.book.answer(day).steps { Text("Saving replaces the previous count of \(old).").font(.caption) }
                            FloAction("Save for today",id:"health-save",enabled:day==journal.today){
                                guard journal.today==day else {return}
                                var entry=journal.book.answer(day)
                                entry.steps=preview
                                journal.setEntry(entry,on:day)
                                self.preview=nil
                                self.previewDay=nil
                                status="Saved to your local journal."
                            }
                        }
                    }
                    if connected {FloAction("Review today’s steps",id:"health-refresh",enabled:task==nil,action:read)}
                    else {
                        VStack(spacing:19) {
                            Image(systemName:"heart.fill").font(.system(size:108)).foregroundStyle(LinearGradient(colors:[.pink,Color.rose,.orange],startPoint:.top,endPoint:.bottom)).overlay(Image(systemName:"shoeprints.fill").font(.largeTitle).foregroundStyle(.white))
                            Image(systemName:"chevron.down").foregroundStyle(.secondary)
                            PetalMark().fill(Color.rose).frame(width:71,height:71)
                        }.frame(maxWidth:.infinity)
                    }
                }.padding(.horizontal,18)
            }.padding(.vertical,20)
        }.background(Color.cloud).navigationTitle("The Health app").navigationBarTitleDisplayMode(.inline)
        .alert("Review today’s steps?",isPresented:$permission) {
            Button("Continue"){read()}
            Button("Cancel",role:.cancel){}
        } message:{
            Text(journal.book.sample || journal.testing ? "Only the example connection will be used. Settings on this device are unaffected.":"Allow OpenFlo to request read access to today’s step count. You’ll review it before saving.")
        }
        .onChange(of:scenario) {_,_ in preview=nil;status=nil }
        .onDisappear {task?.cancel();task=nil;preview=nil}
    }
    private func hint(_ symbol:String,_ title:String)->some View {
        HStack(alignment:.center,spacing:11){ SoftIcon(symbol:symbol,size:33);Text(title).font(.callout).fixedSize(horizontal:false,vertical:true) }
    }
}
