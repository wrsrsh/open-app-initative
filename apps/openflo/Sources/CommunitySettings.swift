import SwiftUI

struct CommunityInterests:View {
    @EnvironmentObject private var journal:Journal
    @State private var filter="All"
    @State private var block:String?
    private var filters:[String]{["My","All"]+StudyCommunity.sections.map{$0.0}}
    var body:some View {
        VStack(spacing:0) {
            ChoiceBar(options:filters,selection:$filter,group:"interest").padding(.vertical,10)
            ScrollView {
                LazyVStack(alignment:.leading,spacing:15) {
                    ForEach(StudyCommunity.sections.indices,id:\.self){i in
                        let group=StudyCommunity.sections[i]
                        if ["All","My",group.0].contains(filter) {
                            let names=group.1.filter{filter != "My" || journal.book.following.contains($0)}
                            if !names.isEmpty {
                                Text(group.0).font(.footnote).foregroundStyle(.secondary).padding(.top,8)
                                ForEach(names,id:\.self){row($0)}
                            }
                        }
                    }
                    if filter=="My" && journal.book.following.isEmpty {Text("Follow a topic to see it here.")}
                    if filter=="All" {
                        if let muted=journal.book.mutedAuthors,!muted.isEmpty {
                            Text("Blocked example profiles").font(.headline)
                            ForEach(Array(muted.sorted().enumerated()), id: \.element) { index, name in
                                HStack {
                                    Text(name)
                                    Spacer()
                                    Button("Unblock") { journal.book.mutedAuthors?.remove(name) }
                                        .frame(minHeight: 44)
                                        .accessibilityLabel("Unblock " + name)
                                        .accessibilityIdentifier("unblock-profile-" + String(index))
                                }
                            }
                        }
                        if !journal.book.localHideReasons.isEmpty {
                            Button("Show hidden discussions"){journal.book.localHideReasons.removeAll()}
                        }
                    }
                }.padding(16)
            }
        }
        .navigationTitle("Interests").navigationBarTitleDisplayMode(.inline)
        .alert("Block \(block ?? "this topic")?",isPresented:Binding(get:{block != nil},set:{if !$0{block=nil}}),presenting:block){name in
            Button("Cancel",role:.cancel){}
            Button("Block",role:.destructive){journal.book.muted.insert(name)}
        } message:{_ in Text("This hides discussions in that topic. You can change this in Interests.")}
    }
    private func row(_ name:String)->some View {
        let subscribed=journal.book.following.contains(name)
        let muted=journal.book.muted.contains(name)
        return HStack(spacing:10) {
            Text(StudyCommunity.icon(name)).font(.system(size:27)).frame(width:42,height:42).background(Color.quiet,in:Circle())
            Text(name).font(.system(size:15,weight:.medium))
            Spacer()
            Button {journal.follow(name)} label:{
                Image(systemName:"heart.fill").foregroundStyle(.white).frame(width:32,height:32)
                    .background(subscribed ? Color.rose:Color.quiet,in:Circle())
            }.selectedTrait(subscribed).accessibilityLabel(subscribed ? "Unfollow \(name)":"Follow \(name)").accessibilityIdentifier("subscribe-"+name)
            Button {
                if muted {journal.book.muted.remove(name)} else {block=name}
            } label:{
                Image(systemName:"nosign").foregroundStyle(.white).frame(width:32,height:32).background(muted ? Color.rose:Color.quiet,in:Circle())
            }.selectedTrait(muted).accessibilityLabel(muted ? "Unblock \(name)":"Block \(name)").accessibilityIdentifier("block-"+name)
        }
    }
}

struct CommunitySearch: View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @State private var text=""
    @State private var mode="All"
    @FocusState private var focus:Bool
    private let popular=["pre menstrual symptoms","sleep","checkup","skin","periods","recipes","activity","relationships"]
    private func discussionResult(_ match: ConversationMatch) -> some View {
        let item = match.post
        let count = match.visibleCount == 1 ? "1 comment" : "\(match.visibleCount) comments"
        return NavigationLink(value: item.id) {
            VStack(alignment: .leading, spacing: 6) {
                Text(StudyCommunity.icon(item.topic) + " " + item.topic).font(.footnote)
                Text(item.title).font(.headline).multilineTextAlignment(.leading)
                Text(count).font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.topic + ", " + item.title)
        .accessibilityValue(count)
        .accessibilityIdentifier("search-post-" + item.id)
    }

    private func replyResults(_ match: ConversationMatch) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Replies · " + match.post.topic).font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(match.matchingReplies) { row in
                let index = match.post.comments.firstIndex(where: { $0.id == row.id }) ?? 0
                NavigationLink(value: ReplyDestination(discussion: match.id, reply: row.id)) {
                    Text(row.text).font(.callout).multilineTextAlignment(.leading).padding(13)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .background(Color.quiet, in: .rect(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(row.author + ", " + row.text)
                .accessibilityHint("Opens this reply in its discussion")
                .accessibilityIdentifier("search-reply-\(match.id)-\(index)")
            }
        }
    }

    var body:some View {
        let term = ConversationTerm(text)
        let discussions = journal.book.conversations(matching: term)
        let related = Set(discussions.map(\.post.topic))
        let topics = StudyCommunity.topics.filter { term.matches($0) || related.contains($0) }
        let replyGroups = discussions.filter { !$0.matchingReplies.isEmpty }
        VStack(spacing:10) {
            HStack {
                InlineSearch(query:$text,id:"chat-query").focused($focus)
                Button("Cancel") {dismiss()}
            }.padding(.horizontal,14)
            if !text.isEmpty {ChoiceBar(options:["All","Secret Chats","Interests","Replies"],selection:$mode,group:"results")}
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    if text.isEmpty {
                        Text("Popular requests").font(.headline)
                        ForEach(popular,id:\.self) {name in
                            Button { text=name;focus=false } label:{
                                Label(name,systemImage:"clock.arrow.circlepath").padding(.vertical,7)
                            }.buttonStyle(.plain).accessibilityIdentifier("popular-"+name)
                        }
                    } else {
                        if let hint=popular.first(where:term.matches),hint != text {
                            Button {text=hint;focus=false} label:{Label(hint,systemImage:"magnifyingglass")}
                                .accessibilityIdentifier("search-hint")
                        }
                        if !discussions.isEmpty && ["All","Secret Chats"].contains(mode) {
                            Text("Secret Chats").floHeading(22)
                            ForEach(discussions) { match in
                                discussionResult(match)
                                Divider()
                            }
                        }
                        if !topics.isEmpty && ["All","Interests"].contains(mode) {
                            Text("Interests").floHeading(22)
                            ForEach(topics,id:\.self){name in
                                NavigationLink(value:"@interests") {MoreRow(title:StudyCommunity.icon(name)+"   "+name)}.buttonStyle(.plain)
                            }
                        }
                        if ["All","Replies"].contains(mode) {
                            ForEach(replyGroups) { match in replyResults(match) }
                        }
                        if (mode=="Interests" && topics.isEmpty) || (mode=="Secret Chats" && discussions.isEmpty)
                            || (mode=="Replies" && replyGroups.isEmpty)
                            || (topics.isEmpty && discussions.isEmpty) {
                            ContentUnavailableView.search(text:text)
                                .accessibilityElement(children: .combine)
                                .accessibilityIdentifier("search-no-results")
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding()
            }.scrollDismissesKeyboard(.interactively)
        }.toolbar(.hidden,for:.navigationBar)
            .onAppear{if text.isEmpty {focus=true}}
    }
}

struct AliasMark:View {
    var index:Int
    var size:CGFloat=64
    static let faces=["🐰","🐨","🦊","🐼","🐝","🦋","🐢","🐳","🐱","🐶","🐸","🐥"]
    var body:some View {
        Text(Self.faces[min(max(index,0),Self.faces.count-1)]).font(.system(size:size*0.61))
            .frame(width:size,height:size)
            .background([Color.lagoon,.rose,.journalBlue,.orange,.lavender,.mint][abs(index)%6],in:Circle())
            .accessibilityHidden(true)
    }
}

struct AliasProfile:View {
    @EnvironmentObject private var journal:Journal
    @State private var dialog=false
    @State private var remove=false
    var body:some View {
        ScrollView {
            VStack(spacing:18) {
                VStack(alignment:.leading,spacing:10) {
                    if let index=journal.prefs.communityBackground,StudyCommunity.scenes.indices.contains(index) {
                        JournalCover(item:JournalLesson.get(StudyCommunity.scenes[index])).frame(height:228)
                    }
                    VStack(alignment:.leading,spacing:12) {
                        AliasMark(index:journal.prefs.communityAvatar ?? 0,size:73)
                        Text(journal.communityName).floHeading(27)
                        ChipLayout {
                            ForEach(journal.prefs.communityTags ?? [],id:\.self){name in
                                Text(name).font(.footnote).padding(8).background(Color.quiet,in:.capsule)
                            }
                        }
                        Button("Edit profile"){dialog=true}.font(.headline).frame(maxWidth:.infinity,minHeight:46)
                            .foregroundStyle(Color.primary).background(Color.quiet,in:.capsule).accessibilityIdentifier("edit-alias")
                    }.padding(16)
                }.background(LinearGradient(colors:[Color.rose.opacity(0.1),.cloud],startPoint:.topLeading,endPoint:.bottom))
                    .clipShape(.rect(cornerRadius:17))
                Text("This name and artwork belong only to the example community.").multilineTextAlignment(.center).font(.subheadline).foregroundStyle(.secondary)
                if journal.prefs.communityProfileActive==true {
                    Button("Remove local profile",role:.destructive){remove=true}
                }
            }.padding(16)
        }.navigationTitle("Secret Chats profile").navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented:$dialog){AliasEditor()}
            .alert("Remove your community identity?",isPresented:$remove){
                Button("Remove",role:.destructive){journal.applyAlias(name:"Quiet meadow",avatar:0,background:nil,tags:[],active:false)}
                Button("Cancel",role:.cancel){}
            } message:{Text("Your display name and artwork will reset. Your private profile and local posts will be kept.")}
    }
}

extension Journal {
    func applyAlias(name:String,avatar:Int,background:Int?,tags:[String],active:Bool=true) {
        var changed=book
        changed.profile.alias=name
        changed.profile.communityAvatar=avatar
        changed.profile.communityBackground=background
        changed.profile.communityTags=Array(tags.prefix(5))
        changed.profile.communityProfileActive=active
        for i in changed.posts.indices {
            if changed.posts[i].own==true {changed.posts[i].author=name}
            for j in changed.posts[i].comments.indices where changed.posts[i].comments[j].own==true {
                changed.posts[i].comments[j].author=name
            }
        }
        book=changed
    }
}

struct AliasEditor:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @State private var face=0
    @State private var scene:Int?
    @State private var name=""
    @State private var tags=[String]()
    @State private var loading=true
    private var clean:String {name.trimmingCharacters(in:.whitespacesAndNewlines)}
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(spacing:16) {
                    JournalCard {
                        Text("Avatar and background image").font(.headline)
                        HStack(spacing:12) {
                            NavigationLink {
                                SelectionArt(current:face,background:false){face=$0 ?? 0}
                            } label:{
                                VStack {AliasMark(index:face).frame(maxWidth:.infinity,minHeight:121);Text("Edit")}
                                    .padding(12).background(Color.quiet,in:.rect(cornerRadius:11))
                            }.accessibilityIdentifier("alias-avatar")
                            NavigationLink {
                                SelectionArt(current:scene,background:true){scene=$0}
                            } label:{
                                VStack {
                                    Group {
                                        if let scene,StudyCommunity.scenes.indices.contains(scene) {
                                            JournalCover(item:JournalLesson.get(StudyCommunity.scenes[scene]))
                                        } else {Image(systemName:"photo.badge.plus").font(.title)}
                                    }.frame(maxWidth:.infinity).frame(height:121)
                                    Text("Edit")
                                }.padding(12).background(Color.quiet,in:.rect(cornerRadius:11))
                            }.accessibilityIdentifier("alias-background")
                        }.buttonStyle(.plain)
                    }
                    NavigationLink {
                        AliasGenerator(initial:name,face:face){name=$0}
                    } label:{JournalCard{MoreRow(title:"Username",value:name)}}.buttonStyle(.plain).accessibilityIdentifier("alias-username")
                    NavigationLink {
                        AliasTags(initial:tags,face:face){tags=$0}
                    } label:{
                        JournalCard{
                            MoreRow(title:"Profile tags")
                            ChipLayout {ForEach(0..<5,id:\.self){i in
                                Text(i<tags.count ? tags[i]:"Tag \(i+1)").font(.footnote).padding(7).background(Color.quiet,in:.capsule)
                            }}
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("alias-tags")
                    Text("Nothing here is shared with your partner or the public.").font(.footnote).foregroundStyle(.secondary)
                }.padding(15)
            }.background(Color.cloud)
                .toolbar{ToolbarItem(placement:.cancellationAction){CloseFlo()}}
                .safeAreaInset(edge:.bottom) {
                    FloAction("Done",id:"alias-done",enabled:!clean.isEmpty){
                        journal.applyAlias(name:clean,avatar:face,background:scene,tags:tags);dismiss()
                    }.padding(15)
                }
                .onAppear {
                    guard loading else{return}
                    face=journal.prefs.communityAvatar ?? 0
                    scene=journal.prefs.communityBackground
                    name=journal.communityName
                    tags=journal.prefs.communityTags ?? []
                    loading=false
                }
        }
    }
}

struct SelectionArt:View {
    @Environment(\.dismiss) private var dismiss
    @State private var index:Int?
    let background:Bool
    let save:(Int?)->Void
    init(current:Int?,background:Bool,save:@escaping(Int?)->Void) {
        _index=State(initialValue:current)
        self.background=background
        self.save=save
    }
    var body:some View {
        ScrollView {
            LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:12){
                ForEach((background ? -1:0)..<(background ? StudyCommunity.scenes.count:AliasMark.faces.count),id:\.self) {n in
                    Button {index=n<0 ? nil:n} label:{
                        Group {
                            if n<0 {Label("No background",systemImage:"nosign")}
                            else if background {JournalCover(item:JournalLesson.get(StudyCommunity.scenes[n]))}
                            else {AliasMark(index:n,size:80)}
                        }.frame(maxWidth:.infinity).frame(height:146).background(Color.quiet,in:.rect(cornerRadius:15))
                            .clipShape(.rect(cornerRadius:15)).overlay(RoundedRectangle(cornerRadius:15).stroke((index ?? -1)==n ? Color.rose:.clear,lineWidth:2))
                    }.buttonStyle(.plain).accessibilityLabel(n<0 ? "No background":"Style \(n+1)")
                        .selectedTrait((index ?? -1)==n).accessibilityIdentifier("alias-art-\(n)")
                }
            }.padding(15)
        }.navigationTitle(background ? "Change background image":"Change avatar").navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge:.bottom){FloAction("Save",id:"art-done"){save(index);dismiss()}.padding(15)}
    }
}

struct AliasGenerator:View {
    @Environment(\.dismiss) private var dismiss
    @State private var value:String
    let face:Int
    let save:(String)->Void
    init(initial:String,face:Int,save:@escaping(String)->Void){_value=State(initialValue:initial);self.face=face;self.save=save}
    var body:some View {
        VStack(spacing:23) {
            Spacer()
            AliasMark(index:face,size:92)
            TextField("Username",text:$value).font(.title.bold()).multilineTextAlignment(.center)
                .accessibilityIdentifier("alias-name")
            HStack(spacing:15) {
                Button {
                    let words=["Cheery peony","Hazy mountain","Quiet river","Dancing fern","Cloudy peach","Cerulean bird"]
                    value=words.filter{$0 != value}.randomElement() ?? "Poppy"
                } label:{Label("Generate",systemImage:"arrow.clockwise").padding(13).background(Color.quiet,in:.capsule)}
                    .accessibilityIdentifier("alias-roll")
                Button{value=""} label:{Image(systemName:"trash")}.accessibilityLabel("Clear name")
            }.foregroundStyle(.primary)
            Spacer()
            FloAction("Save",id:"name-done",enabled:(2...28).contains(value.trimmingCharacters(in:.whitespacesAndNewlines).count)){save(value);dismiss()}
        }.padding(16).navigationTitle("Generate username").navigationBarTitleDisplayMode(.inline)
    }
}

struct AliasTags:View {
    @Environment(\.dismiss) var dismiss
    @State private var values:[String]
    let face:Int
    let save:([String])->Void
    init(initial:[String],face:Int,save:@escaping([String])->Void){_values=State(initialValue:initial);self.face=face;self.save=save}
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:19) {
                AliasMark(index:face,size:75).frame(maxWidth:.infinity)
                Text("Add up to 5 tags. Only your local community profile uses them.").font(.footnote)
                ChipLayout{ForEach(0..<5,id:\.self){i in
                    Button {if values.indices.contains(i) {values.remove(at:i)}} label:{
                        Text(values.indices.contains(i) ? values[i]+" ×":"Tag \(i+1)").font(.caption).padding(9).background(Color.quiet,in:.capsule)
                    }.buttonStyle(.plain)
                }}
                Text("Categories").floHeading(24)
                ChipLayout(gap:11) {
                    ForEach(["Regular cycle","Tracking cycle","Music lover","Climber","Gardening","Reading","Quiet moments","Runner","Proud parent","Dog person","Travel","Learning","Walking","Yoga","Cooking","Community"],id:\.self){tag in
                        let selected=values.contains(tag)
                        Button {
                            if selected {values.removeAll{$0==tag}} else if values.count<5 {values.append(tag)}
                        } label:{
                            Text(tag).font(.subheadline).padding(10).background(Color.rose.opacity(0.1),in:.capsule)
                                .overlay(Capsule().stroke(selected ? Color.rose:.clear,lineWidth:2))
                        }.buttonStyle(.plain).selectedTrait(selected).disabled(!selected && values.count==5).accessibilityIdentifier("alias-tag-"+tag)
                    }
                }
            }.padding(16)
        }.navigationTitle("Edit tags").navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge:.bottom){FloAction("Save",id:"tags-save"){save(values);dismiss()}.padding(16)}
    }
}
