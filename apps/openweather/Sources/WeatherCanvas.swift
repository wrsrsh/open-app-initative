import SwiftUI

extension Color {
    init(weather hex: Int) {
        self.init(red:Double(hex >> 16 & 255)/255,green:Double(hex >> 8 & 255)/255,blue:Double(hex & 255)/255)
    }
}

extension Font {
    static func weatherMono(_ size: CGFloat, bold: Bool = false) -> Font {
        .system(size:size,weight:bold ? .semibold : .regular,design:.monospaced)
    }
    static func display(_ size: CGFloat) -> Font {
        .system(size:size,weight:.black,design:.default)
    }
    static func narrow(_ size: CGFloat) -> Font {
        .system(size:size,weight:.bold,design:.default).width(.compressed)
    }
}

extension WeatherSkin {
    var background: Color {
        switch self {
        case .graphite: Color(weather:0x232124)
        case .amber: Color(weather:0xFFB403)
        case .opal: Color(weather:0xDFEDFA)
        case .chroma,.wire: Color.black
        case .dice: Color(weather:0xE2E4F0)
        case .play: Color(weather:0xF0E9E0)
        case .brass: Color(weather:0xF9F1D4)
        case .cedar: Color(weather:0xE1E0CF)
        case .porcelain: Color(weather:0xDFDAD0)
        case .aurora: Color(weather:0x160D20)
        }
    }
    var badge: [Color] {
        let values: [Int] = switch self {
        case .graphite: [0x242327,0x67666B,0x27262A]
        case .amber: [0xFFF08A,0xFFAE00,0xE88400]
        case .opal: [0x92E8FC,0xFEFAFF,0xE5B6FF]
        case .chroma: [0xF47A25,0x100E22,0x111778,0x24BBE9]
        case .dice: [0xFFFFFF,0xE2E6F2]
        case .play: [0x75E4DF,0x46BDF0]
        case .brass: [0xF99B23,0xFFFEA1,0xD7953E]
        case .cedar: [0xF6CC7E,0x659565,0x143B23]
        case .porcelain: [0xFFFFFF,0xDDDBE4,0x8E8E91]
        case .aurora: [0xFC47FA,0x4355EF,0x67FBF5]
        case .wire: [0x28262D,0x0A080D]
        }
        return values.map { Color(weather:$0) }
    }
}

enum SkyRenderKey: Hashable, Sendable {
    case cloud(Sky,Bool,WeatherSkin)
    case type(Character,WeatherSkin,Bool)

    var label: String {
        switch self {
        case .cloud(let condition,let day,let skin): "cloud-\(condition.rawValue)-\(day)-\(skin.rawValue)"
        case .type(let char,let skin,let alternate): "number-\(char)-\(skin.rawValue)-\(alternate)"
        }
    }
    func render() -> SkyBitmap {
        switch self {
        case .cloud(let condition,let day,let skin): WeatherSculpture.cloud(condition,day:day,skin:skin)
        case .type(let symbol,let skin,let alternate): WeatherSculpture.numeral(symbol,skin:skin,alternate:alternate)
        }
    }
}

private struct SculptedImage: View {
    var key: SkyRenderKey
    @State private var image: UIImage?
    @MainActor private static let cache: NSCache<NSString,UIImage> = {
        let cache = NSCache<NSString,UIImage>()
        cache.totalCostLimit = 42*1024*1024
        return cache
    }()

    var body: some View {
        Group {
            if let image { Image(uiImage:image).resizable().interpolation(.high).scaledToFit() }
            else { Color.clear }
        }
        .task(id:key) {
            let id = key.label as NSString
            if let hit = Self.cache.object(forKey:id) { image = hit; return }
            let request = key
            let frame = await Task.detached(priority:.userInitiated) { request.render() }.value
            guard !Task.isCancelled,
                  let data = CGDataProvider(data:Data(frame.rgba) as CFData),
                  let cg = CGImage(width:frame.width,height:frame.height,bitsPerComponent:8,bitsPerPixel:32,
                                   bytesPerRow:4*frame.width,space:CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo:CGBitmapInfo(rawValue:CGImageAlphaInfo.premultipliedLast.rawValue),
                                   provider:data,decode:nil,shouldInterpolate:true,intent:.defaultIntent) else { return }
            let rendered = UIImage(cgImage:cg)
            Self.cache.setObject(rendered,forKey:id,cost:frame.rgba.count)
            image = rendered
        }
        .accessibilityHidden(true)
    }
}

struct BigReading: View {
    let text: String
    let skin: WeatherSkin
    var body: some View {
        HStack(spacing:skin == .chroma ? -20 : skin == .play ? -18 : -8) {
            ForEach(Array(text.enumerated()),id:\.offset) { index, character in
                if character == "—" { Text("—").font(.display(90)) }
                else { SculptedImage(key:.type(character,skin,skin == .chroma && !index.isMultiple(of:2))).aspectRatio(129/341,contentMode:.fit) }
            }
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(text)
        .accessibilityIdentifier("weather-number")
    }
}

struct SkyScene: View {
    let sky: Sky
    let daylight: Bool
    let skin: WeatherSkin
    let reduced: Bool
    var rate = 0.0
    var direction = 220.0
    var showWind = true
    var windSpeed = 5.0
    @State private var impulse = 0.0

    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/27,paused:reduced)) { timeline in
            let t = reduced ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let breeze = min(12,max(0,windSpeed))
            let drift = reduced ? 0 : sin(t*(0.45+breeze*0.048))*min(4.4,breeze*0.46)
            ZStack {
                if sky.hasRain || sky == .snow {
                    precipitation(time:t).offset(y:20)
                }
                SculptedImage(key:.cloud(sky,daylight,skin))
                    .shadow(color:.black.opacity(skin.light ? 0.11 : 0.24),radius:6,y:6)
                    .offset(x:drift,y:cos(t*1.11)*2)
                if sky == .unknown {
                    Image(systemName:"questionmark").font(.system(size:115,weight:.black))
                } else if showWind && windSpeed > 0.2 { winds(t) }
            }
            .rotation3DEffect(.degrees(reduced ? 0 : impulse+drift*0.85),axis:(x:0,y:1,z:0))
        }
        .aspectRatio(392/238,contentMode:.fit)
        .simultaneousGesture(DragGesture(minimumDistance:4).onChanged { event in
            impulse = min(24,max(-24,event.translation.width/5))
        }.onEnded { _ in withAnimation(.spring(response:0.54,dampingFraction:0.55)) { impulse = 0 } })
    }

    private func winds(_ t: Double) -> some View {
        Canvas { context,size in
            let k = min(size.width/392,size.height/238)
            context.translateBy(x:(size.width-392*k)/2,y:(size.height-238*k)/2)
            context.scaleBy(x:k,y:k)
            let color: Color = skin == .play ? Color(weather:0x156CB8) : skin.light ? .black : Color(weather:0x08070A)
            for n in 0..<4 {
                let f = Double(n)
                let bearing = sin(direction * Double.pi / 180)
                let speed = min(1.8,max(0.2,windSpeed*0.125))
                let u = t*speed*(bearing > 0 ? -1 : 1)*(0.82+f*0.11)+f*1.59
                let x = 194+sin(u)*165, y = 127+cos(f*1.45)*43+cos(u)*21
                let length = 18+38*(0.5+0.5*sin(u))
                var path = Path()
                path.move(to:CGPoint(x:x-length/2,y:y))
                path.addQuadCurve(to:CGPoint(x:x+length/2,y:y+4),control:CGPoint(x:x+3,y:y-3))
                context.stroke(path,with:.color(color.opacity(0.65)),style:StrokeStyle(lineWidth:2.4,lineCap:.round))
            }
        }
    }

    private func precipitation(time: Double) -> some View {
        Canvas { context,size in
            let flakes = sky == .snow
            let count = sky == .drizzle ? 11 : min(46,23+Int(rate))
            let wind = -sin(direction * .pi / 180)*min(1.8,max(0,windSpeed/6))
            for n in 0..<count {
                let speed = (flakes ? 0.42 : 1.64)+Double(n%5)*0.031
                let phase = (time*speed+Double(n)*0.611).truncatingRemainder(dividingBy:1)
                let d = flakes ? phase : phase*phase
                let x = (0.13+Double((n*31)%77)/100)*size.width+d*wind*23
                let y = (0.52+d*0.72)*size.height
                let alpha = min(1,(1-phase)*4)
                if flakes {
                    let drift = 14*sin(phase*4+Double(n))
                    context.fill(Path(ellipseIn:CGRect(x:x+drift,y:y,width:6,height:6)),with:.color(.white.opacity(alpha)))
                } else {
                    var p = Path()
                    p.move(to:CGPoint(x:x,y:y))
                    p.addLine(to:CGPoint(x:x+6*wind,y:y+10+Double(n%9)))
                    context.stroke(p,with:.color(Color.cyan.opacity(alpha)),style:StrokeStyle(lineWidth:4,lineCap:.round))
                }
            }
            if sky == .storm {
                let k = size.width/392
                var bolt = Path()
                bolt.move(to:CGPoint(x:218*k,y:152*k))
                for (x,y) in [(164.0,226.0),(206,222),(182,283),(247,205),(209,207)] {
                    bolt.addLine(to:CGPoint(x:x*k,y:y*k))
                }
                bolt.closeSubpath()
                context.fill(bolt,with:.color(.yellow))
            }
        }
        .allowsHitTesting(false)
    }
}

struct SkyMark: View {
    var condition: Sky
    var light: Bool
    var body: some View {
        Canvas { context,size in
            let k = min(size.width/32,size.height/29)
            context.translateBy(x:(size.width-32*k)/2,y:0)
            context.scaleBy(x:k,y:k)
            if condition.hasSun {
                context.fill(Path(ellipseIn:CGRect(x:14,y:1,width:14,height:14)),with:.color(Color(weather:0xFF3244)))
            }
            if condition.hasCloud {
                for (x,y,r) in [(7.0,14.0,5.0),(12,10,6),(18,10,7),(24,14,5),(16,15,5)] {
                    let shape = Path(ellipseIn:CGRect(x:x-r,y:y-r,width:2*r,height:2*r))
                    context.fill(shape,with:.color(light ? Color(weather:0x252326) : Color(white:0.97)))
                }
            }
            if condition.hasRain || condition == .snow {
                for i in 0..<3 {
                    var line = Path()
                    let x = CGFloat(8+6*i)
                    line.move(to:CGPoint(x:x+2,y:22))
                    line.addLine(to:CGPoint(x:x,y:26))
                    context.stroke(line,with:.color(condition == .snow ? .white : .cyan),
                                   style:StrokeStyle(lineWidth:2.8,lineCap:.round))
                }
            }
        }
    }
}

struct FacetedBadge: View {
    let skin: WeatherSkin

    private var hexagon: some Shape { Gem() }

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width,geo.size.height)
            ZStack {
                hexagon.fill(LinearGradient(colors:skin.badge,startPoint:.topLeading,endPoint:.bottomTrailing))
                if skin != .dice && skin != .wire { FacetedFinish(skin:skin) }
                hexagon.stroke(.white.opacity(0.28),lineWidth:0.8)
                if skin == .chroma {
                    hexagon.fill(AngularGradient(
                        colors:[Color(weather:0x16BCF5),Color(weather:0x0334AF),Color(weather:0x100B2E),
                                Color(weather:0xF49E2B),Color(weather:0xFE5721),Color(weather:0x10276C),
                                Color(weather:0x101129),Color(weather:0x16BCF5)],
                        center:.center, angle:.degrees(-22)))
                    hexagon.fill(RadialGradient(colors:[.black,.black.opacity(0.82),.clear],
                                                center:UnitPoint(x:0.44,y:0.26),
                                                startRadius:side*0.15,endRadius:side*0.67))
                    Capsule().fill(.white.opacity(0.39)).frame(width:side*0.32,height:max(1,side*0.043))
                        .rotationEffect(.degrees(-25)).offset(x:side*0.16,y:-side*0.19)
                } else if skin == .play {
                    Circle().fill(.white).frame(width:side*0.41,height:side*0.41)
                        .overlay { Circle().fill(.black).frame(width:side*0.18,height:side*0.18) }
                        .offset(x:side*0.21,y:side*0.11)
                } else if skin == .wire {
                    hexagon.stroke(.white,lineWidth:1.2)
                    Image(systemName:"cube.transparent").font(.system(size:side*0.78))
                } else if skin == .dice {
                    ForEach(0..<5,id:\.self) { n in
                        let x = n == 4 ? 0.0 : (n.isMultiple(of:2) ? -0.17 : 0.17)
                        let y = n == 4 ? 0.0 : (n < 2 ? -0.17 : 0.17)
                        Circle().fill(.black).frame(width:side*0.14,height:side*0.14)
                            .offset(x:x*side,y:y*side)
                    }
                } else {
                    Capsule().fill(.white.opacity(0.5)).frame(width:side*0.38,height:max(1,side*0.06))
                        .rotationEffect(.degrees(-20)).offset(x:side*0.16,y:-side*0.14)
                }
            }
            .frame(width:side,height:side)
        }
    }
}

/// Alternating planes around a low, off-center peak catch different amounts
/// of light. Small skin badges stay distinct at toolbar and carousel sizes.
private struct FacetedFinish: View {
    let skin: WeatherSkin

    var body: some View {
        Canvas { context,size in
            let side = min(size.width,size.height)
            let peak = CGPoint(x:side*0.58,y:side*0.35)
            let strength = skin == .brass || skin == .opal ? 1.0 : 0.65
            func point(_ index: Int,_ radius: Double) -> CGPoint {
                let angle = Double(index)*Double.pi/3-Double.pi/2
                return CGPoint(x:side*(0.5+cos(angle)*radius),y:side*(0.5+sin(angle)*radius))
            }
            func facet(_ list: [CGPoint], light: Double) {
                var shape = Path()
                shape.move(to:list[0])
                for p in list.dropFirst() { shape.addLine(to:p) }
                shape.closeSubpath()
                let color = light < 0 ? Color.black : Color.white
                context.fill(shape,with:.color(color.opacity(abs(light)*strength)))
            }
            let values = [0.18,-0.12,-0.035,0.11,0.24,0.39]
            for i in 0...5 {
                let a = point(i,0.414), b = point(i+1,0.414)
                facet([a,b,peak],light:values[i])
                facet([a,point(i,0.51),point(i+1,0.51),b],light:values[(i+3)%6]-0.11)
            }
            if skin == .chroma {
                facet([point(4,0.51),point(5,0.51),point(0,0.51),point(1,0.51),peak],light:-0.64)
            }
        }
        .clipShape(Gem())
    }
}

struct Gem: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width,rect.height)*0.49
        let corners = (0..<6).map { index -> CGPoint in
            let angle = Double(index)*Double.pi/3-Double.pi/2
            return CGPoint(x:rect.midX+radius*cos(angle),y:rect.midY+radius*sin(angle))
        }
        func lerp(_ a: CGPoint,_ b: CGPoint,_ t: CGFloat) -> CGPoint {
            CGPoint(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t)
        }
        var path = Path()
        path.move(to:lerp(corners[5],corners[0],0.8))
        for n in 0..<6 {
            path.addQuadCurve(to:lerp(corners[n],corners[(n+1)%6],0.20),control:corners[n])
            path.addLine(to:lerp(corners[n],corners[(n+1)%6],0.80))
        }
        path.closeSubpath()
        return path
    }
}
