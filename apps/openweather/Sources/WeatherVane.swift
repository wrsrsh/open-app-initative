import SwiftUI

/// The compass and arrow share a ground plane. Projecting a single heading
/// across that plane preserves direction at midnight and around north.
struct WeatherVane: View {
    let speed: Double?
    let angle: Double?
    let reduced: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval:1/24,paused:reduced || (speed ?? 0) <= 0)) { tick in
            let t = reduced ? 0 : tick.date.timeIntervalSinceReferenceDate
            Canvas { context,size in
                let scale = min(size.width/328,size.height/242)
                context.translateBy(x:size.width/2,y:size.height/2)
                context.scaleBy(x:scale,y:scale)
                let blue = Color(weather:0x1178AB), coral = Color(weather:0xFE2950)
                let violet = Color(weather:0xB28AEC)
                func oval(_ x:Double,_ y:Double,_ rx:Double,_ ry:Double) -> Path {
                    Path(ellipseIn:CGRect(x:x-rx,y:y-ry,width:2*rx,height:2*ry))
                }
                func segment(_ a: CGPoint,_ b: CGPoint,_ color: Color,_ width: Double) {
                    var path = Path()
                    path.move(to:a)
                    path.addLine(to:b)
                    context.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
                }
                func face(_ points: [CGPoint],_ color: Color) {
                    guard let first = points.first else { return }
                    var shape = Path()
                    shape.move(to:first)
                    for point in points.dropFirst() { shape.addLine(to:point) }
                    shape.closeSubpath()
                    context.fill(shape,with:.color(color))
                }
                // A low camera sees the compass as a narrow oval. Keep the
                // center post straight while the vane turns around its axis.
                for ring in 0..<7 {
                    context.fill(oval(4,100,69-Double(ring)*7,10-Double(ring)),
                                 with:.color(.black.opacity(0.013)))
                }
                segment(CGPoint(x:0,y:-102),CGPoint(x:0,y:101),blue,4.4)
                context.stroke(oval(0,2,140,16),with:.color(blue),lineWidth:3.2)
                segment(CGPoint(x:-100,y:-9),CGPoint(x:99,y:13),blue,2)
                segment(CGPoint(x:99,y:-9),CGPoint(x:-100,y:13),blue,2)
                if let angle, angle.isFinite {
                    let heading = (angle-45)*Double.pi/180
                    let cosine = cos(heading), sine = sin(heading)
                    func onVane(_ along: Double,_ lift: Double = 0) -> CGPoint {
                        CGPoint(x:-along*cosine,y:2+along*sine*0.16+lift)
                    }
                    segment(onVane(-87),onVane(92),coral,9.5)
                    face([onVane(-85,-33),onVane(-44,-33),onVane(-31),onVane(-44,33),
                          onVane(-85,33),onVane(-96)],coral)
                    face([onVane(-96),onVane(-31),onVane(-44,33),onVane(-85,33)],Color(weather:0xF72249))
                    face([onVane(118),onVane(49,-39),onVane(64),onVane(49,39)],coral)
                    face([onVane(118),onVane(49,-39),onVane(64)],Color(weather:0xFF4562))
                    let hub = onVane(0)
                    context.fill(oval(hub.x,hub.y,6,6),with:.color(blue))
                }
                context.draw(Text("N").font(.display(37)).foregroundStyle(Color(weather:0xFF6175)),
                             at:CGPoint(x:-57,y:-15))
                let rotation = t*min(8,max(0,(speed ?? 0)*0.46))
                let cups = (0..<3).map { rotation + Double($0)*2*Double.pi/3 }
                let middle = CGPoint(x:0,y:-84)
                for phase in cups.sorted(by:{sin($0) < sin($1)}) {
                    let x = 45*cos(phase), y = -84+8*sin(phase)
                    segment(middle,CGPoint(x:x,y:y),violet,4)
                    let rx = 8+10*abs(cos(phase))
                    context.fill(oval(x,y,rx,17),with:.color(violet))
                    let opening = rx*abs(sin(phase))
                    if opening > 2 {
                        context.fill(oval(x+cos(phase)*4,y,opening,15),with:.color(Color(weather:0x946CCD)))
                    }
                }
                context.fill(oval(0,-84,4,4),with:.color(blue))
            }
        }
    }
}
