import Foundation

enum FloodChecks {
    static func run() {
        let drag = ThresholdDrag(origin:CGPoint(x:212,y:140),initial:93,width:390)
        precondition(drag.tolerance(at:drag.origin) == 93)
        precondition(drag.tolerance(at:CGPoint(x:212,y:400)) == 93)
        precondition(drag.tolerance(at:CGPoint(x:-5,y:300)) == 0)
        precondition(drag.tolerance(at:CGPoint(x:440,y:200)) == 255)
        var state: UInt32 = 0x3498217
        func next() -> Int {
            state = state &* 1_664_525 &+ 1_013_904_223
            return Int(state >> 24)
        }
        var tests = 0
        for pattern in 0..<12 {
            let width = 3 + next()%21, height = 3 + next()%17
            var page = InkRaster(width:width,height:height)
            for i in 0..<(width*height) {
                let opacity = pattern % 3 == 0 ? next() : 255
                for channel in 0..<3 {
                    page.bytes[i*4+channel] = UInt8(next()*opacity/255)
                }
                page.bytes[i*4+3] = UInt8(opacity)
            }
            let x = next()%width, y = next()%height
            let color = Pigment(pattern == 1 ? 0xFFFFFF : 0x3157B8)
            guard let map = FloodPreview(source:page,x:x,y:y,color:color) else { preconditionFailure() }
            for level in 0...255 {
                var expected = page
                expected.drop(color,atX:x,y:y,tolerance:level)
                precondition(expected.bytes == map.rendered(tolerance:level).bytes)
                tests += 1
            }
        }
        var same = InkRaster(width:2,height:1)
        same.bytes = [255,255,255,255,105,105,105,255]
        let white = Pigment(0xFFFFFF)
        precondition(FloodPreview(source:same,x:0,y:0,color:white)?.rendered(tolerance:255).bytes == same.bytes)
        precondition(FloodPreview(source:same,x:-1,y:0,color:white) == nil)
        print("Matched \(tests) connected fills to interactive previews at all tolerance levels")
    }
}
