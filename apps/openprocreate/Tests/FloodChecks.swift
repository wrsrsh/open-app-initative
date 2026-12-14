import Foundation

enum FloodChecks {
    private static func checkColorEntry() {
        for entry in ["", " ", "#", "##abc", "0x445566", "1234", "1234567", "ＦＦ００ＡＡ", "-11", "a b", "FE01G0"] {
            precondition(Pigment(hex: entry) == nil)
        }
        for value in 0...4095 {
            let short = String(format: "%03X", value)
            let expected = short.map { String(repeating: $0, count: 2) }.joined()
            precondition(Pigment(hex: short)?.hex == expected)
            precondition(Pigment(hex: " #\(short.lowercased())\n")?.hex == expected)
            precondition(Pigment(hex: expected.lowercased())?.hex == expected)
        }
        for value in stride(from: 0, through: 0xFFFFFF, by: 941) {
            let original = Pigment(value)
            precondition(Pigment(hex: "#" + original.hex) == original)
        }
        var colors = SwatchBook()
        let exact = Pigment(0x008375)
        var equivalent = exact
        equivalent.red += 0.00001
        colors.remember(exact)
        colors.remember(equivalent)
        colors.keepColor(exact)
        colors.keepColor(equivalent)
        colors.keepColor(Pigment(0x008376))
        precondition(colors.recent.count == 1 && colors.custom.count == 2)
        colors.removeColor(equivalent)
        precondition(colors.custom.map(\.hex) == ["008376"])
        precondition(colors.color == equivalent)
        print("Verified all shorthand colors, RGB round trips and 8-bit swatch identity")
    }

    private static func checkThresholdBridge() {
        // A one-pixel bridge separates similar tones. At exactly its threshold
        // the fill grows by the right chamber, but never passes the far wall.
        var source = InkRaster(width: 15, height: 9)
        for y in 0..<9 {
            for x in 0..<15 {
                let barrier = y == 0 || y == 8 || x == 0 || x == 14 || (x == 7 && y != 4)
                let rgb: [UInt8] = barrier ? [210, 200, 30, 255]
                    : x == 7 ? [3, 142, 117, 255] : [0, 131, 117, 255]
                let start = (y * 15 + x) * 4
                source.bytes.replaceSubrange(start..<(start + 4), with: rgb)
            }
        }
        let replacement = Pigment(0x008376)
        let preview = FloodPreview(source: source, x: 4, y: 3, color: replacement)!
        for limit in 0...255 {
            var actual = source
            let filled = actual.drop(replacement, atX: 4, y: 3, tolerance: limit)
            precondition(filled == (limit < 11 ? 42 : limit < 210 ? 85 : 135))
            precondition(actual.bytes == preview.rendered(tolerance: limit).bytes)
            precondition(actual.bytes[(4 * 15 + 10) * 4 + 2] == (limit < 11 ? 117 : 118))
        }
        print("Verified near-identical replacements through a one-pixel passage at 256 thresholds")
    }

    static func run() {
        checkColorEntry()
        checkThresholdBridge()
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
