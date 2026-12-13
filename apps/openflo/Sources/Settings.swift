import SwiftUI
import PhotosUI

struct FloSettings:View {
    @EnvironmentObject private var journal:Journal
    @State private var requested:JournalGoal?
    @State private var confirm:JournalGoal?
    @State private var panel:FloPanel?
    @State private var membership=false
    @State private var loggedOut=false
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:14) {
                    profile
                    goals
                    Button {membership=true} label:{
                        JournalCard(color:Color.raisedPaper) {
                            HStack {
                                VStack(alignment:.leading,spacing:9) {
                                    Text("Your plan preview").floHeading(22)
                                    Text(journal.prefs.planName ?? "Local journal").font(.subheadline)
                                    Text("See example options").font(.footnote.bold())
                                }
                                Spacer()
                                Bloom(shade:Color.rose.opacity(0.8),petals:6).frame(width:83)
                            }.padding(.vertical,7)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("settings-plan")
                    JournalCard(inset:13) {
                        launch("Report for a visit","doc.text.fill","report"){panel = .report}
                        Divider()
                        link("Secret Chats profile","bubble.left.and.bubble.right","social"){AliasProfile()}
                        Divider()
                        link("Hide content","eye.slash","content"){ContentPreferences()}
                    }
                    JournalCard(inset:13) {
                        link("Graphs & reports","chart.line.uptrend.xyaxis","graphs"){ChartDirectory()}
                        Divider()
                        link("Cycle and estimates","circle.dotted","cycle"){ForecastSettings()}
                        Divider()
                        link("App settings","gearshape","app"){StyleSettings()}
                        Divider()
                        link("Access code","lock","lock"){CodeSettings()}
                        Divider()
                        link("Reminders","bell","reminders"){RemindersScreen()}
                        Divider()
                        link("Widgets & activities","rectangle.on.rectangle","widgets"){WidgetOptions()}
                        Divider()
                        link("Help","questionmark.circle","help"){HelpCenter()}
                        Divider()
                        link("About OpenFlo","info.circle","about"){AboutJournal()}
                    }
                    JournalCard {
                        HStack(spacing:14) {
                            Image(systemName:"checkmark.shield.fill").font(.system(size:51)).foregroundStyle(Color.lagoon)
                            VStack(alignment:.leading,spacing:7) {
                                Text("Your data is protected").font(.headline)
                                Text("Your journal is encrypted and stored on this iPhone. Review or erase your data at any time.").font(.footnote)
                            }
                        }
                        NavigationLink {ManageJournal()} label:{
                            Text("Manage my data").font(.headline).frame(maxWidth:.infinity,minHeight:43).background(Color.quiet,in:Capsule())
                        }.buttonStyle(.plain).accessibilityIdentifier("settings-manage")
                    }
                    HStack {
                        NavigationLink("Privacy"){PrivacyAnswers()}
                        Text("·")
                        NavigationLink("About"){AboutJournal()}
                        Text("·")
                        Button("Sign out"){loggedOut=true}
                    }.font(.footnote)
                    FloWordmark().grayscale(1).opacity(0.45).padding(.top,9)
                    Text("Local edition · 0.1").font(.caption).foregroundStyle(.secondary)
                }.padding(.horizontal,15).padding(.bottom,24).floWidth()
            }.background(Color.cloud)
                .navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
                .toolbar{ToolbarItem(placement:.cancellationAction){CloseFlo()}}
                .alert("Switch to \(confirm?.rawValue ?? "this goal")?",isPresented:Binding(get:{confirm != nil},set:{if !$0 {confirm=nil}}),presenting:confirm){mode in
                    Button("No",role:.cancel){}
                    Button("Yes"){requested=mode}
                } message:{_ in Text("Your previous entries will stay in your journal. The Today view and prompts will change.")}
        }
        .signOutAlert($loggedOut)
        .fullScreenCover(item:$requested){goal in GoalChange(goal:goal)}
        .fullScreenCover(item:$panel){PanelContent(panel:$0)}
        .sheet(isPresented:$membership){PlanPreview { choice in journal.book.profile.planName=choice;membership=false }}
    }
    private var profile:some View {
        NavigationLink {
            PrivateProfile()
        } label:{
            VStack(spacing:9) {
                Avatar(size:100).overlay(alignment:.topTrailing) {
                    Image(systemName:"pencil.circle.fill").font(.title2).symbolRenderingMode(.palette).foregroundStyle(.white,.black)
                }
                Text(journal.prefs.name.isEmpty ? "Your profile":journal.prefs.name).font(.headline)
                Text("View profile").font(.subheadline.bold()).padding(.horizontal,15).padding(.vertical,8)
                    .background(Color.raisedPaper,in:.capsule)
            }.frame(maxWidth:.infinity).padding(.vertical,13)
        }.buttonStyle(.plain).accessibilityIdentifier("settings-profile")
    }
    private var goals:some View {
        VStack(alignment:.leading,spacing:11) {
            Text("Your OpenFlo experience").font(.headline)
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:9) {
                ForEach(JournalGoal.allCases) {goal in
                    let active=journal.prefs.goal==goal
                    Button {
                        if active {requested=goal} else {confirm=goal}
                    } label:{
                        VStack(spacing:8){
                            Image(systemName:goal.icon).font(.system(size:30,weight:.medium)).foregroundStyle(Color.rose.gradient)
                            Text(goal.rawValue).font(.subheadline.bold())
                        }.frame(maxWidth:.infinity,minHeight:93).background(Color.raisedPaper,in:.rect(cornerRadius:14))
                            .overlay(RoundedRectangle(cornerRadius:14).stroke(active ? Color.rose:.clear,lineWidth:1.5))
                            .overlay(alignment:.topTrailing){
                                if active {Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.rose).padding(7)}
                            }
                    }.buttonStyle(.plain).selectedTrait(active).accessibilityIdentifier("mode-"+goal.id)
                }
                Button {panel = .partner} label:{
                    VStack(spacing:8) {
                        Image(systemName:"person.2.fill").font(.system(size:29)).foregroundStyle(Color.lavender)
                        Text("Partner preview").font(.subheadline.bold())
                    }.frame(maxWidth:.infinity,minHeight:93).background(Color.raisedPaper,in:.rect(cornerRadius:14))
                }.buttonStyle(.plain).accessibilityIdentifier("settings-partner")
            }
        }
    }
    private func launch(_ title:String,_ icon:String,_ id:String,action:@escaping ()->Void)->some View {
        Button(action:action){row(title,icon)}.buttonStyle(.plain).accessibilityIdentifier("settings-"+id)
    }
    private func link<Destination:View>(_ title:String,_ icon:String,_ id:String,@ViewBuilder target:()->Destination)->some View {
        NavigationLink(destination:target()){row(title,icon)}.buttonStyle(.plain).accessibilityIdentifier("settings-"+id)
    }
    private func row(_ title:String,_ icon:String)->some View {
        HStack(spacing:12) {
            Image(systemName:icon).font(.system(size:21,weight:.medium)).frame(width:31)
            MoreRow(title:title)
        }.frame(minHeight:39).contentShape(.rect)
    }
}

private struct LogOutModifier:ViewModifier {
    @EnvironmentObject private var journal:Journal
    @Binding var open:Bool
    func body(content:Content)->some View {
        content.alert("Sign out of this journal?",isPresented:$open){
            Button("Cancel",role:.cancel){}
            Button("Sign out",role:.destructive){journal.logOut()}
        } message:{
            Text(journal.canLock ? "Your entries will stay here. Unlock your journal to return. Reminders will pause." : "Your entries will stay here. Anyone who can unlock the iPhone can reopen this journal. Add an access code first if needed.")
        }
    }
}
extension View {
    func signOutAlert(_ open:Binding<Bool>)->some View {modifier(LogOutModifier(open:open))}
}

struct SignedOutJournal:View {
    @EnvironmentObject private var journal:Journal
    var body:some View {
        ZStack {
            Garden()
            VStack(spacing:17) {
                Spacer()
                FloWordmark(large:true)
                Text("Welcome back").floHeading(32)
                Text("You’re signed out. Your private journal is saved on this device.").multilineTextAlignment(.center).padding(.horizontal,16)
                Spacer()
                FloAction(journal.canLock ? "Unlock journal":"Open local journal",id:"return-journal"){journal.openSavedJournal()}
            }.padding(24).foregroundStyle(.black)
        }
    }
}

struct PrivateProfile:View {
    @EnvironmentObject var journal:Journal
    @State private var avatar=false
    @State private var logOut=false
    @State private var rename=false
    @State private var name=""
    @State private var picker:PhotosPickerItem?
    @State private var issue=false
    @State private var choosePicture=false
    var body:some View {
        List {
            Section {
                Button {avatar=true} label:{
                    VStack(spacing:8) {
                        Avatar(size:119)
                        Text("Select profile picture").font(.callout.bold())
                    }.frame(maxWidth:.infinity)
                }.buttonStyle(.plain).listRowBackground(Color.clear).accessibilityIdentifier("profile-avatar")
                PhotosPicker(selection:$picker,matching:.images,photoLibrary:.shared()) {
                    Label("Use an image from Photos",systemImage:"photo")
                }.accessibilityIdentifier("profile-picker")
                if journal.profileImage != nil {Button("Remove picture",role:.destructive){journal.updateAvatar(nil)}}
                Button {name=journal.prefs.name;rename=true} label:{MoreRow(title:"Name",value:journal.prefs.name)}
                    .buttonStyle(.plain).accessibilityIdentifier("profile-name")
                NavigationLink("Lifestyle settings"){LifestyleSettings()}.accessibilityIdentifier("profile-lifestyle")
            }
            Section("Private profile") {
                LabeledContent("Storage",value:"On this device")
                LabeledContent("Plan",value:journal.prefs.planName ?? "Local journal")
                NavigationLink("Manage my data"){ManageJournal()}.accessibilityIdentifier("profile-manage")
                Button("Sign out"){logOut=true}.accessibilityIdentifier("profile-logout")
            }
        }.navigationTitle("Profile").navigationBarTitleDisplayMode(.inline)
            .toolbar{ToolbarItem(placement:.primaryAction){Button("Sign out"){logOut=true}.accessibilityIdentifier("logout-top")}}
            .signOutAlert($logOut)
            .alert("Your name",isPresented:$rename){
                TextField("Name",text:$name)
                Button("Save"){journal.book.profile.name=String(name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(40))}
                Button("Cancel",role:.cancel){}
            }
            .alert("Couldn’t load the photo",isPresented:$issue){Button("OK",role:.cancel){}}
            .task(id:picker){
                guard let picker else{return}
                let route=journal.routeVersion
                guard let data=try? await picker.loadTransferable(type:Data.self),let image=UIImage(data:data) else{issue=true;return}
                guard !Task.isCancelled,route==journal.routeVersion,!journal.locked else{return}
                journal.updateAvatar(image)
                self.picker=nil
            }
            .sheet(isPresented:$avatar){PrivateAvatar()}
    }
}

struct PrivateAvatar:View {
    static let faces=["🐼","🐰","🌱","🌙","🐈","🌸","🐶","🐱","🦁","🐨","🐭","🐯","🦊","🦋","🐣","🦉","🐧","🐢","🐠","🐳","🐞","🐝","🐹","🦥","🐵","🐤","🦩","🐻","🐮","🐷","🐸","🦄","💐","🍑","⭐️","🌈"]
    static let colors:[Color]=[Color(rose:0x00b05b),.rose,Color(rose:0x007879),.gray,.lagoon,.lavender,.red,.journalBlue,Color(rose:0xbd005b),.orange]
    @EnvironmentObject var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @State private var face=0
    @State private var tone=0
    @State private var done=false
    var body:some View {
        VStack(spacing:14) {
            FlowHeader(title:"Create your avatar",trailing:"Save") {
                var p=journal.prefs
                p.avatar=face
                p.backdrop=tone
                journal.updateAvatar(nil)
                journal.prefs=p
                if journal.message==nil {done=true}
            }
            Text(Self.faces[face]).font(.system(size:93)).frame(width:153,height:153)
                .background(Self.colors[tone],in:Circle())
            ScrollView(.horizontal) {
                HStack(spacing:17){
                    ForEach(Self.colors.indices,id:\.self){i in
                        Button {tone=i} label:{
                            Circle().fill(Self.colors[i]).frame(width:38,height:38).padding(3).overlay(Circle().stroke(tone==i ? Self.colors[i]:.clear,lineWidth:2))
                        }.selectedTrait(tone==i).accessibilityIdentifier("swatch-\(i)").accessibilityLabel("Background \(i+1)")
                    }
                }.padding(11)
            }.scrollIndicators(.hidden)
            Divider()
            ScrollView {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:4),spacing:13) {
                    ForEach(Self.faces.indices,id:\.self){i in
                        Button {face=i} label:{
                            Text(Self.faces[i]).font(.system(size:39)).frame(width:70,height:70).background(Color.quiet,in:Circle())
                                .overlay(Circle().stroke(face==i ? Self.colors[tone]:.clear,lineWidth:2))
                        }.buttonStyle(.plain).selectedTrait(face==i).accessibilityIdentifier("face-\(i)")
                    }
                }.padding(16)
            }
        }.onAppear {face=journal.prefs.avatar;tone=journal.prefs.backdrop ?? 0}
            .alert("Avatar saved",isPresented:$done){Button("Got it"){dismiss()}}
    }
}

struct LifestyleSettings:View {
    @EnvironmentObject var journal:Journal
    @State private var water=false
    var body:some View {
        Form {
            Section {
                Picker("Sleep target",selection:$journal.book.profile.sleepTarget){
                    Text("None").tag(Double?.none)
                    ForEach(1...48,id:\.self){n in
                        Text(hoursMinutes(Double(n)/2)).tag(Optional(Double(n)/2))
                    }
                }
            } footer:{Text("A target you set for your own sleep journal.")}
            Button {water=true} label:{
                MoreRow(title:"Water intake",value:journal.prefs.metric ? "\(Int(Double(journal.prefs.waterTarget)*29.57353)) mL":"\(journal.prefs.waterTarget) fl. oz.")
            }.buttonStyle(.plain)
            Picker("Step target",selection:Binding(get:{journal.prefs.goals["steps"] ?? "None"},set:{journal.book.profile.goals["steps"]=$0})){
                Text("None").tag("None")
                ForEach(1...50,id:\.self){n in Text("\(n*500)").tag(String(n*500))}
            }
            Picker("Height",selection:$journal.book.profile.height){
                Text("Unspecified").tag(Int?.none)
                ForEach(36...96,id:\.self){n in
                    Text(journal.prefs.metric ? "\(Int((Double(n)*2.54).rounded())) cm":"\(n/12)′ \(n%12)″").tag(Optional(n))
                }
            }
            Picker("Birth year",selection:$journal.book.profile.year) {
                Text("Unspecified").tag(Int?.none)
                ForEach((journal.today.year-100)...journal.today.year,id:\.self){year in Text(String(year)).tag(Optional(year))}
            }
        }.navigationTitle("Lifestyle settings").navigationBarTitleDisplayMode(.inline).tint(Color.lagoon)
            .sheet(isPresented:$water){WaterPreferences()}
    }
}

struct ContentPreferences:View {
    @EnvironmentObject var journal:Journal
    @State private var categories=false
    var body:some View {
        Form {
            Section {
                Toggle("Show guided prompts",isOn:Binding(get:{journal.prefs.goals["guide"] != "hide"},set:{journal.book.profile.goals["guide"]=$0 ? "show":"hide"}))
                Toggle("Show daily stories",isOn:Binding(get:{journal.prefs.goals["stories"] != "hide"},set:{journal.book.profile.goals["stories"]=$0 ? "show":"hide"}))
                Button("Entry categories"){categories=true}
            }footer:{Text("Hidden items stay available in your history.")}
        }.navigationTitle("Hide content").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented:$categories){CategoryEditor()}
    }
}
