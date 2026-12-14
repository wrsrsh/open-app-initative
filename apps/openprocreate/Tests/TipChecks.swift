import Foundation

enum TipChecks {
    static func run() throws {
        var tools = DrawingTools()
        precondition(tools.eraserToggle == .eraser && tools.previous == .eraser)
        tools.recall(.smudge)
        tools.recall(.sample)
        precondition(tools.current == .smudge && tools.previous == .brush)
        tools.recall(tools.eraserToggle)
        precondition(tools.current == .eraser && tools.previous == .smudge)
        tools.recall(tools.eraserToggle)
        precondition(tools.current == .smudge)
        tools.recall(.select)
        tools.recall(.transform)
        tools.recall(.smudge)
        precondition(tools.previous == .eraser)

        var minimalWeight = 0.0
        for step in 0...150 {
            let force = Double(step)/100
            let weight = PencilTip.pressure(force:force,maximum:1)
            precondition(weight >= minimalWeight && weight <= 1)
            minimalWeight = weight
            let upright = PencilTip.width(weight,altitude:.pi/2,tip:.pencil)
            let side = PencilTip.width(weight,altitude:0.2,tip:.pencil)
            precondition(upright == weight && side > upright)
            precondition(PencilTip.width(weight,altitude:0.2,tip:.liner) == weight)
        }
        precondition(PencilTip.pressure(force:0,maximum:0) == 1)
        precondition(PencilTip.pressure(force:.nan,maximum:3) == 1)
        let saved = InkStroke(nib:.pencil,color:Pigment(0xfefefe),diameter:8,flow:0.66,
                              erase:false,points:[InkPoint(x:1,y:10),InkPoint(x:35,y:26)])
        let predicted = saved.preview(with:[InkPoint(x:55,y:14),InkPoint(x:61,y:16)],smoothing:0.3)
        precondition(predicted.points.count == 4 && saved.points.count == 2)
        precondition(saved.preview(with:[],smoothing:0.3) == saved)
        precondition(predicted.seed == saved.seed && saved.points.last?.x == 35)
        print("Pencil pressure, graphite tilt, transient predictions and last-tool recall passed")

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