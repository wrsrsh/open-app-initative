import SwiftUI

private enum DestinationStep: Hashable {
    case boards, sections(UUID), create, newSection(UUID)
}

struct SavePicker: View {
    let desk: DiscoveryDesk
    let pin: String
    let previous: UUID?
    @Environment(\.dismiss) private var dismiss
    @State private var step = DestinationStep.boards
    @State private var title = ""
    @State private var secret = false
    @State private var failure: String?
    @State private var filter = ""
    @FocusState private var field: Bool

    private var heading: String {
        switch step {
        case .boards: previous == nil ? "Save to board" : "Move pin"
        case .create: "Create board"
        case .sections(let id): desk.archive.collections.board(id)?.title ?? "Board"
        case .newSection: "Add section"
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing:0) {
                if let issue = failure {
                    Text(issue).font(.subheadline).foregroundStyle(Color.pinRed).padding(10)
                }
                switch step {
                case .boards: destinations
                case .sections(let id):
                    if let board = desk.archive.collections.board(id) { sections(board) }
                case .create: create(board:nil)
                case .newSection(let id):
                    if let board = desk.archive.collections.board(id) { create(board:board) }
                }
            }
            .navigationTitle(heading)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.topBarLeading) {
                    Button {
                        failure = nil
                        switch step {
                        case .boards: dismiss()
                        case .newSection(let id): step = .sections(id)
                        default: step = .boards
                        }
                    } label: {
                        Image(systemName:step == .boards ? "xmark" : "chevron.backward")
                    }
                    .accessibilityLabel(step == .boards ? "Close" : "Back")
                    .accessibilityIdentifier("destination-close")
                }
            }
        }.presentationDragIndicator(.visible).presentationDetents([.large])
    }

    private var destinations: some View {
        VStack(spacing:12) {
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("Find a board",text:$filter)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .accessibilityIdentifier("find-board")
            }
            .padding(.horizontal,16).frame(height:46).background(Color.pinGray,in:Capsule())
            ScrollView {
                LazyVStack(spacing:9) {
                    ForEach(desk.boards.filter { filter.isEmpty || $0.title.localizedCaseInsensitiveContains(filter) }) { board in
                        let pinned = board.placement(pin) != nil
                        HStack(spacing:8) {
                            Button {
                                if board.sections.isEmpty && !pinned { place(board,nil) }
                                else { step = .sections(board.id) }
                            } label: {
                                HStack(spacing:13) {
                                    BoardPhoto(desk:desk,board:board).frame(width:64,height:64)
                                        .clipShape(.rect(cornerRadius:13))
                                    VStack(alignment:.leading,spacing:4) {
                                        HStack(spacing:5) {
                                            if board.secret { Image(systemName:"lock.fill").font(.footnote) }
                                            Text(board.title).font(.headline).lineLimit(1)
                                        }
                                        Text(pinned ? "Saved here" : "\(board.items.count) pins").font(.subheadline).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if pinned { Image(systemName:"checkmark").font(.headline) }
                                }.contentShape(Rectangle())
                            }
                            .accessibilityIdentifier("destination-"+board.title)
                            Button { step = .sections(board.id) } label: {
                                Image(systemName:"chevron.forward").font(.system(size:18,weight:.semibold))
                                    .frame(width:44,height:56)
                            }
                            .accessibilityLabel("View sections in "+board.title)
                            .accessibilityIdentifier("sections-"+board.title)
                        }
                    }
                    if desk.boards.isEmpty { Text("Create a board to start saving.").foregroundStyle(.secondary) }
                }.padding(.top,4)
            }.scrollDismissesKeyboard(.interactively)
            Button {
                title = ""; failure = nil; step = .create
            } label: { Label("Create board",systemImage:"plus") }
                .buttonStyle(.actionPin).accessibilityIdentifier("new-board")
        }.padding(.horizontal,18).padding(.vertical,14).buttonStyle(.plain)
    }

    private func sections(_ board:IdeaBoard) -> some View {
        VStack(spacing:16) {
            List {
                Button { place(board,nil) } label: {
                    HStack {
                        Label("Main board",systemImage:"square.grid.2x2")
                        Spacer()
                        if let slot = board.placement(pin),slot.section == nil { Image(systemName:"checkmark") }
                    }
                }.accessibilityIdentifier("main-board")
                ForEach(board.sections) { section in
                    Button { place(board,section.id) } label: {
                        HStack {
                            Label(section.name,systemImage:"folder")
                            Spacer()
                            if board.placement(pin)?.section == section.id { Image(systemName:"checkmark") }
                        }
                    }.accessibilityIdentifier("choose-section-"+section.name)
                }
                Button {
                    title = ""; failure = nil; step = .newSection(board.id)
                } label: { Label("Add section",systemImage:"plus.circle.fill") }
                    .accessibilityIdentifier("new-section")
                if board.placement(pin) != nil {
                    Button("Remove from board",role:.destructive) {
                        finish {
                            try desk.editBoards("Removed from "+board.title) { collection in
                                try collection.update(board.id) { $0.remove(pin) }
                            }
                        }
                    }.accessibilityIdentifier("unsave")
                }
            }
            .listStyle(.plain)
        }
    }

    private func create(board:IdeaBoard?) -> some View {
        VStack(alignment:.leading,spacing:21) {
            if let selected = desk.pin(pin) {
                PinPicture(desk:desk,pin:selected).frame(width:89,height:96)
                    .clipShape(.rect(cornerRadius:17)).frame(maxWidth:.infinity)
            }
            TextField(board == nil ? "Board name" : "Section name",text:$title)
                .font(.system(size:25,weight:.semibold)).padding(.vertical,13)
                .overlay(alignment:.bottom) { Divider() }
                .autocorrectionDisabled().focused($field)
                .accessibilityIdentifier(board == nil ? "board-name" : "section-name")
            if board == nil {
                Toggle("Keep this board secret",isOn:$secret).tint(Color.pinText)
                    .accessibilityIdentifier("board-secret")
            }
            Text(board == nil ? "All boards stay on this device. The privacy setting is local." :
                    "Save this pin to a new section of \(board?.title ?? "").")
                .font(.footnote).foregroundStyle(.secondary)
            Button(board == nil ? "Create and save" : "Add and save") {
                finish {
                    if let board {
                        try desk.editBoards("Saved to "+title) { collection in
                            var section: UUID?
                            try collection.update(board.id) { section = try $0.addSection(title) }
                            try collection.place(pin,in:board.id,section:section,movingFrom:previous)
                        }
                    } else {
                        try desk.editBoards("Saved to "+title) { collection in
                            let created = try collection.create(title,secret:secret)
                            try collection.place(pin,in:created,movingFrom:previous)
                        }
                    }
                }
            }
            .buttonStyle(.actionPin).disabled((try? LibraryProblem.checkedName(title)) == nil)
            .accessibilityIdentifier(board == nil ? "board-create" : "section-create")
            Spacer(minLength:0)
        }.padding(20).onAppear { field = true }
    }

    private func place(_ board:IdeaBoard,_ section:UUID?) {
        finish { try desk.place(pin,in:board,section:section,from:previous) }
    }

    private func finish(_ change:() throws -> Void) {
        do { try change(); dismiss() }
        catch { failure = error.localizedDescription }
    }
}

struct BoardPhoto: View {
    let desk: DiscoveryDesk
    let board: IdeaBoard
    var combined = false
    private var ids: [String] { board.orderedIDs }

    var body: some View {
        if let pin = desk.pin(board.first) {
            GeometryReader { geo in
                HStack(spacing:2) {
                    PinPicture(desk:desk,pin:pin)
                    if combined && ids.count > 1 {
                        VStack(spacing:2) {
                            ForEach(ids.dropFirst().prefix(2),id:\.self) { id in
                                if let picture = desk.pin(id) { PinPicture(desk:desk,pin:picture) }
                            }
                        }
                        .frame(width:geo.size.width*0.35)
                    }
                }
            }
        } else {
            Color.pinGray.overlay { Image(systemName:"photo").font(.title2).foregroundStyle(.secondary) }
        }
    }
}

struct BoardDetail: View {
    let desk: DiscoveryDesk
    let id: UUID
    @State private var category: UUID?
    @State private var organizing: IdeaBoard?
    @State private var requested = false
    @State private var title = ""
    @State private var issue: String?
    @Environment(\.dismiss) private var dismiss
    private var board:IdeaBoard? { desk.archive.collections.board(id) }

    var body: some View {
        ScrollView {
            if let board {
                VStack(spacing:10) {
                    Text(board.title).font(.system(size:34,weight:.bold)).tracking(-0.8)
                        .multilineTextAlignment(.center).accessibilityIdentifier("board-title")
                    HStack {
                        if board.secret { Label("Secret",systemImage:"lock.fill") }
                        Text("\(board.items.count) \(board.items.count == 1 ? "pin" : "pins")")
                            .accessibilityIdentifier("board-count")
                    }.font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                    if !board.note.isEmpty { Text(board.note).font(.body).multilineTextAlignment(.center) }
                    selection(board)
                    let visible = board.items.filter { category == nil || $0.section == category }
                    if visible.isEmpty {
                        ContentUnavailableView("No pins yet",systemImage:"bookmark",
                                               description:Text("Use Save on a pin to add it here."))
                    } else {
                        IdeaGrid(desk:desk,items:visible.compactMap { desk.pin($0.id) },prefix:"board-pin",boardID:id)
                    }
                }.padding(.horizontal,9)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible,for:.navigationBar)
        .toolbar {
            if let board, board.items.contains(where: { category == nil || $0.section == category }) {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Organize") { organizing = board }
                        .accessibilityIdentifier("board-organize")
                }
            }
            ToolbarItem(placement:.topBarTrailing) {
                Button { desk.overlay = .board(id) } label: {
                    Image(systemName:"ellipsis")
                }.accessibilityLabel("Edit board").accessibilityIdentifier("board-edit")
            }
        }
        .sheet(item: $organizing) { startingBoard in
            BoardOrganizer(desk: desk, source: startingBoard, category: category)
        }
        .alert("Add section",isPresented:$requested) {
            TextField("Name",text:$title)
            Button("Cancel",role:.cancel) {}
            Button("Add") { insertSection() }
        }
        .alert("Couldn’t create section",isPresented:Binding(get:{issue != nil},set:{ if !$0 { issue = nil } })) {
            Button("OK") { issue = nil }
        } message: { Text(issue ?? "") }
        .onChange(of:board) { _,updated in
            if updated == nil { if desk.path.last == .board(id) { dismiss() }; return }
            if let category, updated?.sections.contains(where:{ $0.id == category }) != true { self.category = nil }
        }
    }

    private func selection(_ board:IdeaBoard) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing:8) {
                chip("All",nil)
                ForEach(board.sections) { section in chip(section.name,section.id) }
                Button { title = ""; requested = true } label: {
                    Label("Section",systemImage:"plus")
                }.buttonStyle(PinCapsuleStyle(height:40)).accessibilityIdentifier("add-board-section")
            }.padding(.horizontal,6).padding(.vertical,7)
        }.scrollIndicators(.hidden)
    }

    private func chip(_ label:String,_ section: UUID?) -> some View {
        Button(label) { category = section }
            .buttonStyle(PinCapsuleStyle(ink:category == section ? .white : .pinText,
                                         color:category == section ? .pinText : .pinGray,height:40))
            .accessibilityIdentifier("board-section-"+label)
    }

    private func insertSection() {
        do {
            var created: UUID?
            try desk.editBoards("Created "+title) { collection in
                try collection.update(id) { created = try $0.addSection(title) }
            }
            category = created
        } catch { issue = error.localizedDescription }
    }
}

struct BoardForm: View {
    let desk: DiscoveryDesk
    let id: UUID?
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var summary = ""
    @State private var secret = false
    @State private var confirmRemoval = false
    @State private var issue: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Board name",text:$title).autocorrectionDisabled().accessibilityIdentifier("edit-title")
                    TextField("Description",text:$summary,axis:.vertical)
                }
                Section {
                    Toggle("Keep this board secret",isOn:$secret).tint(.pinText)
                        .accessibilityIdentifier("edit-secret")
                } footer: {
                    Text("This setting only changes the board’s local label. No board is shared online.")
                }
                if let issue { Text(issue).foregroundStyle(.red) }
                if id != nil {
                    Button("Delete board",role:.destructive) { confirmRemoval = true }
                        .accessibilityIdentifier("delete-board")
                }
            }
            .navigationTitle(id == nil ? "Create board" : "Edit board").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Done") { finish() }
                        .disabled((try? LibraryProblem.checkedName(title)) == nil)
                        .accessibilityIdentifier("apply-board")
                }
            }
            .onAppear {
                if let id,let board = desk.archive.collections.board(id) {
                    title = board.title; summary = board.note; secret = board.secret
                }
            }
            .confirmationDialog("Delete this local board?",isPresented:$confirmRemoval,titleVisibility:.visible) {
                Button("Delete local board",role:.destructive) { remove() }
                Button("Cancel",role:.cancel) {}
            } message: {
                Text("Pins saved on another board stay there.")
            }
        }
    }

    private func finish() {
        do {
            try desk.editBoards(id == nil ? "Board created" : "Board updated") { collection in
                if let id { try collection.edit(id,title:title,note:summary,secret:secret) }
                else { _ = try collection.create(title,secret:secret,note:summary) }
            }
            if id == nil { desk.tab = .saved; desk.profileCreated = false }
            dismiss()
        } catch { issue = error.localizedDescription }
    }

    private func remove() {
        guard let id else { return }
        do {
            try desk.editBoards("Board deleted") { $0.delete(id) }
            dismiss()
        } catch { issue = error.localizedDescription }
    }
}

struct SavedCollection: View {
    let desk: DiscoveryDesk
    var body: some View {
        ScrollView {
            IdeaGrid(desk:desk,items:desk.allIdeas.filter { desk.savedIDs.contains($0.id) },prefix:"saved").padding(.horizontal,9)
        }
        .navigationTitle("All pins").navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible,for:.navigationBar)
    }
}
