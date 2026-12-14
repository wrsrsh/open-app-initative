import SwiftUI

struct LocalComposer:View {
    @EnvironmentObject private var journal: Journal
    @Environment(\.dismiss) private var dismiss
    @State private var draft=LocalDraft()
    @State private var topic=false
    @State private var scene=false
    @State private var leave=false
    private enum Field:Hashable {case post,question,option(Int)}
    @FocusState private var focused:Field?
    @State private var restored=false
    var submitted:(String)->Void
    private func post() {
        guard let value=draft.newPost(author:journal.communityName,day:journal.today) else{return}
        var book=journal.book
        book.postDraft=nil
        book.posts.insert(value,at:0)
        book.muted.remove(value.topic)
        journal.book=book
        dismiss()
        submitted(value.id)
    }
    var body:some View {
        NavigationStack {
            ScrollViewReader { proxy in
              ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    HStack {
                        AliasMark(index:journal.prefs.communityAvatar ?? 0,size:33)
                        Text(journal.communityName).font(.subheadline.bold())
                        Spacer()
                        Text("Only on this device").font(.caption).foregroundStyle(.secondary)
                    }
                    TextField("What’s on your mind?",text:$draft.text,axis:.vertical).lineLimit(3...12)
                        .font(.body).focused($focused,equals:.post).accessibilityIdentifier("draft-text")
                    if let art=draft.illustration {
                        JournalCover(item:JournalLesson.get(art)).frame(height:159).clipShape(.rect(cornerRadius:12))
                            .overlay(alignment:.topTrailing){
                                CircleButton("xmark.circle.fill","Remove image"){draft.illustration=nil}
                            }
                    }
                    if draft.hasPoll {poll}
                }.padding(16)
              }.scrollDismissesKeyboard(.interactively)
                .onChange(of:focused) { _,field in
                    guard let field,field != .post else{return}
                    withAnimation(.easeOut(duration:0.2)) {proxy.scrollTo(field,anchor:.center)}
                }
                .safeAreaInset(edge:.bottom,spacing:0) {
                    HStack(spacing:10) {
                        CircleButton("photo","Choose illustration",id:"draft-image"){scene=true}
                        CircleButton("list.bullet","Add or remove poll",id:"draft-poll"){focused=nil;draft.hasPoll.toggle()}
                        Spacer()
                        FloAction("Post",id:"draft-post",enabled:draft.valid,compact:true){focused=nil;topic=true}
                    }.padding(.horizontal,14).padding(.vertical,8).background(.regularMaterial)
                }
            }
                .navigationTitle("New post").navigationBarTitleDisplayMode(.inline)
                .toolbar{ToolbarItem(placement:.cancellationAction) {
                    Button {
                        if draft==LocalDraft() { dismiss() } else {leave=true}
                    } label:{Image(systemName:"xmark")}.accessibilityIdentifier("cancel-post")
                }}
                .navigationDestination(isPresented:$topic) {
                    ScrollView {
                        VStack(spacing:8) {
                            ForEach(StudyCommunity.topics,id:\.self){name in
                                Button {draft.topic=name} label:{
                                    Text(name).font(.body).frame(maxWidth:.infinity,minHeight:54,alignment:.leading)
                                        .padding(.horizontal,16).foregroundStyle(draft.topic==name ? Color.white:Color.primary)
                                        .background(draft.topic==name ? Color.rose:Color.quiet,in:.rect(cornerRadius:10))
                                }.buttonStyle(.plain).selectedTrait(draft.topic==name).accessibilityIdentifier("draft-topic-"+name)
                            }
                        }.padding(16)
                    }.navigationTitle("Choose category").navigationBarTitleDisplayMode(.inline)
                        .safeAreaInset(edge:.bottom){
                            VStack {
                                Text("This example will be visible on this device only.").font(.caption).foregroundStyle(.secondary)
                                FloAction("Done",id:"publish-local-post",enabled:!draft.topic.isEmpty,compact:true,action:post)
                            }.frame(maxWidth:.infinity).padding(12).background(.regularMaterial)
                        }
                }
        }.interactiveDismissDisabled(draft != LocalDraft())
            .onAppear {
                guard !restored else{return}
                restored=true
                draft=journal.book.postDraft ?? LocalDraft()
                focused = .post
            }
            .alert("Keep your draft?",isPresented:$leave) {
                Button("Save draft"){journal.book.postDraft=draft;dismiss()}
                Button("Discard",role:.destructive) {journal.book.postDraft=nil;dismiss()}
                Button("Cancel",role:.cancel){}
            }
            .sheet(isPresented:$scene) {
                VStack {
                    FlowHeader(title:"Illustration")
                    ScrollView {
                        LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())]) {
                            ForEach(StudyCommunity.scenes,id:\.self) {name in
                                Button {draft.illustration=name;scene=false} label:{
                                    JournalCover(item:JournalLesson.get(name)).frame(height:120).clipShape(.rect(cornerRadius:14))
                                }.accessibilityLabel(JournalLesson.get(name).title)
                            }
                        }.padding(16)
                    }
                }
            }
    }
    private var poll:some View {
        VStack(alignment:.leading,spacing:12) {
            Divider()
            HStack {Text("Poll").font(.headline);Spacer();CircleButton("xmark.circle.fill","Remove poll",id:"remove-poll"){focused=nil;draft.hasPoll=false}}
            TextField("Your question",text:$draft.question).padding(12)
                .focused($focused,equals:.question).submitLabel(.next)
                .onSubmit {focused = .option(0)}
                .background(Color.quiet,in:.rect(cornerRadius:9)).accessibilityIdentifier("poll-question")
                .id(Field.question)
            Text("Answers").font(.headline)
            ForEach(draft.options.indices,id:\.self){i in
                HStack {
                    TextField("Option \(i+1)",text:Binding(get:{draft.options.indices.contains(i) ? draft.options[i]:""},set:{
                        if draft.options.indices.contains(i) {draft.options[i]=$0}
                    })).padding(12).background(Color.quiet,in:.rect(cornerRadius:9)).accessibilityIdentifier("poll-option-\(i)")
                        .focused($focused,equals:.option(i))
                        .submitLabel(i+1 < draft.options.count ? .next : .done)
                        .onSubmit {focused = i+1 < draft.options.count ? .option(i+1):nil}
                        .id(Field.option(i))
                    if draft.options.count>2 {
                        CircleButton("minus.circle","Remove option \(i+1)"){focused=nil;draft.options.remove(at:i)}
                    }
                }
            }
            if draft.options.count<6 {
                Button {draft.options.append("");focused = .option(draft.options.count-1)} label:{Label("Add option",systemImage:"plus.circle")}.frame(maxWidth:.infinity)
                    .accessibilityIdentifier("poll-add")
            }
            if !draft.valid && !draft.question.isEmpty {Text("Enter a post, a question and at least two different answers.").font(.caption).foregroundStyle(.secondary)}
        }
    }
}

struct DiscussionThread:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    let identifier:String
    var targetReply: UUID? = nil
    @AccessibilityFocusState private var focusedReply: UUID?
    @State private var sort="Top"
    @State private var comment=""
    @State private var parent:LocalReply?
    @State private var options:LocalReply?
    @State private var reported=false
    @State private var confirmDelete=false
    @State private var opening=true
    @FocusState private var composing:Bool
    private var post:LocalPost? {
        guard journal.book.localHideReasons[identifier] == nil else { return nil }
        return journal.book.communityFeed.first { $0.id == identifier }
    }
    private var clean:String {comment.trimmingCharacters(in:.whitespacesAndNewlines)}
    private var replies:[LocalReply] {
        post?.visibleReplies(muting: journal.book.mutedAuthors) ?? []
    }
    private var comments:[LocalReply] {
        let roots=replies.filter{$0.parent==nil}
        if sort=="My" {return replies.filter{$0.own==true}}
        if sort=="Newest" {return roots.reversed()}
        return roots.sorted{$0.likes>$1.likes}
    }
    private func submit() {
        guard !clean.isEmpty,post?.archived != true else{return}
        let response=LocalReply(author:journal.communityName,text:clean,parent:parent?.id,own:true)
        journal.modifyPost(identifier){$0.comments.append(response)}
        comment="";parent=nil;sort="My";composing=false
    }
    var body: some View {
        Group {
            if opening {
                VStack(alignment:.leading,spacing:16) {
                    RoundedRectangle(cornerRadius:14).fill(Color.quiet).frame(height:272)
                    ForEach(0..<3,id:\.self){_ in
                        HStack(alignment:.top) {
                            Circle().fill(Color.quiet).frame(width:33,height:33)
                            VStack(alignment:.leading) {
                                Capsule().fill(Color.quiet).frame(width:129,height:14)
                                RoundedRectangle(cornerRadius:10).fill(Color.quiet).frame(height:69)
                            }
                        }
                    }
                    Spacer()
                }.padding(14).accessibilityElement(children:.ignore).accessibilityLabel("Opening conversation").accessibilityIdentifier("discussion-loading")
            } else if let post {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing:12) {
                            FeedCard(post:post,open:{withAnimation{proxy.scrollTo("comments",anchor:.top)}},thread:true)
                            ChoiceBar(options:["Top","Newest","My"],selection:$sort,group:"reply-sort").id("comments")
                            Text("Fictional conversation · Nothing is sent").font(.caption).foregroundStyle(.secondary)
                            if let targetReply, !replies.contains(where: { $0.id == targetReply }) {
                                Label("This reply is no longer visible.", systemImage: "eye.slash")
                                    .font(.subheadline).foregroundStyle(.secondary)
                                    .accessibilityIdentifier("reply-unavailable")
                            }
                            if comments.isEmpty { ContentUnavailableView("No replies yet",systemImage:"bubble") }
                            ForEach(comments){row in
                                reply(row)
                                if sort != "My" {
                                    ForEach(replies.filter{$0.parent==row.id}) {child in reply(child).padding(.leading,31)}
                                }
                            }
                        }.padding(.bottom,20)
                    }.scrollDismissesKeyboard(.interactively)
                        .task(id: targetReply) {
                            guard let targetReply, replies.contains(where: { $0.id == targetReply }) else { return }
                            await Task.yield()
                            guard !Task.isCancelled else { return }
                            proxy.scrollTo("reply-" + targetReply.uuidString, anchor: .center)
                            focusedReply = targetReply
                        }
                        .onChange(of:sort) {_,new in if new=="My" {withAnimation{proxy.scrollTo("comments",anchor:.top)}} }
                        .safeAreaInset(edge:.bottom){
                            if post.archived==true {
                                Label("Archived conversation · Read only",systemImage:"lock.fill")
                                    .font(.footnote).padding(12).frame(maxWidth:.infinity).background(.regularMaterial)
                            } else {composer}
                        }
                }.navigationTitle(post.topic).navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        if post.own==true {
                            ToolbarItem(placement:.primaryAction) {
                                Button {confirmDelete=true} label:{Image(systemName:"trash")}.accessibilityLabel("Delete local post")
                            }
                        }
                    }
            } else {ContentUnavailableView("Discussion unavailable",systemImage:"bubble.left.and.exclamationmark.bubble.right")}
        }
        .task(id:identifier) {
            if journal.testing && ProcessInfo.processInfo.arguments.contains("-slow-materials") {
                try? await Task.sleep(for:.seconds(2.3))
            }
            if !Task.isCancelled {opening=false}
        }
        .alert("Comment options",isPresented:Binding(get:{options != nil},set:{if !$0{options=nil}}),presenting:options) { row in
            if row.own==true {
                Button("Delete comment",role:.destructive) {
                    journal.modifyPost(identifier) {p in p.comments.removeAll{$0.id==row.id || $0.parent==row.id}}
                }
            } else {
                Button("Report comment"){reported=true}
                Button("Report user"){reported=true}
                Button("Block user",role:.destructive){
                    if parent?.author == row.author { parent = nil }
                    var people=journal.book.mutedAuthors ?? []
                    people.insert(row.author)
                    journal.book.mutedAuthors=people
                }
            }
            Button("Cancel",role:.cancel){}
        }
        .alert("Delete your example post?",isPresented:$confirmDelete) {
            Button("Delete",role:.destructive){journal.book.posts.removeAll{$0.id==identifier};dismiss()}
            Button("Cancel",role:.cancel){}
        }
        .sheet(isPresented:$reported) {
            VStack(spacing:16) {
                Image(systemName:"checkmark").font(.system(size:42,weight:.bold))
                Text("Example report").floHeading(27)
                Text("You’ve finished the local preview. No report was sent and no moderator has been contacted.")
                    .multilineTextAlignment(.center)
                FloAction("OK",id:"report-receipt"){reported=false}
            }.padding(25).presentationDetents([.height(308)])
        }
    }
    private func reply(_ row:LocalReply)->some View {
        let index=post?.comments.firstIndex(where:{$0.id==row.id}) ?? 0
        return HStack(alignment:.top,spacing:9) {
            AliasMark(index:row.own==true ? journal.prefs.communityAvatar ?? 0:(index+1)%6,size:26)
            VStack(alignment:.leading,spacing:8) {
                if row.id == targetReply {
                    Label("Search match", systemImage: "magnifyingglass")
                        .font(.caption.bold()).accessibilityIdentifier("reply-match")
                }
                Text(row.author).font(.caption.bold()).foregroundStyle(.secondary)
                Text(row.text).font(.callout).fixedSize(horizontal:false,vertical:true)
                    .accessibilityFocused($focusedReply, equals: row.id)
                    .accessibilityIdentifier(row.id == targetReply ? "reply-match-text" : "reply-body-" + String(index))
                HStack {
                    if post?.archived != true {
                        Button("Reply"){
                            if let key=row.parent {parent=post?.comments.first{$0.id==key}} else {parent=row}
                            composing=true
                        }.accessibilityIdentifier("reply-to-\(index)")
                    }
                    Spacer()
                    Button {
                        journal.modifyPost(identifier){p in
                            if let i=p.comments.firstIndex(where:{$0.id==row.id}) {
                                p.comments[i].liked.toggle()
                                let new=p.comments[i].likes+(p.comments[i].liked ? 1:-1)
                                p.comments[i].likes=max(0,new)
                            }
                        }
                    } label:{Label(String(row.likes),systemImage:row.liked ? "heart.fill":"heart")}
                        .foregroundStyle(row.liked ? Color.rose:Color.secondary).accessibilityIdentifier("reply-like-\(index)")
                }.font(.footnote)
            }.padding(12).background(Color.quiet,in:.rect(cornerRadius:13))
                .overlay {
                    if row.id == targetReply {
                        RoundedRectangle(cornerRadius: 13).stroke(Color.rose, lineWidth: 1.5)
                            .allowsHitTesting(false)
                    }
                }
            CircleButton("ellipsis","More",id:"reply-menu-\(index)"){options=row}.frame(width:44)
        }.padding(.horizontal,12)
            .id("reply-" + row.id.uuidString)
    }
    private var composer:some View {
        VStack(spacing:4) {
            if let parent {
                HStack {
                    Text("Reply to \(parent.author)").font(.caption)
                    Spacer()
                    Button("Cancel"){self.parent=nil}
                }
            }
            HStack(alignment:.bottom) {
                TextField(parent==nil ? "Write a comment…":"Write a reply…",text:$comment,axis:.vertical)
                    .lineLimit(1...5).focused($composing).padding(12).background(Color.quiet,in:.rect(cornerRadius:17))
                    .accessibilityIdentifier("reply-text")
                Button(action:submit){Image(systemName:"arrow.up.circle.fill").font(.title).frame(width:43,height:43)}
                    .disabled(clean.isEmpty).accessibilityLabel("Send").accessibilityIdentifier("reply-send")
            }
        }.padding(10).background(.regularMaterial)
    }
}
