import Foundation

enum TipChecks {
    static func run() throws {
        var tips = SwatchBook()
        tips.width = 0.29
        tips.flow = 0.51
        tips.activate(.eraser)
        tips.use(.liner)
        tips.width = 0.14
        tips.flow = 0.8
        tips.activate(.smudge)
        tips.use(.wash)
        tips.smoothing = 0.61
        tips.activate(.brush)
        precondition(tips.nib == .studio && tips.width == 0.29 && tips.flow == 0.51)
        tips.use(.spray)
        tips.use(.studio)
        precondition(tips.width == 0.29)
        tips.activate(.eraser)
        precondition(tips.nib == .liner && tips.width == 0.14 && tips.flow == 0.8)
        tips.dropTolerance = 23
        let data = try PropertyListEncoder().encode(tips)
        var restored = try PropertyListDecoder().decode(SwatchBook.self,from:data)
        restored.activate(.smudge)
        precondition(restored.nib == .wash && restored.smoothing == 0.61)
        restored.activate(.brush)
        precondition(restored.width == 0.29 && restored.dropTolerance == 23)
        var old = try PropertyListSerialization.propertyList(from:data,format:nil) as! [String:Any]
        for key in ["threshold","activeTip","setups"] { old[key] = nil }
        let legacy = try PropertyListSerialization.data(fromPropertyList:old,format:.binary,options:0)
        let prior = try PropertyListDecoder().decode(SwatchBook.self,from:legacy)
        precondition(prior.dropTolerance == 12)

        var slow = StrokeMotion(), fast = StrokeMotion(), light = StrokeMotion()
        var thin = 1.0, wide = 1.0, soft = 1.0
        for i in 0...30 {
            wide = slow.force(x:Double(i)*0.4,y:20,time:Double(i)/120,pressure:1,tip:.script)
            thin = fast.force(x:Double(i)*13,y:20,time:Double(i)/120,pressure:1,tip:.script)
            soft = light.force(x:Double(i)*0.4,y:20,time:Double(i)/120,pressure:0.33,tip:.script)
        }
        precondition(thin < wide && soft < wide && min(thin,soft) > 0.07)

        var pixels = InkRaster(width:6,height:1)
        pixels.bytes = [90,65,40,255, 95,65,42,255, 93,64,41,255, 160,65,42,255, 90,65,40,255, 90,65,40,255]
        let count = pixels.drop(Pigment(0x5B4128),atX:0,y:0,tolerance:6)
        precondition(count == 3 && pixels.bytes[0] == 91 && pixels.bytes[16] == 90)
        var shelf = StudioShelf.examples
        let a = shelf.works[0].id, b = shelf.works[1].id, c = shelf.works[2].id
        let moved = shelf.move(a,onto:c)
        precondition(moved && shelf.works.map(\.id).prefix(3) == [b,c,a])
        shelf.group([c],into:"Folder")
        precondition(shelf.neighbor(of:a,by:-1) == b)
        let failed = shelf.move(a,onto:c)
        precondition(!failed)
        print("Tool and nib recall, legacy preferences, motion response, similar-color fill and gallery ordering passed")
    }
}