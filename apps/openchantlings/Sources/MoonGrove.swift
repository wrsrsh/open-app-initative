import Foundation

/// A vector score in a portrait design space. Each articulated performer uses
/// the same instantaneous voice levels as the instrument and exported performance.
struct GrovePose: Sendable {
    var energy = SIMD4<Double>(repeating:0)
    var pitch = SIMD4<Double>(repeating:0)
    var vowel = 0.5
    var beat = 0.0
    var reduced = false
    var clock = 0.0
    var enabled = 15
    var prologue = false
    var seating = GroveSeating()
}

struct GroveSpot {
    let x: Double
    let y: Double
    let radius: Double

    static func location(_ singer: Singer) -> GroveSpot {
        switch singer {
        case .sola: Self(x:207,y:268,radius:103)
        case .mallow: Self(x:134,y:459,radius:68)
        case .sprig: Self(x:267,y:447,radius:68)
        case .rill: Self(x:229,y:632,radius:108)
        case .pip: Self(x:108,y:755,radius:63)
        }
    }
}


/// The camera fills the display while only the singers move above an open
/// keyboard or transport. The pads and vector score use the same transform.
struct GroveSeating: Sendable {
    let scale: Double
    let offset: CGPoint
    let compression: Double

    init(size: CGSize = CGSize(width:414,height:896), controlsTop: Double? = nil) {
        let fit = min(Double(size.width) / 414, Double(size.height) / 896)
        scale = fit
        offset = CGPoint(x:(size.width - 414 * fit) / 2, y:(size.height - 896 * fit) / 2)
        if let edge = controlsTop, edge.isFinite, edge > 0, fit > 0 {
            let baseline = (edge - Double(offset.y) - 10) / fit
            compression = min(1, max(0.39, (baseline - 88) / (822 - 88)))
        } else {
            compression = 1
        }
    }

    func spot(_ singer: Singer) -> GroveSpot {
        let original = GroveSpot.location(singer)
        return GroveSpot(x:207 + (original.x - 207) * (0.95 + 0.05 * compression),
                         y:88 + (original.y - 88) * compression,
                         radius:original.radius * compression)
    }

    func pad(_ singer: Singer) -> CGRect {
        let location = spot(singer)
        let x = offset.x + location.x * scale
        let y = offset.y + location.y * scale
        let fraction = singer == .rill || singer == .pip ? 0.68 : 0.89
        let half = max(22, location.radius * scale * fraction)
        return CGRect(x:x - half, y:y - half, width:half * 2, height:half * 2)
    }
}

struct GrovePaint {
    var color: Int
    var opacity: Double = 1
    var line: Double = 0
    var edge: Int?
    var center: CGPoint = .zero
    var radius: Double = 0
    var fade = false
}

final class MoonGrove {
    typealias Draw = ([CGPoint], GrovePaint) -> Void
    private let draw: Draw
    private let pose: GrovePose
    private var origin = CGPoint.zero
    private var scale = 1.0
    private var alpha = 1.0
    private var phase: Double { pose.reduced || pose.prologue ? 0 : pose.clock }
    private var tiltCos = 1.0
    private var tiltSin = 0.0
    private var seed: UInt64 = 728

    init(_ pose: GrovePose, draw: @escaping Draw) {
        self.pose = pose
        self.draw = draw
    }

    private func random(_ lo: Double, _ hi: Double) -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return lo+Double(seed >> 32) / 4_294_967_296 * (hi-lo)
    }

    private func point(_ x: Double,_ y: Double) -> CGPoint {
        CGPoint(x:origin.x+(x*tiltCos-y*tiltSin)*scale,
                y:origin.y+(x*tiltSin+y*tiltCos)*scale)
    }

    private func path(_ pts: [CGPoint], _ color: Int, _ opacity: Double = 1, width: Double = 0) {
        draw(pts,GrovePaint(color:color,opacity:opacity*alpha,line:width*scale))
    }

    private func oval(_ c: Int, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double,
                      angle: Double = 0, alpha a: Double = 1, edge: Int? = nil, glow: Bool = false,
                      highlight: CGPoint? = nil, count: Int = 32) {
        let cosA = cos(angle), sinA = sin(angle)
        var p = [CGPoint]()
        p.reserveCapacity(count)
        for n in 0..<count {
            let t = Double(n) * 2 * .pi / Double(count)
            let w = cos(t)*rx, h = sin(t)*ry
            p.append(point(x+cosA*w-sinA*h,y+sinA*w+cosA*h))
        }
        let lit = highlight ?? CGPoint(x:x-rx*0.24,y:y-ry*0.3)
        let center = glow ? point(x,y) : point(lit.x,lit.y)
        draw(p,GrovePaint(color:c,opacity:a*alpha,edge:glow ? c : edge,center:center,
                          radius:max(rx,ry)*scale*(glow ? 1 : 1.1),fade:glow))
    }

    private func curve(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint, count: Int = 17) -> [CGPoint] {
        var out: [CGPoint] = []
        out.reserveCapacity(count+1)
        for i in 0...count {
            let t = Double(i)/Double(count), s = 1-t
            let w = s*s*s, x = 3*s*s*t, y = 3*s*t*t, z = t*t*t
            out.append(CGPoint(x:w*a.x+x*b.x+y*c.x+z*d.x,y:w*a.y+x*b.y+y*c.y+z*d.y))
        }
        return out
    }

    private func line(_ color: Int,_ width: Double,_ coords: [(Double,Double)],_ a: Double = 1) {
        let points = coords.map { point($0.0,$0.1) }
        if points.count == 4 { path(curve(points[0],points[1],points[2],points[3]),color,a,width:width) }
        else { path(points,color,a,width:width) }
    }

    private func leaf(_ x: Double, _ y: Double, _ length: Double, _ width: Double, _ angle: Double,
                      _ light: Int, _ dark: Int, detail: Bool = false) {
        let co = cos(angle), si = sin(angle)
        func q(_ t: Double,_ s: Double) -> CGPoint {
            point(x+length*t*co-width*s*si,y+length*t*si+width*s*co)
        }
        let stem = q(0,0), tip = q(1,0.14)
        let upper = curve(stem,q(0.21,-1.4),q(0.66,-0.93),tip,count:10)
        let lower = curve(tip,q(0.54,1.19),q(0.26,0.96),stem,count:10)
        let lowerLight = q(0.59,-0.34)
        draw(upper,GrovePaint(color:light,opacity:alpha,edge:dark,center:lowerLight,
                              radius:max(1,length*scale*0.81)))
        path(lower,dark)
        if detail {
            path(curve(stem,q(0.31,0.18),q(0.63,0.11),tip,count:10),0xFBEE9E,0.16,width:1.2)
            for i in 1...3 {
                let t = Double(i)*0.15
                path([q(t,0.06),q(t+0.23,-0.51)],0xFBEE9E,0.15,width:0.73)
            }
        }
    }

    func render() {
        background()
        singer(.rill)
        singer(.sola)
        singer(.mallow)
        singer(.sprig)
        singer(.pip)
        fringe()
    }

    private func background() {
        path([point(-500,-300),point(914,-300),point(914,1196),point(-500,1196)],0x080103)
        oval(0x291215,195,423,355,522,alpha:0.98,edge:0x070202)
        oval(0xFF3410,201,146,183,176,alpha:0.49,glow:true)
        oval(0x473073,171,467,200,200,alpha:0.18,glow:true)
        oval(0x973516,242,657,222,222,alpha:0.11,glow:true)
        for i in 0..<67 {
            let x = random(0,414), y = random(73,842)
            let strength = 0.51+0.42*sin(Double(i)+phase*0.63)
            let size = random(0.4,2.4)
            let shift = 5*cos(phase*0.42+Double(i))
            oval(0xFFD980,x+shift,y,size,size,alpha:strength*0.42,count:8)
            if i%7 == 0 { oval(0xFFAF22,x+shift,y,13,13,alpha:strength*0.24,glow:true,count:14) }
        }
        for side in [-1.0,1.0] {
            let x = side < 0 ? -4.0 : 419.0
            line(0x100F11,41,[(x,813),(x-55*side,535),(x+13*side,326),(x-48*side,120)])
            for i in 0..<15 {
                let y = Double(i)*58+random(-16,24)
                let length = random(47,127)
                let angle = (side < 0 ? 0 : .pi)+side*random(-0.92,0.92)
                leaf(x,y,length,random(21,53),angle,0x243418,0x131C15)
            }
        }
    }

    private func fringe() {
        seed = 141
        for i in 0..<13 {
            let x = Double(i)*49-86
            let length = (random(112,187)+(pose.prologue ? 30 : 0)) * (0.44+0.56*pose.seating.compression)
            let angle = .pi/2+(210-x)*0.001+random(-0.37,0.37)
            leaf(x,-22,length,random(34,63),angle,0x413D15,0x211A09,detail:i%4 == 1)
            leaf(x,915,length*0.59,random(42,62),-angle,0x2D310B,0x130F03)
        }
        for side in [-1.0,1.0] {
            let x = side < 0 ? -12.0 : 427.0
            for i in 0..<13 {
                let y = Double(i)*74+random(-13,42)
                let angle = (side < 0 ? 0 : .pi)+random(-0.8,0.8)
                let inward = pose.prologue ? 39.0 : 12
                let length = random(47,106)+inward
                let sway = pose.reduced || pose.prologue ? 0 : sin(phase*0.75+Double(i)*1.4)*0.051
                leaf(x,y,length,random(39,67),angle+sway,0x383810,0x181505,detail:i%4 == 0)
            }
        }
        for x in [-138.0,552.0] {
            for y in [162.0,448.0,734.0] {
                oval(0x000000,x,y,312,312,alpha:0.83,glow:true)
            }
        }
        for y in [-67.0,1005.0] {
            oval(0x000000,203,y,318,318,alpha:0.97,glow:true)
        }
        if pose.prologue {
            oval(0x000000,208,486,277,277,alpha:0.69,glow:true)
            oval(0xFF5E0D,196,123,124,57,alpha:0.40,glow:true)
        }
    }

    private func singer(_ singer: Singer) {
        let placement = pose.seating.spot(singer)
        let i = singer.rawValue
        let energy = max(0,min(1,singer == .pip ? pose.beat : pose.energy[i]))
        let enabled = singer == .pip || (pose.enabled & singer.mask) != 0
        let animated = !pose.reduced && !pose.prologue
        let breath = sin(phase*(1.42+Double(i)*0.07)+Double(i)*2.3)
        let pitch = singer == .pip ? 0.0 : max(-1,min(1,log2(max(1,pose.pitch[i])/245)))
        let lifting = animated ? breath*(2+energy*3)-energy*(5+pitch*3) : 0
        let sway = animated ? cos(phase*1.1+Double(i)*2.6)*(1.1+energy*2.8) : 0
        origin = CGPoint(x:placement.x+sway,y:placement.y+lifting)
        scale = placement.radius/100
        alpha = enabled ? 1 : 0.26
        if animated {
            let angle = sin(phase*1.65+Double(i)*2.1)*(0.013+energy*0.034)
            tiltSin = sin(angle)
            tiltCos = cos(angle)
            scale *= 1+energy*(0.034+breath*0.009)
        }
        let c = [0xFF9E41,0xBF38FC,0xD9EF29,0xF27A28,0xFF682B][i]
        oval(c,0,0,158,158,alpha:0.072+energy*0.26,glow:true)
        if energy > 0.055 && pose.reduced {
            let arc = curve(point(-76,65),point(-53,116),point(49,116),point(76,65))
            path(arc,c,0.9,width:4)
        }
        switch singer {
        case .sola: sola(energy)
        case .mallow: mallow(energy)
        case .sprig: sprig(energy)
        case .rill: rill(energy)
        case .pip: drum(energy)
        }
        alpha = 1; scale = 1; origin = .zero
        tiltCos = 1; tiltSin = 0
    }

    private func sola(_ level: Double) {
        for side in [-1.0,1] {
            let reach = pose.reduced ? 0 : level * (12+sin(phase*1.5+side)*8)
            oval(0x854734,side*(75+reach*0.48),47-reach,22,48,
                 angle:side*(-0.44-reach*0.018),edge:0x2D100E)
            oval(0xDE713C,side*28,85,20,15,edge:0x832B29)
        }
        oval(0xD79F7F,3,8,95,110,edge:0x381F19,highlight:CGPoint(x:-19,y:-6))
        oval(0xFFE0AB,-14,-1,61,64,edge:0xEF9254)
        oval(0xFFBC75,-24,-1,114,114,alpha:0.18+level*0.56,glow:true)
        oval(0xFF3504,0,-103,147,147,alpha:0.39+level*0.31,glow:true)
        for i in -3...3 {
            let t = Double(i)/3
            let h = 36+38*(1-abs(t))
            oval(0xFF7F18,t*75,-105+abs(t)*19,35,h,angle:t*0.91,edge:0x9D1F06)
        }
        for i in -2...2 {
            let t = Double(i)/2
            oval(0xFF9E1B,t*52,-97+abs(t)*16,34,48,angle:t*0.78,edge:0xFB3305)
        }
        oval(0xFF6111,1,-76,119,68,alpha:0.61,glow:true)
        line(0xFF8614,9,[(-84,-55),(-23,-74),(38,-72),(89,-53)])
        line(0xFFCB57,2,[(-81,-55),(-28,-74),(34,-72),(85,-53)])
        for side in [-1.0,1] {
            line(0xFEC566,2,[(side*14,-115),(side*20,-156),(side*53,-153),(side*54,-165)])
            oval(0xFFE68A,side*54,-165,6,6,edge:0xF87913)
            oval(0xFFAB38,side*54,-165,29,29,alpha:0.55,glow:true)
        }
        face(.sola,level,dx:-5,dy:9,ink:0x572315,cheek:0xFF6F20)
    }

    private func mallow(_ level: Double) {
        for side in [-1.0,1.0] {
            let flutter = pose.reduced ? 0 : level*0.14*sin(phase*5.1+side*0.44)
            oval(0x155F79,side*49,-74,31,79,angle:side*(0.37+flutter),edge:0x22266C)
            oval(0x0988AC,side*51,-88,17,54,angle:side*(0.37+flutter),edge:0x156D98)
            oval(0x135E8B,side*66,15-flutter*80,33,58,angle:-side*(0.86+flutter),edge:0x492478)
            oval(0xF6ACDA,side*30,84,21,15,edge:0x751BAE)
        }
        oval(0x1A8CB0,0,-2,81,105,edge:0x311266,highlight:CGPoint(x:-12,y:-82))
        oval(0xFF8BFD,-11,39,54,64,edge:0x5A1488,highlight:CGPoint(x:-57,y:44))
        oval(0xFF35FD,-39,52,97,97,alpha:0.34+level*0.62,glow:true)
        for i in -2...2 {
            let x = Double(i)*17
            oval(0x9BD7EB,x,-41+abs(x)*0.13,3,7,angle:Double(i)*0.32,alpha:0.52)
        }
        face(.mallow,level,dx:17,dy:0,ink:0x32143E,cheek:0xFFC758)
    }

    private func sprig(_ level: Double) {
        let angle = pose.reduced ? 0 : sin(phase*1.41)*0.13
        for side in [-1.0,1.0] {
            oval(0x7DA324,side*53,48,24,44,angle:side*(-0.58),edge:0x355616)
            oval(0xA3C439,side*31,87,18,17,edge:0x466525)
            let t = side < 0 ? -2.31 : -0.84
            leaf(side*13,-50,109,38,t+angle,0x91A629,0x425014,detail:true)
            leaf(side*39,-33,78,33,side < 0 ? -2.91 : -0.23,0x6E8B30,0x313E0D,detail:true)
        }
        oval(0xBBCC33,0,6,81,89,edge:0x3E441A,highlight:CGPoint(x:-45,y:-10))
        oval(0xFFFC51,-7,24,63,61,edge:0xA5A31A,highlight:CGPoint(x:-53,y:26))
        oval(0xF7FF11,-35,28,117,117,alpha:0.23+level*0.65,glow:true)
        line(0x96BD26,7,[(0,-38),(-5,-85),(34,-98),(17,-138)])
        oval(0xFFF78F,17,-138,11,14,edge:0xF59525)
        oval(0xF9FD6D,17,-138,37,37,alpha:0.64,glow:true)
        face(.sprig,level,dx:8,dy:-6,ink:0x363816,cheek:0xF77F2D)
    }

    private func rill(_ level: Double) {
        for side in [-1.0,1.0] {
            line(0x4D2B27,21,[(side*61,-36),(side*106,-6),(side*126,-79),(side*101,-86)])
            line(0xA46436,6,[(side*61,-40),(side*102,-20),(side*117,-66),(side*102,-75)])
            oval(0x94542A,side*79,56,28,47,angle:side*(-0.48),edge:0x421F20)
        }
        oval(0xA86F53,0,8,98,96,edge:0x291818)
        oval(0x90573A,1,-64,77,32,edge:0x452920)
        for i in 1...5 {
            let r = Double(i)*12
            oval(i%2 == 0 ? 0x6A412C : 0x825336,1,-65,72-r,26-r*0.34)
        }
        for side in [-1.0,1.0] {
            for i in 0...3 {
                let x = 63+5*Double(i)
                line(0xAB7040,1.3,[(x*side,-32),(side*(x+25),-5),(side*(x-20),40),(side*(x-9),62)],0.42)
            }
        }
        oval(0x99674C,0,9,79,71,edge:0x452920,highlight:CGPoint(x:33,y:-29))
        oval(0xFFA858,42,54,102,102,alpha:0.15+level*0.73,glow:true)
        face(.rill,level,dx:4,dy:2,ink:0x341912,cheek:0xFC7828)
    }

    private func drum(_ level: Double) {
        let squash = pose.reduced ? 0 : 17*level
        oval(0xA44726,1,21,77+squash,78-squash,edge:0x37141B)
        oval(0xAF552D,0,-27+squash,74,40,edge:0x522322)
        oval(0xE99239,0,-32+squash,68,30,edge:0x713718)
        oval(0xFFF49A,0,-32+squash,61,23,alpha:0.63+0.35*level,edge:0xBD581B)
        oval(0xFF7518,1,-7,135,135,alpha:0.17+level*0.47,glow:true)
        for s in [-1.0,1] {
            let y = 23+squash
            oval(0xFFBE4A,35*s,y,22,25,edge:0xFC6718)
            oval(0x3D1715,35*s,y+1,13,16)
            oval(0xFFFFD4,35*s+4,y-6,4,5)
            oval(0xE58230,76*s,-56+level*26,15,28,angle:s*0.62,edge:0x4C1911)
        }
        line(0xEB8A3B,5,[(-12,51+squash),(-4,61+squash),(7,61+squash),(14,51+squash)])
        if level > 0.08 && !pose.reduced {
            for i in 0..<3 {
                let radius = 68+Double(i)*23+(1-level)*21
                let y = -54-Double(i)*19
                line(0xFFBE45,3,[(-radius,y),(-radius/2,y-32),(radius/2,y-32),(radius,y)],level)
            }
        }
    }

    private func face(_ singer: Singer, _ level: Double, dx: Double, dy: Double, ink: Int, cheek: Int) {
        let i = singer.rawValue
        let blink = !pose.reduced && sin(phase*2.09+Double(i)*1.4) > 0.985
        let pitch = pose.pitch[i] > 0 ? max(-1,min(1,log2(pose.pitch[i]/275))) : 0
        let openness = level*(pose.reduced ? 0.85 : 0.97+0.12*sin(phase*8.6+Double(i)))
        let eyeY = dy-16-level*(4+pitch*1.8)
        for s in [-1.0,1] {
            let x = dx+(singer == .rill ? 34 : 25)*s
            oval(cheek,dx+s*40,dy+6,13,8,alpha:0.92)
            if level > 0.06 || blink {
                line(ink,3.6,[(x-10,eyeY-4),(x-6,eyeY+5),(x+5,eyeY+5),(x+10,eyeY-4)])
            } else {
                oval(ink,x,eyeY,6,8)
                oval(0xFFF9DE,x-2,eyeY-3,2,2)
            }
            if singer == .rill || level > 0.07 {
                line(ink,3.5,[(x-10,eyeY-16),(x-3,eyeY-22-level*5),(x+3,eyeY-19),(x+10,eyeY-15)],0.73)
            }
        }
        if level < 0.045 {
            line(ink,3.5,[(dx-13,dy+15),(dx-6,dy+21),(dx+7,dy+21),(dx+13,dy+15)])
        } else {
            let width = singer == .rill ? 1.24 : (singer == .mallow ? 0.89 : 1)
            let w = (14+pose.vowel*8+openness*9-pitch*3)*width
            let h = 4+openness*((singer == .rill ? 44 : 31)+pitch*5)
            let y = dy+14+h*0.50
            oval(0xFF9235,dx,y,w*2.4,w*2.4,alpha:0.70*level,glow:true)
            oval(ink,dx,y,w+2,h+2)
            oval(0x170B14,dx,y,w,h,edge:0x681917)
            oval(0xFFB333,dx,y+h*0.65,w*0.82,h*0.34,edge:0xEE4313)
            oval(0xFFFBC4,dx,y+h*0.74,w*0.51,h*0.18,alpha:0.96)
            oval(0xFFBE4F,dx,y+h*0.88,w*1.05,h*0.64,alpha:0.26*level,glow:true)
            if h > 11 {
                for s in [-1.0,1] {
                    oval(0xFFF4CF,dx+s*5,y-h*0.77,5,h*0.17)
                }
            }
        }
    }
}
