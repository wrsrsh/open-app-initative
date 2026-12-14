import Foundation

extension MoonGrove {
    static func checkSeating() {
        var states = 0
        for (w,h) in [(320.0,568.0),(375,667),(375,812),(393,852),(414,896),
                      (430,932),(440,956),(768,1024),(834,1194)] {
            let screen = CGSize(width:w,height:h)
            let heights: [Double?] = [nil, h-174, h-203, h-239, h-266]
            for top in heights {
                let cast = GroveSeating(size:screen,controlsTop:top)
                for singer in Singer.allCases {
                    let pad = cast.pad(singer)
                    precondition(pad.width >= 44 && pad.height >= 44)
                    precondition(pad.minX >= 0 && pad.maxX <= w)
                    precondition(pad.minY >= 44 && pad.maxY <= (top ?? h))
                    for peer in Singer.allCases where peer != singer {
                        precondition(!pad.intersects(cast.pad(peer)),
                                     "\(w) × \(h) \(singer) overlaps \(peer) with controls at \(top ?? h)")
                    }
                    let location = cast.spot(singer)
                    precondition(abs(pad.midX - (cast.offset.x + location.x * cast.scale)) < 0.001)
                    precondition(abs(pad.midY - (cast.offset.y + location.y * cast.scale)) < 0.001)
                    if top == nil {
                        let original = GroveSpot.location(singer)
                        precondition(original.x == location.x && original.y == location.y)
                    }
                    states += 1
                }
            }
        }
        let se = GroveSeating(size:CGSize(width:375,height:667))
        let pip = se.pad(.pip)
        precondition(abs(pip.midX - 113.8025) < 0.001)
        precondition(abs(pip.midY - 562.04) < 0.01)
        print("Checked \(states) voice pads and positions with open and closed controls.")
    }

    static func check(_ directory: String?) throws {
        checkSeating()
        for singer in Singer.allCases {
            let spot = GroveSpot.location(singer)
            for other in Singer.allCases where other != singer {
                let next = GroveSpot.location(other)
                precondition(abs(spot.x-next.x) > next.radius || abs(spot.y-next.y) > next.radius)
            }
        }
        for sample in 0...3 {
            let active = sample == 0 || sample == 3 ? 0.0 : 0.86
            let pose = GrovePose(energy:SIMD4<Double>(repeating:active),pitch:SIMD4<Double>(220,164,330,110),
                                 vowel:0.65,beat:active,reduced:sample == 2,clock:0.91,enabled:15,prologue:sample == 3)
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
            if sample == 2 || sample == 3 {
                func geometry(_ pose: GrovePose) -> [CGPoint] {
                    var vertices: [CGPoint] = []
                    MoonGrove(pose) { points,_ in vertices.append(contentsOf:points) }.render()
                    return vertices
                }
                var later = pose
                later.clock += 8.1
                precondition(geometry(pose) == geometry(later))
            }
            if let directory {
                try (svg+"</svg>").write(toFile:"\(directory)/grove-\(sample).svg",atomically:true,encoding:.utf8)
            }
        }
    }
}
