import Foundation

enum ArchiveChecks {
    static func run(_ shelf: IdeaShelf) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let file = directory.appendingPathComponent("check.plist")
        defer { try? FileManager.default.removeItem(at:directory) }
        var archive = try DiscoveryArchive.load(file,shelf:shelf)
        let ids = archive.collections.boards.map(\.id)
        let photo = shelf.ideas[0].id
        let second = shelf.ideas[1].id
        archive.setup.address = "should-not-persist@invalid.test"
        archive.setup.step = .address
        archive.remember("Cloud")
        archive.remember("cloud")
        archive.remember("ocean")
        precondition(archive.queries == ["ocean","cloud"])
        try archive.editBoards("Saved") { try $0.place(photo,in:ids[0]) }
        try archive.editBoards("Moved") { try $0.place(photo,in:ids[1],movingFrom:ids[0]) }
        try archive.write(file)
        archive = try DiscoveryArchive.load(file,shelf:shelf)
        precondition(archive.setup.address.isEmpty && archive.setup.step == .address)
        precondition(archive.collections.containing(photo).map(\.id) == [ids[1]])

        // A real-looking address cannot move ahead, even outside the form.
        var profile = archive
        profile.setup.address = "someone@invalid.test"
        precondition((try? profile.savingExampleAddress(to:file)) == nil)
        profile.setup.address = "new@example.net"
        let blocked = file.appendingPathComponent("inside-a-file.plist")
        precondition((try? profile.savingExampleAddress(to:blocked)) == nil)
        let unchanged = try DiscoveryArchive.load(file,shelf:shelf)
        precondition(profile.setup.step == .address && unchanged == archive)
        let next = try profile.savingExampleAddress(to:file)
        let restored = try DiscoveryArchive.load(file,shelf:shelf)
        precondition(restored == next && next.setup.step == .handle)
        precondition(restored.setup.address == "new@example.net")
        precondition((try? next.savingExampleAddress(to:file)) == nil)
        precondition(restored.collections == archive.collections)
        print("Passed interrupted address save, invalid example, recovery and repeat submission")

        archive.undo()
        precondition(archive.collections.containing(photo).map(\.id) == [ids[0]])
        var editor = PageHistory()
        editor.append(.photo(photo))
        editor.append(.photo(second))
        guard var item = editor.focused else { preconditionFailure("No photo selected") }
        item.adjust(x:0.215,y:0.76,width:0.64,angle:-33)
        item.shape = .arch
        editor.change { $0.replace(item); $0.move(item.id,by:-1) }
        precondition(editor.page.images == [second,photo])
        editor.undo()
        precondition(editor.page.images == [photo,second])
        editor.redo()
        precondition(editor.focused == item)
        editor.append(.words("Yellow sampler"))
        editor.append(.line([PaperPoint(x:0.32,y:0.11),PaperPoint(x:0.61,y:0.32)]))
        precondition(editor.page.valid(allowed:[photo,second]))
        archive.savePage(editor.page)
        let first = archive.pages
        var abandoned = PageHistory()
        abandoned.append(.photo(second))
        precondition(first.count == 1 && abandoned.page.id != first[0].id)
        try archive.write(file)
        archive = try DiscoveryArchive.load(file,shelf:shelf)
        precondition(first == archive.pages && archive.pages[0].pieces[0] == item)
        var replacement = first[0]
        replacement.title = "  Evening light  "
        let originalBytes = try Data(contentsOf: file)
        precondition((try? archive.savingPage(replacement, to: blocked, shelf: shelf)) == nil)
        let afterFailure = try Data(contentsOf: file)
        precondition(afterFailure == originalBytes && first == archive.pages)
        var invalid = PageHistory()
        invalid.append(.photo("never-imported"))
        precondition((try? archive.savingPage(invalid.page, to: file, shelf: shelf)) == nil)
        let afterInvalid = try Data(contentsOf: file)
        precondition(afterInvalid == originalBytes)
        let committed = try archive.savingPage(replacement, to: file, shelf: shelf)
        let reopened = try DiscoveryArchive.load(file, shelf: shelf)
        precondition(reopened == committed && first == archive.pages)
        precondition(reopened.pages.count == 1 && reopened.pages[0].id == first[0].id)
        precondition(reopened.pages[0].title == "Evening light" && reopened.pages[0].pieces == first[0].pieces)
        print("Passed failed collage replacement, malformed draft, retry and single-copy relaunch")
        try Data([0,3,1]).write(to:file)
        precondition((try? DiscoveryArchive.load(file,shelf:shelf)) == nil)
        let original = try Data(contentsOf:file)
        precondition(original == Data([0,3,1]))
        print("Passed interrupted setup, board undo after reopening, collage transformations, draft isolation and corruption checks")
    }
}
