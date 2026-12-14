import SwiftUI
import PhotosUI

@main
struct OpenPinterest: App {
    @State private var desk: DiscoveryDesk?
    @State private var launchIssue: String?

    var body: some Scene {
        WindowGroup {
            Group {
                if let desk {
                    if desk.archive.setup.step != .home {
                        SetupJourney(desk:desk)
                    } else {
                        DiscoveryRoot(desk:desk)
                    }
                } else if let launchIssue {
                    ContentUnavailableView {
                        Label("Can’t open this collection",systemImage:"photo.on.rectangle.angled")
                    } description: {
                        Text(launchIssue)
                    } actions: {
                        Button("Retry") { load() }
                    }
                } else { ProgressView().task { load() } }
            }
            .tint(Color.pinText)
            .preferredColorScheme(.light)
        }
    }

    private func load() {
        do { desk = try DiscoveryDesk.start() }
        catch { launchIssue = error.localizedDescription }
    }
}

private enum CreationChoice { case pin, collage, board }

private struct DiscoveryRoot: View {
    @Bindable var desk: DiscoveryDesk
    @State private var photo: PhotosPickerItem?
    @State private var pendingCreation: CreationChoice?

    private func continueCreating() {
        guard let choice = pendingCreation else { return }
        pendingCreation = nil
        switch choice {
        case .pin: desk.importRequested = true
        case .collage: desk.cover = .collage(.init())
        case .board: desk.overlay = .board(nil)
        }
    }

    var body: some View {
        NavigationStack(path:$desk.path) {
            IdeaHome(desk:desk)
                .navigationBarBackButtonHidden(true)
                .toolbar(.hidden,for:.navigationBar)
                .navigationDestination(for:DiscoveryRoute.self) { route in
                    destination(route)
                }
        }
        .overlay(alignment:.bottom) {
            if desk.importing {
                ProgressView("Importing a photo…")
                    .padding().background(.regularMaterial,in:RoundedRectangle(cornerRadius:17))
                    .padding(.bottom,95)
            } else if let message = desk.toast {
                announcement(message).id(message.id)
            }
        }
        .sheet(item:$desk.overlay,onDismiss:continueCreating) { sheet in
            switch sheet {
            case .save(let id,let previous):
                SavePicker(desk:desk,pin:id,previous:previous)
            case .create:
                CreateMenu(choice:$pendingCreation)
            case .board(let id):
                BoardForm(desk:desk,id:id)
            case .profile:
                ProfileForm(desk:desk)
            case .chooseAvatar:
                AvatarChooser(desk:desk)
            case .options(let id):
                if let pin = desk.pin(id) { IdeaActions(desk:desk,pin:pin) }
            case .download(let image):
                ActivityExport(image:image)
            case .editTopics:
                TopicPicker(desk:desk,editing:true)
            }
        }
        .fullScreenCover(item:$desk.cover) { item in
            switch item {
            case .collage(let draft): CollageEditor(desk:desk,original:draft)
            case .viewer(let id):
                if let pin = desk.pin(id) { FullImage(desk:desk,pin:pin) }
            }
        }
        .photosPicker(isPresented:$desk.importRequested,selection:$photo,matching:.images)
        .onChange(of:photo) { _,item in
            guard let item else { return }
            Task { await desk.importPhoto(item); photo = nil }
        }
        .alert("OpenPinterest",isPresented:Binding(get:{ desk.error != nil },set:{ if !$0 { desk.error = nil } })) {
            Button("OK") { desk.error = nil }
        } message: { Text(desk.error ?? "") }
    }

    @ViewBuilder private func destination(_ route:DiscoveryRoute) -> some View {
        switch route {
        case .pin(let id):
            if let pin = desk.pin(id) { IdeaDetail(desk:desk,pin:pin) }
            else { missing }
        case .board(let id):
            BoardDetail(desk:desk,id:id)
        case .creator(let author):
            CreatorPage(desk:desk,author:author)
        case .visual(let id):
            if let pin = desk.pin(id) { ColorFinder(desk:desk,pin:pin) }
            else { missing }
        case .query(let initial):
            DiscoverySearch(desk:desk,initial:initial,standalone:true)
        case .allSaved:
            SavedCollection(desk:desk)
        case .credits:
            IdeaCredits(desk:desk)
        }
    }

    private var missing: some View {
        ContentUnavailableView("Unavailable",systemImage:"photo",description:Text("This image is no longer here."))
            .toolbar(.visible,for:.navigationBar)
    }

    private func announcement(_ message:PinAnnouncement) -> some View {
        HStack(spacing:11) {
            Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.green)
            Text(message.text).font(.subheadline.weight(.semibold)).lineLimit(2)
            Spacer()
            if message.undo && desk.archive.undoBoards != nil {
                Button("Undo") { desk.undoBoardEdit() }
                    .font(.subheadline.bold()).accessibilityIdentifier("undo-board-change")
            }
            Button { desk.toast = nil } label: {
                Image(systemName:"xmark").font(.caption.bold()).frame(width:26,height:28)
            }.accessibilityLabel("Close").accessibilityIdentifier("dismiss-toast")
        }
        .padding(.horizontal,15).padding(.vertical,11)
        .foregroundStyle(.white).buttonStyle(.plain)
        .background(Color.pinText,in:RoundedRectangle(cornerRadius:18))
        .padding(.horizontal,14).padding(.bottom,desk.path.isEmpty ? 69 : 10)
        .transition(.move(edge:.bottom).combined(with:.opacity))
        .task(id:message.id) {
            try? await Task.sleep(for:.seconds(6))
            if !Task.isCancelled && message.id == desk.toast?.id { desk.toast = nil }
        }
    }
}

struct IdeaHome: View {
    let desk: DiscoveryDesk
    @State private var watching = false
    private var dark: Bool { desk.tab == .home && watching }

    var body: some View {
        VStack(spacing:0) {
            ZStack {
                FeedView(desk:desk,watching:$watching)
                    .opacity(desk.tab == .home ? 1 : 0)
                    .allowsHitTesting(desk.tab == .home)
                    .accessibilityHidden(desk.tab != .home)
                if desk.tab == .search {
                    DiscoverySearch(desk:desk,initial:desk.query,standalone:false)
                }
                if desk.tab == .activity { ActivityPage(desk:desk) }
                if desk.tab == .saved { ProfilePage(desk:desk) }
            }
            HStack(spacing:0) {
                ForEach(IdeaTab.allCases) { item in
                    Button {
                        if item == .create { desk.overlay = .create }
                        else { desk.tab = item }
                    } label: {
                        VStack(spacing:3) {
                            Image(systemName:item.icon)
                                .symbolVariant(desk.tab == item ? .fill : .none)
                                .font(.system(size:24,weight:.semibold))
                                .frame(height:27)
                                .overlay(alignment:.topTrailing) {
                                    if item == .activity && desk.archive.unread > 0 {
                                        Circle().fill(Color.pinRed).frame(width:9,height:9).offset(x:4)
                                    }
                                }
                            Text(item.rawValue)
                                .font(.system(size:11,weight:desk.tab == item ? .bold : .regular))
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .frame(maxWidth:.infinity,minHeight:57)
                        .foregroundStyle(dark ? .white : Color.pinText)
                        .opacity(desk.tab == item ? 1 : 0.56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.rawValue)
                    .accessibilityIdentifier("tab-"+item.rawValue)
                    .accessibilityAddTraits(item == desk.tab ? .isSelected : [])
                }
            }
            .padding(.horizontal,4)
            .background((dark ? Color.black : .white).ignoresSafeArea(edges:.bottom))
        }
        .background((dark ? Color.black : .white).ignoresSafeArea())
    }
}

struct ActivityExport: UIViewControllerRepresentable {
    let image: UIImage
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems:[image],applicationActivities:nil)
    }
    func updateUIViewController(_ controller:UIActivityViewController,context:Context) {}
}

private struct CreateMenu: View {
    @Binding var choice: CreationChoice?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing:17) {
            Text("Start creating now").font(.title3.weight(.semibold))
            HStack(alignment:.top,spacing:14) {
                create("Pin","photo",.pin)
                create("Collage","square.on.circle",.collage)
                create("Board","square.grid.2x2",.board)
            }
            Text("Your creations stay on this device.").font(.footnote).foregroundStyle(.secondary)
        }
        .padding(24)
        .presentationDetents([.height(267),.medium])
        .presentationDragIndicator(.visible)
    }

    private func create(_ item:String,_ symbol:String,_ kind:CreationChoice) -> some View {
        Button {
            choice = kind
            dismiss()
        } label: {
            VStack(spacing:9) {
                Image(systemName:symbol).font(.system(size:30,weight:.medium))
                    .frame(width:82,height:82).background(Color.pinGray,in:RoundedRectangle(cornerRadius:19))
                Text(item).font(.system(size:15,weight:.semibold))
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("create-"+item)
    }
}
