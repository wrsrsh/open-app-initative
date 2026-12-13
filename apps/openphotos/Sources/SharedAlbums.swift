import SwiftUI

/// A local album keeps an editable participant checklist. Only the standard
/// share sheet can send media. Participants and their details are not exported.
struct AlbumSharePlan: Codable, Hashable, Sendable {
    var participants: [String] = []
    var created: Date = .now
    var edited: Date?
}

enum AlbumsTab:String,CaseIterable,Identifiable {
    case personal="Personal",shared="Shared",activity="Activity"
    var id:Self {self}
}

struct SharedAlbumEditor:View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    var album:Album?
    @State private var title=""
    @State private var participants:[String]=[]
    @State private var selected=Set<String>()
    @State private var adding=false
    @State private var choosing=false
    @State private var ready=false
    @FocusState private var editing:Bool
    private var name:String {title.trimmingCharacters(in:.whitespacesAndNewlines)}
    private var rows:[Photo] {library.visible.filter{selected.contains($0.id)}}
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing:9) {
                        Color.clear.frame(width:136,height:136)
                            .background(.quaternary,in:.rect(cornerRadius:16))
                            .overlay {
                                if let first=rows.first {Thumbnail(item:first,size:520)}
                                else {Image(systemName:"photo.fill").font(.largeTitle).foregroundStyle(.tertiary)}
                            }.clipShape(.rect(cornerRadius:16))
                        Button(rows.isEmpty ? "Add Photos":"Edit Photos (\(rows.count))") {choosing=true}
                            .buttonStyle(.bordered).controlSize(.small).accessibilityIdentifier("shared.pick")
                    }.frame(maxWidth:.infinity).listRowBackground(Color.clear)
                }
                TextField("Shared Album Name",text:$title)
                    .focused($editing).submitLabel(.done).accessibilityIdentifier("shared.name")
                Section {
                    ForEach(participants,id:\.self) { value in
                        HStack(spacing:10) {
                            Text(String(value.prefix(1)).uppercased()).font(.body.bold())
                                .foregroundStyle(.white).frame(width:38,height:38)
                                .background(Color.indigo.gradient,in:.circle)
                            Text(value).lineLimit(2)
                            Spacer()
                            Text("Draft").font(.footnote).foregroundStyle(.secondary)
                        }
                    }.onDelete {participants.remove(atOffsets:$0)}
                    Button("Add Participants") {editing=false;adding=true}
                        .accessibilityIdentifier("shared.people")
                } footer: {
                    Text("Only you can see this list. Saving won’t send invitations. Open the album and choose Share to send photos yourself.")
                }
            }
            .navigationTitle(album == nil ? "New Shared Album":"Edit Shared Album").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {Button(role:.cancel){dismiss()}.accessibilityIdentifier("shared.cancel")}
                ToolbarItem(placement:.confirmationAction){
                    Button(album == nil ? "Create":"Save"){save()}
                        .disabled(name.isEmpty).accessibilityIdentifier("shared.save")
                }
            }
            .onAppear {
                if !ready {
                    if let album {
                        title=album.name
                        participants=album.sharePlan?.participants ?? []
                        selected=Set(album.items)
                    }
                    ready=true
                    editing=album == nil
                }
            }
            .sheet(isPresented:$adding){ParticipantEditor(people:$participants)}
            .sheet(isPresented:$choosing){AlbumSelection(chosen:$selected)}
        }
    }
    private func save(){
        guard !name.isEmpty else{return}
        let ids=rows.map(\.id)
        let visible=Set(library.visible.map(\.id))
        let success=library.change {next in
            if let album,let i=next.albums.firstIndex(where:{$0.id == album.id}) {
                next.albums[i].name=name
                next.albums[i].items=album.items.filter{!visible.contains($0)}+ids
                next.albums[i].sharePlan?.participants=participants
                next.albums[i].sharePlan?.edited = .now
            } else if album == nil {
                next.albums.append(Album(name:name,items:ids,sharePlan:AlbumSharePlan(participants:participants)))
            }
        }
        if success {dismiss()}
    }
}

private struct ParticipantEditor:View {
    @Binding var people:[String]
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused:Bool
    @State private var pending=[String]()
    @State private var query=""
    private var trimmed:String {query.trimmingCharacters(in:.whitespacesAndNewlines)}
    private var valid:Bool {
        !trimmed.isEmpty && !(pending+people).contains(where:{$0.localizedCaseInsensitiveCompare(trimmed) == .orderedSame})
    }
    var body:some View {
        NavigationStack {
            VStack(spacing:9) {
                HStack(alignment:.firstTextBaseline) {
                    Text("To").foregroundStyle(.secondary)
                    TextField("Name or email",text:$query).focused($focused)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.next)
                        .onSubmit {insert()}.accessibilityIdentifier("participant.query")
                    Button {insert()} label:{Image(systemName:"plus.circle.fill").font(.title3)}
                        .disabled(!valid).accessibilityIdentifier("participant.add")
                }.padding(.horizontal).frame(minHeight:44)
                Divider()
                if !trimmed.isEmpty {
                    Button {insert()} label: {
                        HStack {
                            Image(systemName:"person.crop.circle.fill").symbolRenderingMode(.hierarchical).font(.largeTitle)
                            VStack(alignment:.leading) {
                                Text(trimmed).font(.body.bold()).lineLimit(1)
                                Text(valid ? "Add to draft":"Already in the draft").font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                        }.contentShape(.rect).padding(.horizontal)
                    }.disabled(!valid)
                }
                List {
                    ForEach(pending,id:\.self) { value in
                        Label(value,systemImage:"person.crop.circle.fill").foregroundStyle(.blue)
                    }.onDelete { pending.remove(atOffsets:$0) }
                }.listStyle(.plain)
                Text("Saved on this device. No invitation will be sent.").font(.footnote).foregroundStyle(.secondary)
            }
            .navigationTitle("Add Participants").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button(role:.cancel){dismiss()}}
                ToolbarItem(placement:.confirmationAction){
                    Button(role:.confirm) {
                        if valid {insert()}
                        people+=pending
                        dismiss()
                    }.disabled(pending.isEmpty && !valid).accessibilityIdentifier("participant.done")
                }
            }.onAppear {focused=true}
        }
    }
    private func insert(){
        guard valid else {return}
        pending.append(trimmed)
        query=""
        focused=true
    }
}

struct SharingActivity:View {
    @Environment(Library.self) private var library
    private struct Event:Identifiable {
        let id:String,title:String,time:Date
        let route: CollectionRoute
    }
    private var events:[Event] {
        var all=[Event]()
        for album in library.sharedAlbums {
            guard let plan=album.sharePlan else {continue}
            all.append(Event(id:"create"+album.id,title:"You created “\(album.name)”",time:plan.created,route:.album(album.id)))
            if let edited=plan.edited {
                all.append(Event(id:"edit"+album.id,title:"You edited “\(album.name)”",time:edited,route:.album(album.id)))
            }
        }
        for photo in library.visible {
            if let time=photo.shared {
                all.append(Event(id:"sent"+photo.id,title:"You shared \(photo.title)",time:time,route:.folder(.shared)))
            }
        }
        return all.sorted {$0.time>$1.time}
    }
    var body:some View {
        if events.isEmpty {ContentUnavailableView("No Activity",systemImage:"clock",description:Text("Shared albums and photos you share from this device appear here."))}
        else {
            List(events) { item in
                NavigationLink(value:item.route) {
                    HStack(spacing:12) {
                        Image(systemName:"person.2.circle.fill").font(.title).foregroundStyle(.secondary)
                        VStack(alignment:.leading,spacing:4) {
                            Text(item.title)
                            Text(item.time,style:.relative).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            }.listStyle(.plain)
        }
    }
}
