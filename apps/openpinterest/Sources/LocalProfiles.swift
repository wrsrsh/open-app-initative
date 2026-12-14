import SwiftUI

struct ProfilePage: View {
    let desk: DiscoveryDesk
    @State private var confirm: ScrapbookPage?
    private var setup:DiscoverySetup { desk.archive.setup }
    private var created:Bool { desk.profileCreated }
    private var savedCount:Int { desk.savedIDs.count }

    var body: some View {
        VStack(spacing:0) {
            HStack {
                Menu {
                    Button("Edit interests") { desk.overlay = .editTopics }
                    Button("Image credits") { desk.path.append(.credits) }
                    if let action = desk.archive.undoTitle {
                        Button("Undo · "+action) { desk.undoBoardEdit() }
                            .accessibilityIdentifier("restore-board-edit")
                    }
                } label: {
                    Image(systemName:"ellipsis").font(.system(size:21,weight:.bold)).frame(width:44,height:44)
                }.accessibilityLabel("Profile options").accessibilityIdentifier("profile-menu")
                Spacer()
                Button { desk.overlay = .create } label: {
                    Image(systemName:"plus").font(.system(size:19,weight:.bold)).frame(width:44,height:44)
                }.accessibilityIdentifier("profile-create")
            }.padding(.horizontal,10)
            ScrollView {
                VStack(spacing:9) {
                    Button { desk.overlay = .chooseAvatar } label: { PinAvatar(desk:desk,diameter:105) }
                        .accessibilityLabel("Choose profile photo").accessibilityIdentifier("profile-photo")
                    Text(setup.handle).font(.system(size:34,weight:.semibold)).tracking(-0.85).multilineTextAlignment(.center)
                        .accessibilityIdentifier("profile-name")
                    if !desk.archive.bio.isEmpty { Text(desk.archive.bio).font(.body).multilineTextAlignment(.center) }
                    Text(identifier).font(.subheadline).foregroundStyle(.secondary)
                    Text("\(savedCount) saved · \(desk.archive.followed.count) following")
                        .font(.body.weight(.semibold)).accessibilityIdentifier("profile-count")
                        .padding(.top,6)
                    Button("Edit profile") { desk.overlay = .profile }
                        .buttonStyle(PinCapsuleStyle(height:43))
                        .accessibilityIdentifier("edit-profile").padding(.vertical,8)
                    HStack(spacing:29) {
                        tab("Created",true)
                        tab("Saved",false)
                    }.padding(.top,12).padding(.bottom,10)
                    if created { myWork } else { boards }
                }.frame(maxWidth:.infinity).padding(.horizontal,10).padding(.top,11)
            }.scrollIndicators(.hidden)
        }
        .buttonStyle(.plain)
        .confirmationDialog("Remove this collage?",isPresented:Binding(get:{confirm != nil},set:{if !$0 {confirm = nil}}),
                            titleVisibility:.visible,presenting:confirm) { page in
            Button("Remove collage",role:.destructive) {
                desk.update { $0.pages.removeAll { $0.id == page.id } }
            }
            Button("Cancel",role:.cancel) {}
        }
    }

    private var identifier:String {
        let name = setup.handle.lowercased().filter { $0.isLetter || $0.isNumber }
        return "@"+name+(setup.identity.isEmpty ? "" : " · "+setup.identity)
    }

    private func tab(_ label:String,_ target:Bool) -> some View {
        Button { desk.profileCreated = target } label: {
            VStack(spacing:7) {
                Text(label).font(.system(size:17,weight:.semibold))
                Capsule().fill(Color.pinText).frame(height:3).opacity(target == created ? 1 : 0)
            }
            .fixedSize(horizontal:true,vertical:false).contentShape(Rectangle())
        }
        .accessibilityIdentifier("profile-"+label)
        .accessibilityAddTraits(target == created ? .isSelected : [])
    }

    private var gridColumns:[GridItem] { Array(repeating:GridItem(.flexible(),spacing:10),count:2) }

    private var boards: some View {
        VStack(spacing:10) {
            Button {
                desk.path.append(.allSaved)
            } label: {
                HStack {
                    Image(systemName:"bookmark.fill")
                    Text("All pins").font(.headline)
                    Spacer()
                    Text("\(savedCount)").foregroundStyle(.secondary)
                    Image(systemName:"chevron.forward").foregroundStyle(.secondary)
                }.padding(13).background(Color.pinGray,in:RoundedRectangle(cornerRadius:15))
            }.accessibilityIdentifier("all-saved")
            LazyVGrid(columns:gridColumns,alignment:.leading,spacing:18) {
                ForEach(desk.boards) { board in
                    Button { desk.path.append(.board(board.id)) } label: {
                        VStack(alignment:.leading,spacing:5) {
                            BoardPhoto(desk:desk,board:board,combined:true)
                                .aspectRatio(1.36,contentMode:.fit)
                                .clipShape(.rect(cornerRadius:17))
                                .overlay(alignment:.topLeading) {
                                    if board.secret {
                                        Image(systemName:"lock.fill").font(.caption)
                                            .frame(width:29,height:29).background(.white,in:Circle()).padding(8)
                                    }
                                }
                            Text(board.title).font(.system(size:17,weight:.semibold)).lineLimit(1)
                            Text("\(board.items.count) \(board.items.count == 1 ? "pin" : "pins")")
                                .font(.caption).foregroundStyle(.secondary)
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }
                    .accessibilityElement(children:.ignore)
                    .accessibilityLabel(board.title)
                    .accessibilityValue("\(board.items.count) pins"+(board.secret ? ", secret" : ""))
                    .accessibilityIdentifier("board-"+board.title)
                    .contextMenu {
                        Button("Edit board") { desk.overlay = .board(board.id) }
                    }
                }
            }
            Button("Create board") { desk.overlay = .board(nil) }
                .buttonStyle(PinCapsuleStyle()).accessibilityIdentifier("profile-new-board")
                .padding(.vertical,12)
        }
    }

    @ViewBuilder private var myWork: some View {
        if desk.archive.pages.isEmpty && desk.archive.imported.isEmpty {
            ContentUnavailableView {
                Label("No creations yet",systemImage:"square.on.circle")
            } description: {
                Text("Put two photos together or add your own.")
            } actions: {
                Button("Make a collage") { desk.cover = .collage(.init()) }.buttonStyle(.savePin)
            }
        } else {
            LazyVGrid(columns:gridColumns,spacing:16) {
                ForEach(desk.archive.pages) { page in
                    Button { desk.cover = .collage(page) } label: {
                        VStack(alignment:.leading,spacing:6) {
                            PageCanvas(desk:desk,page:page)
                                .aspectRatio(0.76,contentMode:.fit)
                                .allowsHitTesting(false).accessibilityHidden(true)
                                .clipShape(.rect(cornerRadius:18))
                                .overlay { RoundedRectangle(cornerRadius:18).stroke(.black.opacity(0.08),lineWidth:1) }
                            Text(page.title).font(.headline).lineLimit(1)
                            Text("Local collage").font(.caption).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth:.infinity,alignment:.leading)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(page.title)
                    .accessibilityIdentifier("collage-"+page.title)
                    .contextMenu {
                        Button("Duplicate") {
                            var copy = page
                            copy.id = UUID()
                            copy.title = "Copy of "+page.title
                            desk.update { $0.savePage(copy) }
                        }
                        Button("Remove",role:.destructive) { confirm = page }
                    }
                }
            }
            if !desk.archive.imported.isEmpty {
                IdeaGrid(desk:desk,items:desk.archive.imported,prefix:"mine")
            }
        }
    }
}

struct CreatorPage: View {
    let desk: DiscoveryDesk
    let author:String
    private var posts:[PhotoIdea] { desk.allIdeas.filter { $0.curator == author } }
    private var subscribed:Bool { desk.archive.followed.contains(author) }
    var body: some View {
        ScrollView {
            VStack(spacing:12) {
                PinAvatar(desk:desk,idea:posts.first,diameter:106)
                Text(author).font(.largeTitle.weight(.semibold))
                Text("\(posts.count) ideas · Sample curator").font(.subheadline).foregroundStyle(.secondary)
                Button(subscribed ? "Following" : "Follow") { desk.follow(author) }
                    .buttonStyle(PinCapsuleStyle(ink:.white,color:subscribed ? .pinText : .pinRed))
                    .accessibilityIdentifier("creator-follow")
                Text("This is a fictional profile. The original artist is listed on each pin.")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .padding(.horizontal,26)
                IdeaGrid(desk:desk,items:posts,prefix:"creator")
            }.padding(.horizontal,9)
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible,for:.navigationBar)
    }
}

struct ProfileForm: View {
    let desk:DiscoveryDesk
    @State private var handle = ""
    @State private var bio = ""
    @State private var localHistory = false
    @State private var reminders = false
    @Environment(\.dismiss) private var dismiss
    private var valid:Bool {
        var copy = desk.archive.setup
        copy.handle = handle
        return copy.validHandle
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Sample profile") {
                    TextField("Profile name",text:$handle).accessibilityIdentifier("profile-handle")
                    TextField("About",text:$bio,axis:.vertical).accessibilityIdentifier("profile-bio")
                    LabeledContent("Country",value:desk.archive.setup.country)
                }
                Section {
                    Toggle("Use local activity",isOn:$localHistory)
                    Toggle("Show in-app suggestions",isOn:$reminders)
                } header: { Text("Local preferences") }
                footer: { Text("Disabling activity clears your pin viewing history. Search history can be cleared in Search.") }
            }
            .navigationTitle("Edit profile").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Done") {
                        desk.update {
                            $0.setup.handle = handle.trimmingCharacters(in:.whitespacesAndNewlines)
                            $0.setup.suggestedFromActivity = localHistory
                            $0.setup.includeReminders = reminders
                            if !localHistory { $0.visits = [] }
                            $0.bio = String(bio.prefix(240))
                        }
                        dismiss()
                    }.disabled(!valid).accessibilityIdentifier("save-profile")
                }
            }
            .onAppear {
                handle = desk.archive.setup.handle
                bio = desk.archive.bio
                localHistory = desk.archive.setup.suggestedFromActivity
                reminders = desk.archive.setup.includeReminders
            }
        }
    }
}

struct AvatarChooser: View {
    let desk:DiscoveryDesk
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:11),count:3),spacing:12) {
                    ForEach(desk.allIdeas) { item in
                        Button {
                            desk.update { $0.avatar = item.id }
                            dismiss()
                        } label: {
                            PinPicture(desk:desk,pin:item).aspectRatio(1,contentMode:.fit).clipShape(Circle())
                        }
                        .accessibilityLabel(item.title)
                    }
                }.padding(.horizontal,19)
            }.navigationTitle("Choose a photo").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Cancel") { dismiss() } }
        }
    }
}

struct ActivityPage: View {
    let desk: DiscoveryDesk
    var body: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                HStack {
                    Text("Notifications").font(.title.bold())
                    Spacer()
                    if desk.archive.unread > 0 {
                        Button("Mark all read") {
                            desk.update { archive in
                                for i in archive.notices.indices { archive.notices[i].read = true }
                            }
                        }.font(.subheadline.weight(.semibold))
                            .accessibilityIdentifier("notifications-read")
                    }
                }
                Text("Updates stored on this device").foregroundStyle(.secondary).font(.subheadline)
                ForEach(desk.archive.notices) { item in
                    Button {
                        desk.update { archive in
                            if let i = archive.notices.firstIndex(where:{ $0.id == item.id }) { archive.notices[i].read = true }
                        }
                        if let pin = desk.pin(item.thumbnail) { desk.show(pin) }
                    } label: {
                        HStack(spacing:14) {
                            if let preview = desk.pin(item.thumbnail) {
                                PinPicture(desk:desk,pin:preview).frame(width:64,height:76).clipShape(.rect(cornerRadius:15))
                            }
                            Text(item.message).font(.body.weight(item.read ? .regular : .semibold)).multilineTextAlignment(.leading)
                            Spacer()
                            if !item.read { Circle().fill(Color.pinRed).frame(width:9,height:9) }
                        }
                    }.buttonStyle(.plain)
                }
                if desk.archive.setup.includeReminders {
                    Text("From your topics").font(.headline)
                    IdeaGrid(desk:desk,items:Array(desk.visible.prefix(6)),prefix:"activity")
                }
            }.padding(17)
        }
    }
}

struct IdeaCredits: View {
    let desk:DiscoveryDesk
    var body: some View {
        List {
            Text("The photos and public collection images are credited to their original creators. Curators and captions are examples made for this app.")
                .font(.callout)
            ForEach(desk.shelf.ideas) { pin in
                HStack(alignment:.top,spacing:11) {
                    PinPicture(desk:desk,pin:pin).frame(width:70,height:83).clipShape(.rect(cornerRadius:11))
                    CreditText(pin:pin)
                }.padding(.vertical,7)
            }
        }
        .navigationTitle("Image credits").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible,for:.navigationBar)
    }
}
