import SwiftUI
import Photos
import PhotosUI
import ImageIO

enum IdeaTab: String, CaseIterable, Identifiable {
    case home = "Home", search = "Search", create = "Create", activity = "Notifications", saved = "Saved"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .home: "house"
        case .search: "magnifyingglass"
        case .create: "plus"
        case .activity: "ellipsis.message"
        case .saved: "person"
        }
    }
}

enum DiscoveryRoute: Hashable {
    case pin(String)
    case creator(String)
    case board(UUID)
    case visual(String)
    case query(IdeaQuery)
    case allSaved
    case credits
}

enum DiscoverySheet: Identifiable {
    case save(String,UUID?)
    case create
    case board(UUID?)
    case profile
    case chooseAvatar
    case options(String)
    case download(UIImage)
    case editTopics
    var id: String {
        switch self {
        case .save(let id,_): "save-"+id
        case .create: "create"
        case .board(let id): "board-"+(id?.uuidString ?? "new")
        case .profile: "profile"
        case .chooseAvatar: "avatar"
        case .options(let id): "options-"+id
        case .download: "export"
        case .editTopics: "topics"
        }
    }
}

enum DiscoveryCover: Identifiable {
    case collage(ScrapbookPage)
    case viewer(String)
    var id: String {
        switch self {
        case .collage(let page): page.id.uuidString
        case .viewer(let id): "view-"+id
        }
    }
}

struct PinAnnouncement: Identifiable {
    let id = UUID()
    let text: String
    var undo: Bool
}

@MainActor @Observable
final class DiscoveryDesk {
    let shelf: IdeaShelf
    let folder: URL
    private let file: URL
    let testing: Bool
    private(set) var archive: DiscoveryArchive
    private(set) var readOnly = false
    private(set) var savingAddress = false
    var tab = IdeaTab.home
    var path: [DiscoveryRoute] = []
    var overlay: DiscoverySheet?
    var cover: DiscoveryCover?
    var error: String?
    var toast: PinAnnouncement?
    var profileCreated = false
    var selectedHome: String?
    var query = IdeaQuery()
    var importRequested = false
    var importing = false

    static func start() throws -> DiscoveryDesk {
        let args = ProcessInfo.processInfo.arguments
        let testing = args.contains("-checkpoints")
        let folder = URL.applicationSupportDirectory.appendingPathComponent(testing ? "InspirationSamples" : "Inspiration")
        if testing && args.contains("-fresh") && FileManager.default.fileExists(atPath:folder.path) {
            try FileManager.default.removeItem(at:folder)
        }
        guard let url = Bundle.main.url(forResource:"offline-ideas",withExtension:"json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let photos = try IdeaShelf.load(url)
        let shelf = try IdeaShelf(PosterSet.insert(into:photos.ideas))
        return try DiscoveryDesk(folder:folder,shelf:shelf,args:args,testing:testing)
    }

    private init(folder:URL,shelf:IdeaShelf,args:[String],testing:Bool) throws {
        self.folder = folder
        file = folder.appendingPathComponent("library.plist")
        self.shelf = shelf
        self.testing = testing
        var store: DiscoveryArchive
        var loadIssue: String?
        do { store = try .load(file,shelf:shelf) }
        catch {
            store = try .sample(shelf)
            loadIssue = "Unable to read the local library. Changes made here won’t replace your saved file."
        }
        if testing && args.contains("-feed") && store.setup.step == .welcome {
            store.setup = .guest(topics:Self.featured(shelf))
        }
        archive = store
        readOnly = loadIssue != nil
        error = loadIssue
    }

    static func featured(_ shelf: IdeaShelf) -> [String] {
        let preferred = ["Photography","Design","Art","Astronomy","Animals"]
        return preferred.filter { shelf.topics.contains($0) } + shelf.topics.filter { !preferred.contains($0) }
    }

    var allIdeas: [PhotoIdea] { archive.imported + shelf.ideas }
    var boards: [IdeaBoard] { archive.collections.boards }
    var savedIDs: Set<String> { archive.collections.savedIDs }
    var visible: [PhotoIdea] {
        let activity = archive.setup.suggestedFromActivity ? archive.likes.union(archive.visits) : []
        let ideas = shelf.recommended(archive.setup.topics,favorites:activity,hidden:archive.hidden)
        guard let selectedHome else { return ideas }
        return ideas.filter { $0.category == selectedHome }
    }

    func pin(_ id:String?) -> PhotoIdea? {
        guard let id else { return nil }
        return shelf.byID[id] ?? archive.imported.first { $0.id == id }
    }

    func asset(_ pin: PhotoIdea) -> URL? {
        if pin.id.hasPrefix("local-") { return folder.appendingPathComponent(pin.asset) }
        if testing && ProcessInfo.processInfo.arguments.contains("-missing-photo") && pin == shelf.ideas.dropFirst().first { return nil }
        return Bundle.main.url(forResource:pin.asset,withExtension:nil)
    }

    func results(_ query: IdeaQuery) -> [PhotoIdea] {
        let catalog = archive.imported.isEmpty ? shelf : (try? IdeaShelf(allIdeas)) ?? shelf
        return catalog.results(query,saved:savedIDs)
    }

    func continueFromAddress() async throws {
        guard !savingAddress else { return }
        guard !readOnly else { throw DiscoveryArchive.AddressDraftError.readOnly }
        savingAddress = true
        defer { savingAddress = false }
        let current = archive
        let target = file
        #if DEBUG
        // The UI test holds a slow disk write open to capture the progress state.
        if testing && ProcessInfo.processInfo.arguments.contains("-slow-profile-save") {
            try await Task.sleep(for: .seconds(3))
        }
        #endif
        archive = try await Task.detached(priority: .userInitiated) {
            try current.savingExampleAddress(to: target)
        }.value
    }

    func update(_ change: (inout DiscoveryArchive) -> Void) {
        guard !savingAddress else { return }
        change(&archive)
        persist()
    }

    func edit(_ change: (inout DiscoverySetup) -> Void) {
        update { change(&$0.setup) }
    }

    private func persist() {
        guard !readOnly else { return }
        do { try archive.write(file) }
        catch { self.error = "Couldn’t save your changes. \(error.localizedDescription)" }
    }

    func guest() {
        let topics = Self.featured(shelf)
        update { $0.setup = .guest(topics:topics) }
    }

    func announce(_ message:String,undo:Bool = false) {
        toast = PinAnnouncement(text:message,undo:undo)
    }

    func editBoards(_ message:String,_ edit: (inout IdeaBoards) throws -> Void) throws {
        guard !readOnly else { throw CocoaError(.fileWriteNoPermission) }
        guard !savingAddress else { throw CocoaError(.fileWriteUnknown) }
        let next = try archive.savingBoards(message, to: file, shelf: shelf, edit: edit)
        guard next.collections != archive.collections else { announce("Already saved here"); return }
        archive = next
        announce(message,undo:true)
    }

    func undoBoardEdit() {
        guard archive.undoBoards != nil, !savingAddress else { return }
        do {
            guard !readOnly else { throw CocoaError(.fileWriteNoPermission) }
            archive = try archive.undoingBoards(to: file, shelf: shelf)
        } catch {
            self.error = "Couldn’t undo the board change. " + error.localizedDescription
            return
        }
        if case .board(let id) = path.last, archive.collections.board(id) == nil { path.removeLast() }
        announce("Change undone")
    }

    func place(_ pin:String,in board:IdeaBoard,section:UUID? = nil,from:UUID? = nil) throws {
        let name = (board.sections.first { $0.id == section })?.name ?? board.title
        let action = from == nil ? "Saved to " : "Moved to "
        try editBoards(action+name) { try $0.place(pin,in:board.id,section:section,movingFrom:from) }
    }

    func like(_ id:String) {
        update { if !$0.likes.insert(id).inserted { $0.likes.remove(id) } }
    }

    func follow(_ author:String) {
        update { if !$0.followed.insert(author).inserted { $0.followed.remove(author) } }
    }

    func hide(_ id:String) {
        update { $0.hidden.insert(id) }
        if case .pin(let current) = path.last, current == id { path.removeLast() }
        announce("Hidden from Home")
    }

    func show(_ idea:PhotoIdea) {
        if archive.setup.suggestedFromActivity { update { $0.recordView(idea.id) } }
        path.append(.pin(idea.id))
    }

    #if DEBUG && targetEnvironment(simulator)
    private var checkedBlockedDestination = false
    #endif

    func storePage(_ draft: ScrapbookPage) throws {
        guard !readOnly else { throw DiscoveryArchive.PageSaveError.readOnly }
        guard !savingAddress else { throw DiscoveryArchive.PageSaveError.busy }
        var destination = file
        #if DEBUG && targetEnvironment(simulator)
        // Exercise the real atomic write against a regular file used as a
        // parent. The save must fail once without disturbing the old draft.
        if testing && !checkedBlockedDestination &&
            ProcessInfo.processInfo.arguments.contains("-blocked-collage-replacement") &&
            archive.pages.contains(where: { $0.id == draft.id }) && FileManager.default.fileExists(atPath: file.path) {
            checkedBlockedDestination = true
            destination = file.appendingPathComponent("unwritable.plist")
        }
        #endif
        archive = try archive.savingPage(draft, to: destination, shelf: shelf)
        cover = nil
        profileCreated = true
        path.removeAll()
        tab = .saved
        announce("Collage saved on this device")
    }

    func importPhoto(_ selection: PhotosPickerItem) async {
        guard !importing else { return }
        importing = true
        defer { importing = false }
        do {
            guard let bytes = try await selection.loadTransferable(type:Data.self) else { throw CocoaError(.fileReadCorruptFile) }
            let author = archive.setup.handle
            let result = try await Task.detached(priority:.userInitiated) {
                try PinImport.decode(bytes,author:author)
            }.value
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try result.1.write(to:folder.appendingPathComponent(result.0.asset),options:.atomic)
            update { $0.imported.insert(result.0,at:0) }
            profileCreated = true
            tab = .saved
            path.removeAll()
            show(result.0)
        } catch { self.error = "Couldn't load this photo. \(error.localizedDescription)" }
    }

    func saveToPhotos(_ image:UIImage) async {
        let state = await PHPhotoLibrary.requestAuthorization(for:.addOnly)
        guard state == .authorized || state == .limited else {
            error = "To save to Photos, allow access in Settings. You can still use the share sheet."
            return
        }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAsset(from:image)
            }
            announce("Saved to Photos")
        } catch { self.error = error.localizedDescription }
    }
}

private enum PinImport {
    static func decode(_ data:Data,author:String) throws -> (PhotoIdea,Data) {
        let params = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                      kCGImageSourceCreateThumbnailWithTransform:true,
                      kCGImageSourceThumbnailMaxPixelSize:1800] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData,nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source,0,params),
              min(image.width,image.height) >= 100,
              let jpeg = UIImage(cgImage:image).jpegData(compressionQuality:0.89)
        else { throw CocoaError(.fileReadCorruptFile) }
        var pixels = [UInt8](repeating:0,count:36)
        let samples: [Int] = pixels.withUnsafeMutableBytes { (raw:UnsafeMutableRawBufferPointer) -> [Int] in
            guard let context = CGContext(data:raw.baseAddress,width:3,height:3,bitsPerComponent:8,bytesPerRow:12,
                                          space:CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
            context.interpolationQuality = .high
            context.draw(image,in:CGRect(x:0,y:0,width:3,height:3))
            return (0..<9).map { n in
                let r = Int(raw[n*4]),g = Int(raw[n*4+1]),b = Int(raw[n*4+2])
                return (r << 16) | (g << 8) | b
            }
        }
        guard samples.count == 9 else { throw CocoaError(.fileReadCorruptFile) }
        let key = "local-"+UUID().uuidString
        let idea = PhotoIdea(id:key,asset:key+".jpg",width:image.width,height:image.height,title:"My photo",
                             caption:"A photo from your local library. Only you can see this copy.",
                             category:"My photos",tags:["photo","personal"],colors:["Personal"],samples:samples,
                             curator:author,credit:"From your photo library",license:"Personal copy",source:"",original:"My photo")
        return (idea,jpeg)
    }
}
