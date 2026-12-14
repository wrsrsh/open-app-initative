import Foundation

extension MoonGrove {
    static func check(_ directory: String?) throws {
        for sample in 0...2 {
            let active = sample == 0 ? 0.0 : 0.86
            let pose = GrovePose(energy:SIMD4<Double>(repeating:active),pitch:SIMD4<Double>(220,164,330,110),
                                 vowel:0.65,beat:active,reduced:sample == 2,clock:0.91,enabled:15)
            var svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"414\" height=\"896\">"
            var count = 0
            let scene = MoonGrove(pose) { points,paint in
                precondition(points.count >= 2 && points.allSatisfy { $0.x.isFinite && $0.y.isFinite })
                precondition(paint.opacity >= 0 && paint.opacity <= 1)
                count += 1
                guard directory != nil else { return }
                func color(_ value: Int) -> String { String(format:"#%06X",value) }
                var brush = color(paint.color)
                let coords = points.map { "\(Int($0.x.rounded())),\(Int($0.y.rounded()))" }.joined(separator:" ")
                if let edge = paint.edge {
                    svg += "<defs><radialGradient id=\"g\(count)\" gradientUnits=\"userSpaceOnUse\" cx=\"\(paint.center.x)\" cy=\"\(paint.center.y)\" r=\"\(paint.radius)\">"
                    svg += "<stop offset=\"0%\" stop-color=\"\(brush)\"/>"
                    svg += "<stop offset=\"100%\" stop-color=\"\(color(edge))\" stop-opacity=\"\(paint.fade ? 0 : 1)\"/></radialGradient></defs>"
                    brush = "url(#g\(count))"
                }
                if paint.line > 0 {
                    svg += "<polyline points=\"\(coords)\" fill=\"none\" stroke=\"\(brush)\" stroke-linecap=\"round\" stroke-width=\"\(paint.line)\" opacity=\"\(paint.opacity)\"/>"
                } else {
                    svg += "<polygon points=\"\(coords)\" fill=\"\(brush)\" opacity=\"\(paint.opacity)\"/>"
                }
            }
            scene.render()
            precondition(count > 350)
            if let directory {
                try (svg+"</svg>").write(toFile:"\(directory)/grove-\(sample).svg",atomically:true,encoding:.utf8)
            }
        }
    }
}
