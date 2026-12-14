import Foundation

@main struct DiscoveryChecks {
    static func main() throws {
        PosterChecks.run()
        var setup = DiscoverySetup()
        setup.next()
        precondition(setup.step == .address && !setup.canContinue)
        for candidate in ["", "name", ".ame@example.com", "r@example.net", "name@real.com", "foo..bar@example.net"] {
            setup.address = candidate
            setup.next()
            precondition(setup.step == .address && setup.draft.address.isEmpty)
        }
        setup.address = "ada@example.net"; setup.next()
        setup.handle = "Ada Moss"; setup.next()
        setup.age = "nine"
        precondition(!setup.canContinue)
        setup.age = "24"; setup.next(); setup.next(); setup.next()
        precondition(setup.step == .topics && !setup.canContinue)
        for topic in ["Sky","Botanical","Art","Gardens","Hikes"] { setup.toggle(topic) }
        precondition(setup.canContinue)
        setup.toggle("Sky"); precondition(!setup.canContinue)
        setup.toggle("Sky"); setup.next()
        precondition(setup.step == .arranging)
        setup.next(); setup.next()
        precondition(setup.step == .home && setup.step.back == .home)
        let sample = try IdeaShelf([
            pin("1","A copper bowl","Ceramics","Red",0xFF1021),
            pin("2","Café by the lake","Hikes","Blue",0x16D7FA),
            pin("3","Sunset","Sky","Red",0xC2173E)
        ])
        precondition(sample.recommended(["Sky","Hikes"]).map(\.id) == ["2","3","1"])
        precondition(sample.results(IdeaQuery(text:"cafe blue")).map(\.id) == ["2"])
        precondition(sample.results(IdeaQuery(text:"cafe",hue:"Red")).isEmpty)
        precondition(sample.results(IdeaQuery(hue:"Red",savedOnly:true),saved:["3"]).map(\.id) == ["3"])
        precondition(sample.results(IdeaQuery(nearby:0xFF1411)).first?.id == "1")
        precondition(sample.results(IdeaQuery(nearby:0xFF1411,origin:"1")).first?.id == "3")
        precondition(sample.related(to:sample.ideas[0]).first?.id == "3")
        precondition((try? IdeaShelf([sample.ideas[0],sample.ideas[0]])) == nil)
        let card = sample.ideas[0]
        for proposal: CGFloat in [-10, 0, 5.5, 11.999, 12, .infinity, -.infinity, .nan] {
            precondition(card.detailSize(in: proposal) == .zero)
        }
        for proposal: CGFloat in [12.01, 320, 393, 670, 900, .greatestFiniteMagnitude] {
            let size = card.detailSize(in: proposal)
            precondition(size.width == min(proposal, 670) - 12)
            precondition(size.height.isFinite && size.height > 0)
            precondition(abs(size.width / size.height - CGFloat(card.aspect)) < 1e-9)
        }
        PaletteChecks.run()
        try BoardChecks.run()
        try ArchiveChecks.run(sample)
        print("Passed setup, invalid input, topic gating, search, filters, color ranking and relation checks")
        if CommandLine.arguments.count > 1 {
            let data = URL(fileURLWithPath:CommandLine.arguments[1])
            let shelf = try IdeaShelf.load(data)
            try BoardTransferChecks.run(shelf)
            try StarterChecks.run(shelf)
            var roses = IdeaQuery(text:"rose",hue:"Black")
            precondition(shelf.results(roses).isEmpty)
            roses.hue = nil
            precondition(shelf.results(roses).contains { $0.id == "pin-f18" })
            let folder = data.deletingLastPathComponent()
            for idea in shelf.ideas {
                let file = folder.appendingPathComponent(idea.asset)
                let bytes = try Data(contentsOf:file,options:[.mappedIfSafe])
                precondition(bytes.count > 5000 && bytes.starts(with:[0xff,0xd8]))
            }
            print("Validated \(shelf.ideas.count) images and \(shelf.topics.count) topics")
        }
    }

    static func pin(_ key:String,_ title:String,_ topic:String,_ hue:String,_ rgb:Int) -> PhotoIdea {
        PhotoIdea(id:key,asset:"\(key).jpg",width:420,height:660,title:title,caption:"Test subject",
                  category:topic,tags:["Subject","Fixture"],colors:[hue],samples:Array(repeating:rgb,count:9),
                  curator:"Sam",credit:"Example",license:"Sample",source:"",original:title)
    }
}
