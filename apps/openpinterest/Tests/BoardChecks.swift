import Foundation

enum BoardChecks {
    static func run() throws {
        var rack = IdeaBoards()
        let a = try rack.create("  Retreats ",secret:true,initial:["garden","sky","garden"])
        let b = try rack.create("Summer",secret:false)
        precondition((try? rack.create("retreats",secret:false)) == nil)
        precondition((try? rack.create("  ",secret:true)) == nil)
        precondition(rack.board(a)?.items.count == 2 && rack.savedIDs == ["garden","sky"])
        var section = UUID()
        try rack.update(a) { section = try $0.addSection("Hidden corners") }
        try rack.place("garden",in:a,section:section)
        try rack.place("garden",in:a,section:section)
        precondition(rack.board(a)?.items.count == 2)
        precondition(rack.board(a)?.placement("garden")?.section == section)
        let before = rack
        do {
            try rack.place("garden",in:b,section:section,movingFrom:a)
            preconditionFailure("Invalid target modified the original board")
        } catch LibraryProblem.invalidPlacement {}
        precondition(rack == before)
        try rack.place("garden",in:b,movingFrom:a)
        precondition(rack.board(b)?.first == "garden" && rack.board(a)?.placement("garden") == nil)
        rack = before
        precondition(rack.board(a)?.placement("garden")?.section == section && rack.board(b)?.items.isEmpty == true)
        try rack.update(a) { $0.removeSection(section); $0.cover = "sky" }
        precondition(rack.board(a)?.first == "sky" && rack.board(a)?.placement("garden")?.section == nil)
        try rack.edit(a,title:"Courtyards",note:"Ivory and sage",secret:false)
        precondition(rack.board(a)?.secret == false)
        try rack.place("garden",in:b)
        rack.delete(a)
        precondition(rack.savedIDs == ["garden"] && rack.containing("garden").count == 1)
        let data = try PropertyListEncoder().encode(rack)
        let stored = try PropertyListDecoder().decode(IdeaBoards.self,from:data)
        precondition(stored == rack && stored.valid(allowed:["garden"]))
        precondition(!stored.valid(allowed:["sky"]))
        print("Passed board creation, validation, section moves, duplicate saves, undo, privacy and removal checks")
    }
}
