import SwiftUI

enum StudyCommunity {
    static let sections:[(String,[String])] = [
        ("Period & Cycle",["Periods","Cycle and periods","PMS and PMDD","Irregular cycles","Period products","Perimenopause"]),
        ("Hormones & balance",["Mental health","Emotional wellbeing","Self-care","Relationships"]),
        ("Health",["Health","Skin","Sleep","Eating together","Checkups","Activity","Contraception"]),
        ("Parenthood",["Planning a pregnancy","Pregnancy","Working parents"]),
        ("Medical topics",["PCOS","Endometriosis","Cervical health"]),
        ("Community",["Daily life","Archived conversations"])
    ]
    static let topics:[String]=sections.flatMap{$0.1}
    static let scenes=["rest","cycle","privacy","plans","method","visit","diary","patterns","sleep","estimate","irregular"]
    static func icon(_ topic:String)->String {
        let names=["🌻","🦋","🌦️","🦩","🍓","🌔","🌱","🪷","🌞","🐥","🫐","💫","🍑","🐳","🌼","🌿","🥑","🌺","🧡","🌈","🐞","🌷","🐨","🍉","💌"]
        return names[(topics.firstIndex(of:topic) ?? 0)%names.count]
    }
    static func samples()->[LocalPost] {
        [
            LocalPost(id:"archive",topic:"Archived conversations",author:"Garden club",title:"Small habits you enjoy at the table",
                      text:"An archived sample discussion about meals with friends. You can read and save this example.",likes:198,
                      comments:[LocalReply(author:"Late bloom",text:"My favorite habit is putting a bowl of oranges in the middle of the table. What reminds you of home?",likes:19),
                                LocalReply(author:"Morning tide",text:"We keep a little notebook of family recipes next to the stove.",likes:15)],
                      archived:true,illustration:"rest"),
            LocalPost(id:"cycle",topic:"Cycle and periods",author:"Pine grove",title:"What surprised you when you started tracking?",
                      text:"For me it was remembering small things about the week ahead of my period.",likes:43,
                      comments:[LocalReply(author:"Mango season",text:"I usually write about my premenstrual symptoms the evening I notice them.",likes:11),
                                LocalReply(author:"Poppy",text:"My premenstrual symptoms aren’t the same every month. Looking back helps me remember what to ask about.",likes:9),
                                LocalReply(author:"Dahlia",text:"I make time for a break when I notice premenstrual symptoms. I keep a note beside my weekly plans.",likes:6)],illustration:"cycle"),
            LocalPost(id:"poll",topic:"Periods",author:"Wild fern",title:"How long do your periods usually last?",text:"",
                      options:["3 days or less","4–7 days","8–10 days","11 days or more","Different each cycle"],
                      votes:[27,43,13,6,11],likes:197,
                      comments:[LocalReply(author:"White clover",text:"I just started writing down the dates, so I’m still figuring it out.",likes:6)]),
            LocalPost(id:"sleep",topic:"Sleep",author:"Water lily",title:"What are your pre-sleep rituals?",
                      text:"I’ve been wondering what people enjoy doing at the end of the day.",likes:54,
                      comments:[LocalReply(author:"Cloud forest",text:"I put a bookmark in my book and write one sentence about the day.",likes:2)],illustration:"sleep"),
            LocalPost(id:"skin",topic:"Skin",author:"Dandelion",title:"Pre-period skin changes",text:"Do you ever write about premenstrual symptoms?",
                      likes:55,comments:[LocalReply(author:"Rosewater",text:"Sometimes I notice a difference a few days before my period. Keeping notes helps me remember to ask at my next visit.",likes:27),
                                         LocalReply(author:"Lavender",text:"I write down what I noticed and when.",likes:9)],illustration:"patterns"),
            LocalPost(id:"activity",topic:"Activity",author:"Walnut",title:"What’s your favorite way to spend a free hour?",text:"",
                      options:["A long walk","Drawing","Talking with a friend","A quiet break"],votes:[15,29,33,18],likes:12),
            LocalPost(id:"questions",topic:"Checkups",author:"Elephant ears",title:"How do you prepare for a checkup?",
                      text:"I always forget something I wanted to ask.",likes:38,
                      comments:[LocalReply(author:"Summer rain",text:"I make a short list. I brought it last time to talk about my premenstrual symptoms.")],illustration:"visit"),
            LocalPost(id:"friends",topic:"Relationships",author:"Fern",title:"What makes you feel supported?",
                      text:"A thoughtful message from a friend can make a busy day feel lighter.",likes:18,illustration:"diary")
        ]
    }
}
extension Journal {
    var communityName:String {prefs.alias.isEmpty ? "Quiet meadow":prefs.alias}
    func modifyPost(_ id:String,_ change:(inout LocalPost)->Void) {
        guard let i=book.posts.firstIndex(where:{$0.id==id}) else{return}
        var draft=book.posts[i]
        change(&draft)
        book.posts[i]=draft
    }
    func follow(_ topic:String) {
        if book.following.contains(topic) {book.following.remove(topic)}
        else {book.following.insert(topic)}
    }
    func seedConversations() {
        guard prefs.read.contains("examples-loaded")==false else{return}
        var updated=book
        updated.posts+=StudyCommunity.samples()
        updated.profile.read.insert("examples-loaded")
        book=updated
    }
}

struct CommunityRules:View {
    @EnvironmentObject private var journal:Journal
    var body:some View {
        ScrollView {
            JournalCover(item:JournalLesson.get("diary")).frame(height:145)
            VStack(alignment:.leading,spacing:16) {
                Text("Community guide · Local edition").font(.subheadline).foregroundStyle(.secondary)
                Text("Introduction").floHeading(25)
                Text("Use these private sample conversations to explore the controls. All of the people and votes in the starting feed are fictional. Your additions remain on this device.")
                Text("The basics").floHeading(22)
                Text("An alias is separate from your personal profile. Use a nickname you’re comfortable seeing on screen. Avoid real names, contact information and identifying details about anyone else.")
                Text("Make space for other stories").floHeading(22)
                Text("A person’s experience is their own. Describe what happened to you without deciding what someone else should do. Poll results in this example are illustrative and have no medical significance.")
                Text("Health questions").floHeading(22)
                Text("Sample posts are not medical advice. For health concerns, talk with a qualified professional. These chats have no real-time support, monitoring or emergency response.")
                Text("What you can control").floHeading(22)
                Text("Hide a discussion using its menu. To bring it back, use Undo. Manage interests to follow or block topics. Blocking never changes your private calendar or turns off reminders.")
                Text("Reporting and support").floHeading(22)
                Text("A test report displays a local example receipt only. No moderator or external service receives it. You can block a sample author or remove your local avatar and alias at any time.")
                Text("Further information").floHeading(22)
                Text("The journal and these examples are stored on this device. Removing the journal from Settings removes its local chats too.")
            }.padding(18).lineSpacing(4)
        }.navigationTitle("Secret Chats Rules").navigationBarTitleDisplayMode(.inline)
            .onAppear{journal.book.profile.read.insert("rules")}
    }
}

struct ChoiceBar:View {
    var options:[String]
    @Binding var selection:String
    var group:String
    var body:some View {
        ScrollView(.horizontal) {
            HStack(spacing:8) {
                ForEach(options,id:\.self) { item in
                    let chosen=selection==item
                    Button {selection=item} label:{
                        HStack(spacing:5) {
                            if item=="Saved"{Image(systemName:"bookmark.fill").font(.caption)}
                            Text(item).font(.system(size:13,weight:chosen ? .semibold:.medium))
                        }.padding(.horizontal,16).frame(height:32)
                            .foregroundStyle(chosen ? Color.white:Color.primary)
                            .background(chosen ? Color.rose:Color.quiet,in:.capsule)
                    }.buttonStyle(.plain).selectedTrait(chosen).accessibilityIdentifier(group+"-"+item)
                }
            }.padding(.horizontal,14)
        }.scrollIndicators(.hidden)
    }
}

struct ReplyDestination: Hashable {
    let discussion: String
    let reply: UUID
}

struct CommunityHome:View {
    @EnvironmentObject private var journal:Journal
    @State private var selection="Popular"
    @State private var showPost=false
    @State private var showNotices=false
    @State private var path = NavigationPath()
    @State private var prompt:LocalPost?
    @State private var hidden:String?
    @State private var showOptions = false

    private struct Entry: Identifiable {
        let post: LocalPost
        let showUndo: Bool
        var id: String { post.id }
    }

    // Compute visibility in the feed, before SwiftUI reuses a lazy row.
    // A previous hidden discussion is gone once a new one has been hidden.
    private var entries: [Entry] {
        let reasons = journal.book.localHideReasons
        let pending = hidden
        return shown.compactMap { post in
            let removed = reasons[post.id] != nil
            guard !removed || pending == post.id else { return nil }
            return Entry(post: post, showUndo: removed)
        }
    }

    private func hiddenCard(_ post: LocalPost) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("You’ve hidden this discussion.").font(.subheadline)
            Text(post.title).floHeading(23).foregroundStyle(.secondary)
            Text("It won’t appear in the feed or search.").font(.footnote).foregroundStyle(.secondary)
            Button {
                journal.book.localHideReasons.removeValue(forKey: post.id)
                hidden = nil
            } label: {
                Text("Undo").font(.headline).frame(maxWidth: .infinity, minHeight: 46)
                    .background(Color.quiet, in: .capsule)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("undo-hide")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color.paper)
    }

    private var shown:[LocalPost] {
        journal.book.communityFeed.filter{post in
            switch selection {
            case "Following":journal.book.following.contains(post.topic)
            case "Saved":post.saved
            case "My posts":post.own==true
            case "My comments":post.visibleReplies(muting:journal.book.mutedAuthors).contains(where:{$0.own==true})
            default:true
            }
        }
    }
    var body:some View {
        NavigationStack(path:$path) {
            VStack(spacing:0) {
                HStack(spacing:9) {
                    Button {path.append("@profile")} label:{AliasMark(index:journal.prefs.communityAvatar ?? 0,size:34)}
                        .accessibilityIdentifier("community-profile")
                    Button {path.append("@search")} label:{
                        HStack{Image(systemName:"magnifyingglass");Text("Search");Spacer()}
                            .padding(.horizontal,12).frame(height:36).foregroundStyle(.secondary).background(Color.quiet,in:Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("community-search")
                    CircleButton("bell","Notifications",id:"community-notices"){showNotices=true}
                }.padding(.horizontal,14)
                ChoiceBar(options:["Popular","Following","Saved","My posts","My comments"],selection:$selection,group:"feed").padding(.vertical,10)
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(spacing:6) {
                            HStack {
                                Label("Local examples",systemImage:"lock").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                                Spacer()
                                Button("Rules"){path.append("@rules")}.font(.caption.bold()).accessibilityIdentifier("community-rules")
                                Button("Interests"){path.append("@interests")}.font(.caption.bold()).accessibilityIdentifier("community-interests")
                            }.padding(.horizontal,14).padding(.vertical,8).background(Color.paper)
                            if entries.isEmpty {ContentUnavailableView("No discussions here",systemImage:"bubble.left.and.bubble.right",description:Text("Try another filter or start a local post.")).padding(.vertical,52)}
                            ForEach(entries) { entry in
                                VStack(spacing: 6) {
                                    if entry.showUndo {
                                        hiddenCard(entry.post)
                                    } else {
                                        FeedCard(post: entry.post, open: { path.append(entry.id) }, menu: {
                                            reader.scrollTo(entry.id, anchor: .top)
                                            prompt = entry.post
                                            showOptions = true
                                        })
                                        if entry.id == "archive" && selection == "Popular" { suggestions }
                                    }
                                }
                                .id(entry.id)
                            }
                            Color.clear.frame(height:65)
                        }
                    }.background(Color.cloud)
                    .onChange(of: hidden) { _, current in
                        if let current { reader.scrollTo(current, anchor: .top) }
                    }
                }
            }
            .background(Color.paper)
            .overlay(alignment:.bottomTrailing) {
                Button {showPost=true} label:{
                    Label("New post",systemImage:"square.and.pencil").font(.subheadline.bold())
                        .padding(.horizontal,17).frame(height:43).foregroundStyle(.white).background(Color.rose,in:.capsule)
                        .shadow(color:.black.opacity(0.13),radius:7,y:3)
                }.buttonStyle(.plain).padding(14).accessibilityIdentifier("new-post")
            }
            .toolbar(.hidden,for:.navigationBar)
            .navigationDestination(for: ReplyDestination.self) { target in
                DiscussionThread(identifier: target.discussion, targetReply: target.reply)
            }
            .navigationDestination(for:String.self) {name in
                switch name {
                case "@rules": CommunityRules()
                case "@interests":CommunityInterests()
                case "@search":CommunitySearch()
                case "@profile":AliasProfile()
                default:DiscussionThread(identifier:name)
                }
            }
            .confirmationDialog("Discussion options",
                                isPresented: $showOptions,
                                titleVisibility: .hidden, presenting: prompt) { post in
                Button("Hide this topic", role: .destructive) {
                    hidden = post.id
                    journal.book.localHideReasons[post.id] = "Hidden"
                }
                Button("Manage your interests"){path.append("@interests")}
                Button("Cancel",role:.cancel){}
            }
        }
        .task{journal.seedConversations()}
        .sheet(isPresented:$showPost){LocalComposer { id in
            selection="Popular"
            path.append(id)
        }}
        .fullScreenCover(isPresented:$showNotices){JournalNotices()}
    }
    private var suggestions:some View {
        VStack(alignment:.leading,spacing:13) {
            HStack {
                Text("Interests").floHeading(21)
                Spacer()
                Button("See all"){path.append("@interests")}
            }
            ScrollView(.horizontal) {
                HStack(spacing:13) {
                    ForEach(["Skin","Eating together","Sleep","Periods","Self-care"],id:\.self) {name in
                        Button {path.append("@interests")} label:{
                            VStack(alignment:.leading) {
                                let id=StudyCommunity.scenes[(StudyCommunity.topics.firstIndex(of:name) ?? 0)%StudyCommunity.scenes.count]
                                JournalCover(item:JournalLesson.get(id)).frame(width:130,height:146).clipShape(.rect(cornerRadius:12))
                                Text(name).font(.subheadline.bold())
                            }
                        }.buttonStyle(.plain)
                    }
                }
            }.scrollIndicators(.hidden)
        }.padding(16).background(Color.paper)
    }
}

struct FeedCard:View {
    @EnvironmentObject private var journal:Journal
    let post:LocalPost
    let open:()->Void
    var menu:(()->Void)?
    var thread=false
    private var following:Bool {journal.book.following.contains(post.topic)}
    private var comments:[LocalReply] {
        post.visibleReplies(muting: journal.book.mutedAuthors)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:7) {
                Text(StudyCommunity.icon(post.topic)).font(.title3)
                    .frame(width: 39, height: 39)
                    .background(post.archived == true ? Color.journalBlue.opacity(0.25) : Color.rose.opacity(0.12), in: Circle())
                    .accessibilityHidden(true)
                Text(post.topic).font(.system(size:14,weight:.semibold)).lineLimit(2)
                Button { journal.follow(post.topic) } label:{
                    Text(following ? "Following":"Follow")
                        .font(.system(size:13,weight:.medium))
                        .foregroundStyle(following ? Color.secondary:Color.rose)
                        .frame(minWidth:44,minHeight:44).contentShape(.rect)
                }.buttonStyle(.plain).selectedTrait(following)
                    .accessibilityIdentifier("follow-"+post.id)
                Spacer()
                if let menu {CircleButton("ellipsis","More options",id:"more-"+post.id,action:menu)}
            }
            Button(action:open) {
                if let name=post.illustration {
                    DiscussionArt(name: name, post: post)
                        .contentShape(.rect)
                        .padding(.horizontal, -16)
                } else {Text(post.title).floHeading(24).frame(maxWidth:.infinity,alignment:.leading).multilineTextAlignment(.leading)}
            }.buttonStyle(.plain).accessibilityIdentifier("discussion-"+post.id)
            if !post.text.isEmpty && thread { Text(post.text) }
            if !post.options.isEmpty {poll}
            HStack(spacing:20) {
                Button {
                    journal.modifyPost(post.id){ p in p.liked.toggle();p.likes=max(0,p.likes+(p.liked ? 1:-1))}
                } label:{Label(String(post.likes),systemImage:post.liked ? "heart.fill":"heart")}
                    .foregroundStyle(post.liked ? Color.rose:Color.primary).accessibilityIdentifier("like-"+post.id)
                Button(action:open){Label(String(comments.count),systemImage:"bubble.left")}
                    .foregroundStyle(Color.primary).accessibilityIdentifier("replies-"+post.id)
                Spacer()
                Button {journal.modifyPost(post.id){$0.saved.toggle()}} label:{
                    Image(systemName:post.saved ? "bookmark.fill":"bookmark").font(.title3)
                }.foregroundStyle(Color.primary).accessibilityLabel(post.saved ? "Remove bookmark":"Save discussion")
                    .accessibilityIdentifier("save-"+post.id)
            }.font(.subheadline).frame(minHeight:44).buttonStyle(.plain)
                .labelStyle(.titleAndIcon)
            if !thread,let reply=comments.first {
                Button(action:open) {
                    VStack(alignment:.leading,spacing:8) {
                        HStack(spacing:8) {
                            AliasMark(index: reply.author.utf8.count, size: 30)
                            Text(reply.author).font(.caption.bold())
                        }
                        Text(reply.text).font(.subheadline).lineSpacing(3).lineLimit(4)
                            .multilineTextAlignment(.leading)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                        .padding(.horizontal,14).padding(.vertical,12)
                        .background(Color.quiet,in:.rect(cornerRadius:13))
                }.buttonStyle(.plain)
                Button(action:open) {
                    Text(comments.count == 1 ? "View comment" : "View all \(comments.count) comments")
                        .font(.subheadline.bold()).frame(maxWidth:.infinity,minHeight:44)
                }.accessibilityIdentifier("preview-comments-"+post.id)
            }
        }.padding(.horizontal,16).padding(.vertical,9).background(Color.paper)
    }
    private var poll:some View {
        VStack(alignment:.leading,spacing:8) {
            if let title=post.question {Text(title).font(.headline)}
            ForEach(post.options.indices,id:\.self) {i in
                let show=post.choice != nil || post.own==true
                let value=post.votes.indices.contains(i) ? Double(post.votes[i])/Double(max(post.count,1)):0
                Button { journal.modifyPost(post.id){$0.vote(i)} } label:{
                    HStack {
                        Text(post.options[i]).multilineTextAlignment(.leading)
                        Spacer()
                        if show {Text(value.formatted(.percent.precision(.fractionLength(0))))}
                        else {Image(systemName:"circle").foregroundStyle(.secondary)}
                    }.font(.subheadline).padding(.horizontal,12).frame(minHeight:45)
                        .foregroundStyle(post.choice==i ? Color.white:Color.primary)
                        .background {
                            GeometryReader {box in
                                if show {Rectangle().fill(post.choice==i ? Color.rose:Color.primary.opacity(0.1)).frame(width:box.size.width*value)}
                            }
                        }.background(post.choice==i ? Color.raspberry.opacity(0.77):Color.quiet)
                        .clipShape(.rect(cornerRadius:9)).contentShape(.rect)
                }.buttonStyle(.plain).selectedTrait(post.choice==i).disabled(post.archived==true)
                    .accessibilityIdentifier("vote-\(post.id)-\(i)")
            }
            Text("\(post.count) example votes").font(.caption).foregroundStyle(.secondary)
        }
    }
}
