import Foundation

/// An original engraving for the Alpine chapters. The jacket is drawn from
/// the same paths at every size, down to the small catalog thumbnails.
enum AlpinePlate {
    struct Stroke: Sendable {
        let points: [CGPoint]
        let ink: UInt32
        let width: Double
        let opacity: Double
    }

    static let paths: [Stroke] = engrave()
    static let paper: UInt32 = 0xD6D5D4
    static let charcoal: UInt32 = 0x242329

    private static func engrave() -> [Stroke] {
        let silver: UInt32 = 0xAEAFB1
        let snow: UInt32 = 0xF9F7F0
        let haze: UInt32 = 0x77787D
        let granite: UInt32 = 0x48494D
        var strokes: [Stroke] = []

        func path(_ points: [(Double, Double)], _ ink: UInt32, _ width: Double = 0, _ opacity: Double = 1) {
            strokes.append(Stroke(points: points.map { CGPoint(x: $0.0, y: $0.1) },
                                  ink: ink, width: width, opacity: opacity))
        }
        func circle(_ x: Double, _ y: Double, _ r: Double, _ ink: UInt32, _ width: Double = 0) {
            let points = (0...64).map { i -> (Double,Double) in
                let angle = Double(i) * .pi / 32
                return (x + cos(angle)*r, y + sin(angle)*r)
            }
            path(points, ink, width)
        }

        // Hand-ruled frame and a small compass rose above the title.
        for margin in [38.0, 51.0] {
            let right = 1000-margin, end = 1560-margin
            path([(margin,margin),(right,margin),(right,end),(margin,end),(margin,margin)],charcoal,
                 margin == 38 ? 4 : 2)
        }
        for x in [70.0,930] {
            for y in [70.0,1490] {
                circle(x,y,30,charcoal,2.8)
                circle(x,y,13,charcoal)
                circle(x,y,6,snow)
            }
        }
        for i in 0..<16 {
            let angle = Double(i) * .pi / 8
            let r = i.isMultiple(of:4) ? 50.0 : i.isMultiple(of:2) ? 36 : 26
            path([(500+cos(angle-0.15)*15,120+sin(angle-0.15)*15),
                  (500+cos(angle)*r,120+sin(angle)*r),
                  (500+cos(angle+0.15)*15,120+sin(angle+0.15)*15),
                  (500,120)],charcoal)
        }
        circle(500,120,11,snow)
        circle(500,120,6,charcoal)
        path([(150,120),(416,120)],charcoal,2.4)
        path([(584,120),(850,120)],charcoal,2.4)

        // Snow, ink and parallel hatching form a moonlit mountain pass.
        let left = 92.0, right = 908.0
        path([(left,435),(right,435),(right,1205),(left,1205)],granite)
        for i in 0..<70 {
            let y = 437 + Double(i)*7.3
            let start = 92 + 3*abs(sin(y*2))
            path([(start,y),(904,y)],silver,0.8+Double(i)*0.074,0.9)
        }
        for i in 0..<28 {
            let x = 98 + Double((i*139) % 741)
            let y = 445 + Double((i*51) % 220)
            path([(x,y),(min(right,x+10+Double((i*21)%74)),y)],snow,2.2,0.7)
        }
        circle(539,694,190,snow,3)
        circle(539,694,177,snow,2)
        circle(539,694,155,paper)
        for i in 0..<12 {
            let y = 595 + Double(i)*14
            let half = sqrt(155*155 - (y-694)*(y-694))
            let a = 539 + half*0.26*sin(y*3)
            path([(a,y),(539+half,y)],silver,2.2)
        }

        func mountain(_ x: Double, _ y: Double, _ spread: Double, _ base: Double, _ color: UInt32) {
            let a = max(left,x-spread), b = min(right,x+spread*0.85)
            let d = base-y
            let shoulder = x + (b-x)*0.33
            path([(a,base),(x-(x-a)*0.47,y+d*0.38),(x-(x-a)*0.4,y+d*0.41),
                  (x,y),(shoulder,y+d*0.32),(x+(b-x)*0.44,y+d*0.28),(b,base)],color)
            path([(a,base),(x-(x-a)*0.47,y+d*0.38),(x-(x-a)*0.4,y+d*0.41),
                  (x,y),(x-(x-a)*0.17,y+d*0.43),(x+(b-x)*0.06,y+d*0.55),
                  (x-(x-a)*0.11,y+d*0.61),(x+(b-x)*0.03,base)],silver)
            path([(x-(x-a)*0.4,y+d*0.41),(x,y),(shoulder,y+d*0.32),
                  (x+(b-x)*0.19,y+d*0.25),(x+(b-x)*0.21,y+d*0.44),
                  (x,y+d*0.2),(x-(x-a)*0.2,y+d*0.49),(x-(x-a)*0.21,y+d*0.32)],snow)
            for i in 0..<18 {
                let t = Double(i)/18
                let fraction = 0.33 + t*0.5
                let px = x+(b-x)*(fraction*0.7+0.03*cos(t*75))
                let py = y+d*fraction
                let edge = x + (b-x)*(0.68+0.21*t)
                path([(px,py),(edge,base)],paper,i.isMultiple(of:3) ? 3.4 : 1.5,0.78)
                let dx = (x-a)*t*0.76
                path([(x-dx,y+d*(0.24+0.7*t)),(max(a,x-dx-23),base)],color,2,0.63)
            }
        }
        mountain(558,755,305,967,haze)
        mountain(696,656,355,987,granite)
        mountain(320,609,328,995,charcoal)
        mountain(188,796,245,1013,granite)
        mountain(806,812,237,1018,charcoal)

        // Lightning splits the sky. A narrow reflection breaks across the lake.
        let bolt: [(Double,Double)] = [(645.0,435.0),(578,486),(601,496),(483,560),(540,557),
                    (451,638),(490,630),(382,792),(456,654),(421,674),(512,574),
                    (453,583),(582,498),(557,490)]
        path(bolt,snow)
        path([(485,566),(420,534),(441,550),(372,540),(412,574)],snow,3.1)
        path([(456,657),(462,711),(439,765)],snow,2.7)
        path([(left,1018),(right,1018),(right,1205),(left,1205)],silver)
        for i in 0..<27 {
            let y = 1022+Double(i)*6.9
            let x = 485+sin(Double(i)*0.7)*46
            let island = 35+Double(i%7)*6
            path([(left,y),(x-island,y)],granite,i.isMultiple(of:3) ? 4.7 : 2)
            path([(x+island,y),(right,y)],granite,i.isMultiple(of:4) ? 3.8 : 2.5)
            path([(x-island*0.76,y),(x+island*0.66,y)],snow,4.6)
        }
        path([(left,968),(358,1047),(204,1105),(562,1205),(left,1205)],charcoal)
        path([(right,997),(656,1037),(828,1091),(579,1167),(555,1205),(right,1205)],charcoal)
        for i in 0..<23 {
            let x = 103+Double(i)*8.7
            let base = 983+Double(i)*2.8
            let h = 34+abs(cos(x*3.2))*145*(1-Double(i)/24)
            for (px,py) in [(x,base),(1000-x,base+15)] {
                path([(px-10,py),(px,py-h),(px+10,py)],charcoal)
                for j in 0...4 {
                    let spread = Double(6+j*3)
                    let y = py-h*(0.89-Double(j)*0.14)
                    path([(px-spread,y+h*0.22),(px,y),(px+spread,y+h*0.22),(px,y+h*0.16)],charcoal)
                }
            }
        }
        for y in [420.0,1220,1420] {
            path([(left,y),(right,y)],charcoal,2)
        }
        return strokes
    }
}

#if canImport(SwiftUI)
import SwiftUI

struct AlpineJacket: View {
    let width: CGFloat
    var body: some View {
        ZStack {
            Color(rgb: AlpinePlate.paper)
            Canvas { context, size in
                context.scaleBy(x: size.width / 1000, y: size.height / 1560)
                for shape in AlpinePlate.paths {
                    guard let first = shape.points.first else { continue }
                    var line = Path()
                    line.move(to: first)
                    for point in shape.points.dropFirst() { line.addLine(to: point) }
                    let color = Color(rgb: shape.ink).opacity(shape.opacity)
                    if shape.width == 0 {
                        line.closeSubpath()
                        context.fill(line, with: .color(color))
                    } else { context.stroke(line, with: .color(color), lineWidth: shape.width) }
                }
            }
            VStack(spacing: 0) {
                Text("FRANKENSTEIN")
                    .font(.system(size: width * 0.108, weight: .black, design: .serif))
                    .lineLimit(1).minimumScaleFactor(0.62).frame(width: width * 0.85)
                Text("or, The Modern Prometheus").italic()
                    .font(.system(size: width * 0.045, weight: .medium, design: .serif))
                    .padding(.top, width * 0.014)
            }
            .offset(y: -width * 0.49)
            Text("Mary Shelley")
                .font(.system(size: width * 0.10, weight: .bold, design: .serif))
                .offset(y: width * 0.54)
            Text("LONDON   ·   1818")
                .font(.system(size: width * 0.032, weight: .semibold, design: .serif))
                .tracking(width * 0.008).offset(y: width * 0.688)
        }
        .foregroundStyle(Color(rgb: AlpinePlate.charcoal))
        .frame(width: width, height: width * 1.56)
    }
}
#endif
