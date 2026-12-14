import Foundation

enum ColorDiscChecks {
    static func run() throws {
        func close(_ a: Double, _ b: Double, margin: Double = 0.000001) {
            precondition(abs(a - b) < margin, "\(a) vs \(b)")
        }
        var count = 0
        for i in 0...128 {
            for j in 0...128 {
                let s = Double(i) / 128
                let v = Double(j) / 128
                let tone = DiscTone(s, v)
                let p = tone.location
                let r = hypot(p.x, p.y)
                precondition(r <= 1.00000001)
                if i == 0 || i == 128 || j == 0 || j == 128 { close(r, 1) }
                let recovered = DiscTone(at: p)
                close(s, recovered.saturation)
                close(v, recovered.brightness)
                let ink = tone.neutral
                precondition(ink.gray <= ink.alpha)
                for hue in [0.0, 0.125, 0.48, 0.76, 1] {
                    let base = Pigment(hue: hue, saturation: 1, value: 1)
                    let expected = Pigment(hue: hue, saturation: s, value: v)
                    func over(_ channel: Double) -> Double {
                        (Double(ink.gray) + (255 - Double(ink.alpha)) * channel) / 255
                    }
                    close(over(base.red), expected.red, margin: 1.001 / 255)
                    close(over(base.green), expected.green, margin: 1.001 / 255)
                    close(over(base.blue), expected.blue, margin: 1.001 / 255)
                    count += 1
                }
            }
        }
        precondition(DiscTone(at: .zero).snapped == DiscTone(0.5, 0.5))
        precondition(DiscTone(at: CGPoint(x: -3, y: -3)).snapped == DiscTone(0, 1))
        precondition(DiscTone(at: CGPoint(x: 8, y: -8)).snapped == DiscTone(1, 1))
        precondition(DiscTone(at: CGPoint(x: -4, y: 4)).snapped == DiscTone(0, 0))
        precondition(DiscTone(at: CGPoint(x: CGFloat.nan, y: 1)) == DiscTone(0, 0))
        let raster = DiscTone.overlay(side: 101)
        precondition(raster.count == 101 * 101 * 4)
        let center = (50 * 101 + 50) * 4
        precondition(Array(raster[center..<(center + 4)]) == [64, 64, 64, 191])
        precondition(raster.first == 255 && raster.last == 255)
        precondition(DiscTone.overlay(side: -1).isEmpty && DiscTone.overlay(side: 10000).isEmpty)
        var combinations = 0
        for group in HarmonyScheme.allCases {
            for index in -180...540 {
                let start = Double(index) / 360
                let tones = group.hues(start)
                precondition(tones.count == group.angles.count)
                for (n, hue) in tones.enumerated() {
                    precondition(hue >= 0 && hue < 1)
                    let angle = Double(group.angles[n]) / 180 * .pi
                    close(cos((hue - start) * 2 * .pi), cos(angle))
                    close(sin((hue - start) * 2 * .pi), sin(angle))
                    let location = HarmonyScheme.point(hue: hue, saturation: 0.67)
                    let back = HarmonyScheme.values(at: location, keeping: 0.5)
                    close(back.saturation, 0.67)
                    close(cos(2 * .pi * back.hue), cos(2 * .pi * hue))
                    close(sin(2 * .pi * back.hue), sin(2 * .pi * hue))
                    combinations += 1
                }
            }
        }
        let gray = HarmonyScheme.values(at: .zero, keeping: 0.33)
        precondition(gray.saturation == 0 && gray.hue == 0.33)
        let edge = HarmonyScheme.values(at: CGPoint(x: 12, y: 12), keeping: 0)
        close(edge.saturation, 1)
        close(edge.hue, 0.125)
        var colors = SwatchBook()
        colors.lastColorTab = "Harmony"
        colors.harmonyScheme = HarmonyScheme.triadic.rawValue
        let related = HarmonyScheme.triadic.hues(0).map { Pigment(hue: $0, saturation: 1, value: 1) }
        precondition(related.map(\.hex) == ["FF0000", "00FF00", "0000FF"])
        for _ in 0..<2 { related.forEach { colors.keepColor($0) } }
        let saved = try JSONEncoder().encode(colors)
        let fresh = try JSONDecoder().decode(SwatchBook.self, from: saved)
        precondition(fresh == colors && fresh.custom == related)
        precondition(fresh.harmonyScheme == "Triadic" && fresh.lastColorTab == "Harmony")
        print("Verified \(count) picked RGB triples, full-disc reversibility and \(combinations) harmony angles")
    }
}
