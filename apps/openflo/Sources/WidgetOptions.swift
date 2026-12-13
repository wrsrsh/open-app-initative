import SwiftUI
import ActivityKit

enum JournalActivity {
    static var current: Activity<CheckInAttributes>? {
        Activity<CheckInAttributes>.activities.first { $0.activityState == .active && $0.content.state.finish > .now }
    }
    static func end() async {
        for item in Activity<CheckInAttributes>.activities {
            await item.end(nil, dismissalPolicy: .immediate)
        }
    }
    static func begin() async throws {
        await end()
        let now = Date.now
        let finish = now.addingTimeInterval(2 * 3600)
        let content = ActivityContent(state:CheckInAttributes.ContentState(finish:finish),staleDate:finish)
        _ = try Activity.request(attributes:CheckInAttributes(start:now),content:content,pushType:nil)
    }
}

struct WidgetOptions:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.scenePhase) private var phase
    @State private var busy=false
    @State private var showing=false
    @State private var notice:String?
    @State private var kind=0
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:19) {
                Text("A moment for you").floHeading(28)
                Text("Use a quiet countdown for a check-in. Everyone who can see your lock screen can see this reminder.")
                Picker("Preview",selection:$kind) {
                    ForEach(["Lock Screen","Compact","Expanded","Widgets"].indices,id:\.self) { i in
                        Text(["Lock Screen","Compact","Expanded","Widgets"][i]).tag(i)
                    }
                }.pickerStyle(.segmented)
                VStack {
                    Group {
                        if kind==3 {
                            HStack { widgetButton; Spacer();week }.frame(maxWidth:330)
                                .padding(17).background(Color.paper,in:.rect(cornerRadius:25))
                            widgetButton.padding(17).background(Color.paper,in:.rect(cornerRadius:25))
                        } else if kind==1 {
                            HStack {
                                Image(systemName:"battery.75percent").foregroundStyle(.green)
                                Spacer()
                                Text("1:43:27").monospacedDigit().font(.caption.bold())
                            }.padding(.horizontal,16).frame(width:192,height:40).background(.black,in:.capsule).foregroundStyle(.white)
                        } else {
                            HStack {
                                if kind==2 {ChargeGraphic(value:73,size:53,night:true)}
                                VStack(alignment:.leading,spacing:6) {
                                    Text("1:43:24").monospacedDigit().bold().font(.title3)
                                    Text("A little time for yourself").font(.caption)
                                    if kind==0 {Text("Check in").bold().font(.caption).padding(.vertical,6).padding(.horizontal,12).background(.white,in:.capsule).foregroundStyle(.black)}
                                }
                                Spacer()
                                if kind==0 {ChargeGraphic(value:73,size:67,night:true)}
                                else { Image(systemName:"arrow.right.circle.fill").font(.title).foregroundStyle(Color.rose) }
                            }.padding(17).frame(maxWidth:340).foregroundStyle(.white)
                                .background(kind==0 ? AnyShapeStyle(LinearGradient(colors:[Color.lavender,Color.night],startPoint:.top,endPoint:.bottom)):AnyShapeStyle(Color.black),in:.rect(cornerRadius:28))
                        }
                    }.accessibilityElement(children:.combine).accessibilityLabel("Example preview")
                }.frame(maxWidth:.infinity,minHeight:157).padding(.vertical,20).background(Color.gray.opacity(0.19),in:.rect(cornerRadius:27))
                if kind==3 {
                    Text("Add a widget").floHeading(23)
                    Text("Touch and hold the Home Screen. Tap Edit, choose Add Widget and search for OpenFlo. Tap Update to open a new entry. Touch and hold a widget to remove it.")
                    Text("These are generic shortcuts. The calendar shows only the current month.").font(.footnote).foregroundStyle(.secondary)
                } else {
                    FloAction(showing ? "End activity":"Start a 2-hour reminder",id:"activity-toggle",enabled:!busy){
                        busy=true
                        Task {
                            if journal.testing {
                                showing.toggle()
                                notice=showing ? "Preview started here only. No activity was sent to your device.":"Preview ended."
                            } else if showing {
                                await JournalActivity.end()
                                showing=false
                                notice="Activity ended."
                            } else if ActivityAuthorizationInfo().areActivitiesEnabled {
                                do { try await JournalActivity.begin();showing=JournalActivity.current != nil;notice=showing ? "Activity started.": "Live Activities are unavailable." }
                                catch {notice="Unable to start. Check Live Activities in Settings."}
                            } else { notice="Live Activities are unavailable. Check device settings." }
                            busy=false
                        }
                    }
                    if let notice { Text(notice).font(.callout).foregroundStyle(.secondary) }
                    Text("Live Activities show a timer only. Check in opens today’s cards after you unlock. When time is up the system may keep a finished reminder until dismissed.").font(.footnote).foregroundStyle(.secondary)
                }
            }.padding(17)
        }.navigationTitle("Widgets & activities").navigationBarTitleDisplayMode(.inline)
        .onChange(of:phase,initial:true){_,value in
            if value == .active && !journal.testing { showing=JournalActivity.current != nil }
        }
    }
    private var widgetButton:some View {
        VStack(alignment:.leading,spacing:10) {
            PetalMark().fill(Color.rose).frame(width:26,height:26)
            Text("Take a moment\nto log your day").font(.caption.bold())
            Text("Update").font(.caption.bold()).foregroundStyle(.white).padding(8).background(Color.rose,in:.capsule)
        }
    }
    private var week:some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:1),count:7),spacing:4) {
            ForEach(0..<35,id:\.self){n in
                Text(n<7 ? ["S","M","T","W","T","F","S"][n]:String(n-6)).font(.system(size:10,weight:.medium)).frame(width:15,height:15)
                    .background(n==13 ? Color.primary.opacity(0.13):.clear,in:.circle)
            }
        }.frame(width:135)
    }
}
