import Foundation

/// Native RGBA surfaces for the numerals and weather sculptures. A small height
/// buffer is shared by all materials, so changing a skin preserves the silhouette.
struct SkyBitmap: Sendable {
    let width: Int
    let height: Int
    var rgba: [UInt8]

    init(_ width: Int, _ height: Int) {
        self.width = width
        self.height = height
        rgba = [UInt8](repeating:0,count:4*width*height)
    }

    mutating func put(_ index: Int,_ color: SIMD3<Double>) {
        let i = index*4
        rgba[i] = UInt8(clamping:Int(color.x))
        rgba[i+1] = UInt8(clamping:Int(color.y))
        rgba[i+2] = UInt8(clamping:Int(color.z))
        rgba[i+3] = 255
    }
}

private typealias RGB = SIMD3<Double>

@inline(__always) private func tint(_ hex: Int) -> RGB {
    RGB(Double((hex >> 16) & 255),Double((hex >> 8) & 255),Double(hex & 255))
}

private extension WeatherSkin {
    func coat(x: Double,y: Double,nx: Double,ny: Double,nz: Double,light: Double,
              shadow: Double,glint: Double,cloud: Bool) -> RGB {
        let spec = min(1,max(0,0.66*nx-0.54*ny+0.52*nz))
        let shine = pow(spec,23)*0.63+pow(spec,77)*0.34
        let rim = pow(1-nz,3)*0.37
        let shade = max(0.14,light*shadow)
        let white = RGB(repeating:255)
        switch self {
        case .graphite:
            let grain = (glint-0.5)*3.8
            let reflected = max(0,(nx-0.17)*0.56-ny*0.44)
            let metallic = shine*(cloud ? 0.16 : 0.54)+rim*0.27+reflected*0.035
            return tint(0x48464A)*shade + white*(metallic*shadow) + RGB(repeating:grain)
        case .amber:
            return tint(0x1C1410)*shade + tint(0xFFB454)*(shine*0.58+rim*0.33)
        case .opal:
            let hue = 0.5+0.5*sin(x*0.028+y*0.019+nz*2)
            return (tint(0x9FE2FB)*(1-hue)+tint(0xFFD7FE)*hue)*(0.64+shade*0.48)+white*(shine+rim)
        case .chroma:
            let u = 3.1+ny*2.1+nx*2.5+y*0.012-x*0.009
            let c = RGB(137+125*cos(u),121+123*cos(u+2.1),142+129*cos(u+4.2))
            return c*((0.12+1.22*abs(nx)-0.47*ny)*shadow)+white*shine*0.73
        case .dice:
            let dot = hypot((x+9).truncatingRemainder(dividingBy:30)-15,(y+4).truncatingRemainder(dividingBy:33)-16.5)
            let c = dot < 4.7 ? tint(0x16162B) : tint(0xEEEDF0)
            return c*(0.57+0.55*shade)+white*shine*0.3
        case .play:
            let base = cloud ? tint(0x1385CB) : tint(0x50C7DB)
            return base*(0.86+shade*0.22)
        case .brass:
            let radiance = 0.5+0.5*sin(nx*4.3-ny*2.6+0.5)
            return tint(0xFAC354)*((0.27+0.44*radiance+0.57*shade)*shadow)+tint(0xFFFEDE)*(shine+rim)
        case .cedar:
            return tint(0x476F45)*(shade+0.21)+tint(0xF9D294)*(shine*0.87+max(0,-ny)*0.44+rim)
        case .porcelain:
            return tint(0xF5F1E8)*(shade*0.76+0.35)+white*shine
        case .aurora:
            let u = x*0.021+y*0.012+ny*1.1
            let c = RGB(158+97*cos(u),148+105*cos(u+2.1),177+83*cos(u+4.2))
            return c*(0.45+0.81*shade)+white*shine*0.53
        case .wire:
            let edge = x+y*0.38-ny*13
            let seam = y-nx*19
            let grid = abs(edge.truncatingRemainder(dividingBy:18)) < 1.5 || abs(seam.truncatingRemainder(dividingBy:22)) < 1.5
            return grid || nz < 0.28 ? white*(0.4+0.64*shade) : tint(0x0A0D15)
        }
    }
}

private struct Tube {
    let a: CGPoint
    let b: CGPoint
}

private struct NumberPath {
    private(set) var lines: [Tube] = []
    private var last = CGPoint.zero

    private mutating func move(_ x: Double,_ y: Double) {
        last = CGPoint(x:x,y:y)
    }
    private mutating func to(_ x: Double,_ y: Double) {
        let next = CGPoint(x:x,y:y)
        if next != last { lines.append(Tube(a:last,b:next)) }
        last = next
    }
    private mutating func bend(_ x: Double, _ y: Double, radius: Double = 35, from: Double, to end: Double) {
        let steps = max(4,Int(abs(end-from)/8))
        for n in 0...steps {
            let angle = (from+(end-from)*Double(n)/Double(steps)) * .pi/180
            to(x+cos(angle)*radius,y+sin(angle)*radius)
        }
    }
    private mutating func oval(_ y1: Double, _ y2: Double) {
        move(17,y1)
        bend(52,y1,from:180,to:360)
        to(87,y2)
        bend(52,y2,from:0,to:180)
        to(17,y1)
    }

    init(_ symbol: Character) {
        switch symbol {
        case "0": oval(52,272)
        case "1": move(28,49); to(61,19); to(61,307)
        case "2":
            move(17,52); bend(52,52,from:180,to:360); to(87,127)
            bend(52,127,from:0,to:90); bend(52,197,from:270,to:180)
            to(17,307); to(87,307)
        case "3":
            move(17,52); bend(52,52,from:180,to:360); to(87,127)
            bend(52,127,from:0,to:90); to(44,162); to(52,162)
            bend(52,197,from:270,to:360); to(87,272); bend(52,272,from:0,to:180)
        case "4":
            move(87,307); to(87,17); to(17,227); to(96,227)
        case "5":
            move(87,17); to(17,17); to(17,156); bend(52,156,from:180,to:360)
            to(87,272); bend(52,272,from:0,to:180); to(17,245)
        case "6":
            oval(197,272); move(17,197); to(17,52); bend(52,52,from:180,to:360); to(87,79)
        case "7": move(17,17); to(87,17); to(34,307)
        case "8": oval(52,127); oval(197,272)
        case "9":
            oval(52,127); move(87,127); to(87,272); bend(52,272,from:0,to:180); to(17,245)
        default: move(17,162); to(87,162)
        }
    }
}

enum WeatherSculpture {
    static func numeral(_ symbol: Character, skin: WeatherSkin, density: Int = 2,
                        alternate: Bool = false) -> SkyBitmap {
        if skin == .chroma && symbol == "1" { return foldedOne(alternate:alternate,density:density) }
        if skin == .play && "12359".contains(symbol) { return paperDigit(symbol,density:density) }
        let w = 129*density, h = 341*density
        let count = w*h
        let scale = Double(density), radius = skin == .play ? 16.8 : 13.4
        var image = SkyBitmap(w,h)
        var distance = [Float](repeating:Float(radius*radius+1),count:count)
        var normalX = [Float](repeating:0,count:count), normalY = normalX
        let mask = NumberPath(symbol)
        for segment in mask.lines {
            let x1 = segment.a.x+15, y1 = segment.a.y+3
            let x2 = segment.b.x+15, y2 = segment.b.y+3
            let dx = x2-x1, dy = y2-y1
            let divisor = max(1e-10,dx*dx+dy*dy)
            let lowerX = max(0,Int((min(x1,x2)-radius)*scale))
            let upperX = min(w,Int((max(x1,x2)+radius)*scale)+1)
            let lowerY = max(0,Int((min(y1,y2)-radius)*scale))
            let upperY = min(h,Int((max(y1,y2)+radius)*scale)+1)
            for y in lowerY..<upperY {
                for x in lowerX..<upperX {
                    let qx = Double(x)/scale-x1, qy = Double(y)/scale-y1
                    let t = min(1,max(0,(qx*dx+qy*dy)/divisor))
                    let nx = qx-t*dx, ny = qy-t*dy
                    let d = nx*nx+ny*ny
                    let i = y*w+x
                    if d <= radius*radius && Float(d) < distance[i] {
                        distance[i] = Float(d)
                        normalX[i] = Float(nx/radius)
                        normalY[i] = Float(ny/radius)
                    }
                }
            }
        }
        let squared = Float(radius*radius)
        let thickness = (skin == .play ? 2 : 11)*density
        for y in 0..<h {
            for x in 0..<w {
                let i = y*w+x
                var hit = i
                var side = 0
                if distance[i] > squared {
                    for offset in 1...thickness {
                        let row = y-Int(Double(offset)*0.92)
                        if x+offset >= w || row < 0 { break }
                        let candidate = row*w+x+offset
                        if distance[candidate] <= squared { hit = candidate; side = offset; break }
                    }
                }
                if distance[hit] > squared { continue }
                let u = Double(x)/scale-15, v = Double(y)/scale-3
                var nx = Double(normalX[hit]), ny = Double(normalY[hit])
                if skin != .play {
                    nx = nx*0.42+nx*nx*nx*0.58
                    ny = ny*0.42+ny*ny*ny*0.58
                }
                let nz = sqrt(max(0,1-nx*nx-ny*ny))
                let light = min(1,max(0.04,0.13+0.46*nz+0.39*nx-0.36*ny))
                let shadow = side == 0 ? 1 : 0.25+0.35*(1-Double(side)/Double(thickness))
                let grain = Double((i &* 12983) & 255)/255
                var rgb = skin.coat(x:u,y:v,nx:nx,ny:ny,nz:nz,light:light,shadow:shadow,glint:grain,cloud:false)
                if skin == .play { rgb = playType(symbol,x:u,y:v)*shadow }
                image.put(i,rgb)
            }
        }
        return image
    }

    private static func playType(_ symbol: Character,x: Double,y: Double) -> RGB {
        let bright = tint(0x54CDE0), orange = tint(0xFFAE0C), coral = tint(0xFF416B)
        let lavender = tint(0xBF8DFB), marine = tint(0x117BCC)
        var color: RGB
        if symbol == "1" {
            color = y < 51 ? marine : y < 271 ? bright : orange
        } else {
            color = x > 52 ? lavender : bright
            if y < 112 { color = x > 52 ? tint(0xFB8494) : coral }
            if y >= 112 && y < 154 { color = x > 52 ? marine : bright }
            if y > 267 { color = orange }
            if symbol == "2" && y > 169 && y < 265 && x > 27 { color = marine }
            if symbol == "9" { color = y < 50 ? orange : x < 54 ? tint(0xF95E70) : lavender }
            let eyeX = symbol == "9" ? 87.0 : symbol == "0" ? 87 : 17
            let eyeY = symbol == "9" ? 272.0 : 52
            let eye = hypot(x-eyeX,y-eyeY)
            if eye < 16 { color = tint(0xFFF8F4) }
            if hypot(x-eyeX+5,y-eyeY-2) < 7 { color = tint(0x1B1420) }
        }
        return color
    }

    /// A depth pass resolves the interlocking cloud lobes before lighting.
    static func cloud(_ condition: Sky, day: Bool, skin: WeatherSkin, density: Int = 2) -> SkyBitmap {
        let width = 392*density, height = 238*density
        let scale = Double(density)
        var image = SkyBitmap(width,height)
        var depth = [Float](repeating:-10_000,count:width*height)
        var sphereIndex = [UInt8](repeating:0,count:width*height)
        var spheres: [(Double,Double,Double,Double)] = []
        let sun = condition.hasSun
        if sun { spheres.append((188,96,4,92)) }
        if condition.hasCloud {
            let offset: Double = condition == .fair ? 46 : condition == .partly ? 25 : 0
            let lift: Double = condition == .mostly ? 20 : condition == .drizzle ? 6 : 0
            let puffs: [(Double,Double,Double,Double)] = [
                (235,86,0,78),(130,101,6,62),(74,113,24,42),(240,147,28,75),
                (148,147,29,71),(290,132,51,50),(100,165,43,47),(186,167,73,56),
                (131,167,79,42),(257,173,78,43),(305,174,82,36),(337,177,94,24),
                (63,170,70,19),(212,154,101,36),(153,157,101,32),(84,182,81,19)
            ]
            for (i,puff) in puffs.enumerated() {
                if condition == .fair && skin == .play {
                    if i == 0 {
                        spheres += [(84,135,75,32),(52,155,89,20),(102,154,90,27),
                                    (283,130,79,24),(311,145,90,32),(349,156,103,16)]
                    }
                    continue
                }
                if condition == .fair && i < 6 { continue }
                if condition == .partly && i == 0 { continue }
                if condition == .mostly && [1,3].contains(i) { continue }
                let y = min(221,puff.1+offset+lift*0.38)
                let r = max(12,puff.3-offset*0.34-(sun && i == 0 ? 23 : sun && i == 4 ? 21 : 0))
                spheres.append((puff.0,y,puff.2+(sun ? 68 : 0),r))
            }
        }
        for (n,sphere) in spheres.enumerated() {
            let (cx,cy,z,r) = sphere
            let x0 = max(0,Int((cx-r)*scale)),x1 = min(width,Int((cx+r)*scale)+1)
            let y0 = max(0,Int((cy-r)*scale)),y1 = min(height,Int((cy+r)*scale)+1)
            for y in y0..<y1 {
                for x in x0..<x1 {
                    let dx = Double(x)/scale-cx, dy = Double(y)/scale-cy
                    let q = r*r-dx*dx-dy*dy
                    guard q >= 0 else { continue }
                    let i = y*width+x, value = Float(z+sqrt(q))
                    if value > depth[i] { depth[i] = value; sphereIndex[i] = UInt8(n) }
                }
            }
        }
        for y in 0..<height {
            for x in 0..<width {
                let i = y*width+x
                if depth[i] < -9999 { continue }
                let u = Double(x)/scale, v = Double(y)/scale
                let n = Int(sphereIndex[i]), z = Double(depth[i])
                let orb = spheres[n]
                let nx = (u-orb.0)/orb.3, ny = (v-orb.1)/orb.3, nz = (z-orb.2)/orb.3
                let light = max(0.04,0.18+0.48*nx-0.59*ny+0.48*nz)
                var shadow = 1.0
                for step in [4,11,22,40,63] {
                    let sx = x+step*density, sy = y-step*density
                    if sx >= width || sy < 0 { break }
                    let sample = sy*width+sx
                    if sphereIndex[i] != sphereIndex[sample] && Double(depth[sample]) > z+Double(step)*0.86 {
                        shadow *= 0.83
                    }
                }
                let grain = Double((i &* 3907) & 255)/255
                var rgb = skin.coat(x:u,y:v,nx:nx,ny:ny,nz:nz,light:light,shadow:shadow,glint:grain,cloud:true)
                if n == 0 && sun {
                    if day {
                        if skin == .play && (condition == .fair || condition == .sunny) {
                            rgb = smilingSun(u,v)
                        } else if skin == .play {
                            rgb = v < (condition.hasCloud ? 68 : 94) ? tint(0xFFFEFE) : tint(0xFFAD00)
                        }
                        else {
                            let warm = skin == .amber ? tint(0xFFFFFF) : tint(0xFF2448)
                            rgb = warm*(0.76+0.34*light)
                        }
                    } else {
                        let crescent = hypot(u-222,v-82) > 94
                        rgb = (crescent ? tint(0xFFF9E6) : tint(0x292637))*(0.72+light*0.33)
                    }
                } else if skin == .play && condition.hasRain {
                    rgb = tint(0x63D9E1)*(0.81+light*0.19)
                }
                image.put(i,rgb)
            }
        }
        return image
    }
}

/// A folded sheet has a different silhouette from the rounded glyphs. Small
/// triangles carry the color at each vertex, like light on a prismatic edge.
private extension WeatherSculpture {
    static func foldedOne(alternate: Bool, density: Int) -> SkyBitmap {
        typealias Vertex = (x: Double, y: Double, color: Int)
        let width = 129 * density, height = 341 * density
        let scale = Double(density)
        var image = SkyBitmap(width, height)

        func triangle(_ a: Vertex, _ b: Vertex, _ c: Vertex) {
            let d = (b.y-c.y)*(a.x-c.x) + (c.x-b.x)*(a.y-c.y)
            guard abs(d) > 0.001 else { return }
            let left = max(0, Int(min(a.x,b.x,c.x)*scale))
            let right = min(width, Int(max(a.x,b.x,c.x)*scale)+1)
            let top = max(0, Int(min(a.y,b.y,c.y)*scale))
            let bottom = min(height, Int(max(a.y,b.y,c.y)*scale)+1)
            let p = tint(a.color), q = tint(b.color), r = tint(c.color)
            for y in top..<bottom {
                let py = (Double(y)+0.5)/scale-c.y
                for x in left..<right {
                    let px = (Double(x)+0.5)/scale-c.x
                    let u = ((b.y-c.y)*px + (c.x-b.x)*py)/d
                    let v = ((c.y-a.y)*px + (a.x-c.x)*py)/d
                    let w = 1-u-v
                    if min(u,v,w) >= -0.0001 { image.put(y*width+x,p*u+q*v+r*w) }
                }
            }
        }
        func panel(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ d: Vertex) {
            triangle(a,b,c)
            triangle(c,d,a)
        }

        // Fold the top edge toward the viewer, then shade the continuous
        // face with two separate bands of reflected light.
        if !alternate {
            panel((10,51,0x0B4884),(30,19,0x39AEC7),(53,17,0xFFBD54),(24,55,0x031249))
            triangle((13,51,0x10133C),(21,55,0x0A52EC),(27,58,0x040517))
            triangle((30,20,0x4ABDD8),(54,17,0x07102E),(25,53,0x00105C))
        }
        let left = alternate ? 58.0 : 47.0
        let right = alternate ? 92.0 : 85.0
        func amount(_ value: Double) -> Double { max(0,min(1,value)) }
        func mix(_ a: Int, _ b: Int, weight: Double) -> RGB {
            let v = amount(weight)
            return tint(a) * (1-v) + tint(b) * v
        }
        for y in 0..<height {
            let v = (Double(y)+0.5)/scale
            let illuminant = amount((v-176)/133)
            let cool = mix(0x69DFC9,0x095AF0,weight:(v-9)/59)
            let reflection = mix(0xEA4817,0xFFCF4A,weight:(v-286)/40)
            let upper = exp(-pow(max(0,v-7)/88,2))
            let lower = pow(illuminant,2.4)
            for x in Int((left-2)*scale)..<min(width,Int((right+1)*scale)) {
                let u = ((Double(x)+0.5)/scale - left) / (right-left)
                guard u >= 0 && u <= 1, v >= 21-18*u, v <= 336-22*u else { continue }
                let angle = alternate ? 1-u : u
                let falloff = 0.11+0.89*pow(1-angle,1.63)
                let blue = cool * (upper * (0.29 + falloff * 0.76))
                let tinting = reflection * (lower * (0.07 + falloff * 0.88))
                let edge = 0.18+0.67*pow(1-angle,7)
                var sample = tint(0x010108) + blue + tinting
                sample += tint(0x0B20E1) * (edge * exp(-pow((v-97)/84,2)))
                if u < 0.026 || u > 0.982 {
                    let rim = mix(0x1456EA,0xFD832A,weight:(v-153)/149)
                    sample += rim * (u < 0.026 ? 0.49 : 0.21)
                }
                image.put(y*width+x,sample)
            }
        }
        if alternate {
            // A second fold catches the red edge of the adjacent panel.
            triangle((33,18,0xFC7B28),(76,19,0x48C9CF),(44,85,0x0D5ADB))
            triangle((35,22,0xFDAC2B),(72,20,0x4BC8D3),(39,52,0x79D49C))
            triangle((31,23,0xD3612B),(34,27,0x11153F),(21,290,0x37111A))
            panel((77,290,0x0F1457),(119,239,0x171224),(126,241,0xF8CE74),(89,302,0x1B3C8B))
            triangle((58,336,0x72C8D2),(77,290,0xF54619),(92,314,0xF8B624))
        } else {
            panel((46,22,0x60231D),(47,21,0x506642),(47,334,0xFF8A1E),(45,331,0x0E3572))
            triangle((47,336,0xFFDF45),(85,314,0x07071E),(56,326,0x261724))
        }
        return image
    }
}

private extension WeatherSculpture {
    /// Opaque, cut-paper color blocks share a half-circle module. The colored
    /// seams and inset eyes remain legible when the number is reduced to a card.
    static func paperDigit(_ digit: Character, density: Int) -> SkyBitmap {
        let width = 129*density, height = 341*density
        var result = SkyBitmap(width,height)
        let cyan = 0x57CDE2, blue = 0x1074C8, violet = 0xB88AF9
        let red = 0xFE3B68, pink = 0xFC8096, gold = 0xFFAB03
        let side = 56.0
        for row in 0..<height {
            let y = (Double(row)+0.5)/Double(density)-8
            if y < 0 || y >= 324 { continue }
            for column in 0..<width {
                let x = (Double(column)+0.5)/Double(density)-8
                if x < 0 || x >= 2*side { continue }
                var paint: Int?
                var eye: (Double,Double)?
                switch digit {
                case "1":
                    if y < 54 {
                        if x < 88 && hypot(x-88,y-55) <= 55 { paint = blue }
                    } else if x >= 35 && x < 95 {
                        paint = y < 268 ? cyan : gold
                    }
                case "2":
                    if y <= 56 && hypot(x-56,y-56) <= 56 { paint = x < 56 ? red : pink }
                    if y > 56 && x >= 56 && hypot(x-56,y-56) <= 56 { paint = pink }
                    if x < 56 && y >= 112 && (y >= 168 || hypot(x-56,y-168) <= 56) { paint = cyan }
                    if y >= 212 && x >= 56 && hypot(x-112,y-268) <= 56 { paint = blue }
                    if y >= 268 { paint = gold }
                    if x < 56 && y > 56 && hypot(x-28,y-83.5) <= 28 { paint = red }
                    eye = (28,83)
                case "3":
                    if x < 56 && y < 56 { paint = red }
                    if x >= 56 && y <= 56 && hypot(x-56,y-56) <= 56 { paint = pink }
                    if x >= 56 && y > 56 && y < 106 { paint = blue }
                    if x >= 56 && y >= 106 && y < 162 && hypot(x-56,y-106) <= 56 { paint = cyan }
                    if x >= 56 && y >= 162 && y < 218 && hypot(x-56,y-218) <= 56 { paint = violet }
                    if x >= 56 && y >= 218 && y < 268 { paint = blue }
                    if y >= 268 && (x < 56 || hypot(x-56,y-268) <= 56) { paint = gold }
                    if x < 56 && y >= 106 && y < 218 && hypot(x-56,y-162) <= 56 { paint = pink }
                    eye = (28,28)
                case "5":
                    if y < 56 { paint = gold }
                    if x < 56 && y >= 56 && y < 155 { paint = y < 109 ? red : cyan }
                    if x >= 56 && y >= 99 && y < 155 && hypot(x-56,y-155) <= 56 { paint = violet }
                    if x >= 56 && y >= 155 && y < 268 { paint = y < 214 ? violet : blue }
                    if y >= 268 && hypot(x-56,y-268) <= 56 { paint = x < 56 ? blue : cyan }
                    if hypot(x-28,y-251) <= 28 { paint = blue }
                    eye = (28,251)
                case "9":
                    if y <= 56 && hypot(x-56,y-56) <= 56 { paint = x < 56 ? gold : cyan }
                    if x < 56 && y > 56 && y < 180 { paint = red }
                    if x < 56 && y >= 180 && hypot(x-56,y-180) <= 56 { paint = red }
                    if x >= 56 && y > 56 && y < 268 { paint = violet }
                    if y >= 268 && hypot(x-56,y-268) <= 56 { paint = blue }
                    eye = (56,291)
                default: break
                }
                guard let fill = paint else { continue }
                var color = tint(fill)
                if let (cx,cy) = eye {
                    let distance = hypot(x-cx,y-cy)
                    if distance < 26 { color = tint(0xFAF5F6) }
                    if distance < 23 { color = tint(0xFFFEFF) }
                    if hypot(x-cx+7,y-cy+4) < 10 { color = tint(0x201B26) }
                    if hypot(x-cx+4,y-cy+7) < 2.5 { color = tint(0x534959) }
                }
                result.put(row*width+column,color)
            }
        }
        return result
    }

    static func smilingSun(_ x: Double,_ y: Double) -> RGB {
        let cheek = abs(x-188)
        if hypot(cheek-58,y-108) < 9 { return tint(0xFF7451) }
        if abs(cheek-42) < 11 && abs(y-(91+pow((cheek-42)/4,2))) < 4 { return tint(0x252331) }
        if cheek < 19 && abs(y-(111-pow(cheek/5,2))) < 4.3 { return tint(0xEC4568) }
        if y < 66+0.0015*cheek*cheek { return tint(0xFFFEF9) }
        return y < 136 ? tint(0xFFB206) : tint(0xF8A008)
    }
}
