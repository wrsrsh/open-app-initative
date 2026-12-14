import Foundation

@main
struct MuseChecks {
    static func main() throws {
        try CopyChecks.run()
        try CameraChecks.run()
        try DocumentChecks.run()
        try AudioChecks.run()
        try LocationChecks.run()
        try QuickDraftChecks.run()
        FinchChecks.run()
        var work = MuseWorkspace.fieldNotes
        precondition(work.valid && work.inbox == work.outbox && work.inbox.count == 3)
        let root = work.root
        let nested = work.store(MuseCard(.board,"Observations"))
        let child = work.store(MuseCard(.board,"First day"))
        let link = work.store(MuseCard(.text,"Test",text:"Measure blue wings"))
        precondition(work.place(nested,on:root) != nil)
        precondition(work.place(child,on:nested) != nil)
        precondition(work.place(nested,on:child) == nil && work.place(child,on:child) == nil)
        precondition(work.path(to:child) == [root,nested,child])
        let first = work.place(link,on:nested)!
        let second = work.place(link,on:nested)!
        work.boards[nested]?.connect(first,second)
        precondition(work.boards[nested]?.connections.count == 1)
        work.cards[link]?.text = "Blue feathers in all seasons"
        precondition(work.search("FeAThers").first?.id == link)
        work.detach(first,from:nested,toInbox:false)
        precondition(work.boards[nested]?.connections.isEmpty == true && work.cards[link] != nil)
        work.detach(second,from:nested,toInbox:true)
        precondition(work.inbox.contains(link) && work.valid)
        let placed = work.place(link,on:child,fromInbox:true)!
        precondition(!work.inbox.contains(link))
        work.boards[child]?.adjust(placed,frame:CGRect(x:27,y:17,width:20,height:90))
        precondition(work.boards[child]?.placements.first?.frame.width == 92)
        let ink = BoardInk(color:"mint",width:5,points:[.zero,CGPoint(x:300,y:200)])
        precondition(ink.near(CGPoint(x:150,y:101),radius:4) && !ink.near(CGPoint(x:150,y:130),radius:5))
        var history = MuseHistory(work)
        history.navigate(to:child)
        precondition(history.workspace.lastBoard == child && !history.canUndo)
        history.edit { $0.boards[child]?.ink.append(ink) }
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:temp) }
        let queue = MuseShareQueue(folder:temp.appendingPathComponent("Incoming"))
        let archive = MuseArchive(folder:temp.appendingPathComponent("Local"))
        let delivery = MuseDelivery(kind:.file,name:"Field data",bytes:Data([10,1,78]))
        try queue.enqueue(delivery)
        try archive.importQueued(queue,history:&history)
        let empty = try queue.pending()
        precondition(empty.isEmpty)
        let restored = try archive.load()
        let asset = try Data(contentsOf:archive.file(for:delivery.id))
        precondition(restored == history.workspace && asset == delivery.bytes)
        history.undo()
        precondition(history.workspace.cards[delivery.id] != nil && history.workspace.boards[child]?.ink.isEmpty == true)
        history.redo()
        precondition(history.workspace.boards[child]?.ink.count == 1)
        try queue.enqueue(delivery)
        try archive.importQueued(queue,history:&history)
        precondition(history.workspace.outbox.filter { $0 == delivery.id }.count == 1)
        print("Muse checks passed: hierarchy, cycles, linked content, connectors, undo, text search, share deduplication, durable reload")
    }
}
