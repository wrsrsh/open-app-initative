import SwiftUI

/// Three short, original scenes for the two questions and their receipt.
/// The clock starts on entry so returning from the app switcher never
/// accumulates a long list of animation callbacks.
struct CheckInIllustration: View {
    let page: Int
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: reduce || phase != .active)) { clock in
            let time = reduce ? 0.0 : max(0, clock.date.timeIntervalSince(start))
            Canvas { context, size in
                let scale = min(size.width / 320, size.height / 280)
                context.translateBy(x: (size.width - 320 * scale) / 2, y: (size.height - 280 * scale) / 2)
                context.scaleBy(x: scale, y: scale)
                draw(in: &context, time: time)
            }
        }
        .aspectRatio(320 / 280, contentMode: .fit)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func draw(in canvas: inout GraphicsContext, time: Double) {
        let rest = page == 0
        let complete = page == 2
        let swell = sin(time * 2.5)
        let lift = complete ? sin(time * 3.2) * 5 : swell * 2.8
        let ink = Color(rose:0x232744)
        let pale = Color(rose:0xecf9fa)
        let leaf = Color(rose:0xbada57)

        func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color) {
            canvas.fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
        }
        func pill(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ color: Color) {
            canvas.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: .color(color))
        }
        func stroke(_ from: CGPoint, via control: CGPoint, to end: CGPoint, _ width: Double, _ color: Color) {
            var line = Path()
            line.move(to: from)
            line.addQuadCurve(to: end, control: control)
            canvas.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
        func sparkle(_ x: Double, _ y: Double, _ r: Double) {
            var star = Path()
            star.move(to: CGPoint(x:x, y:y-r))
            for i in 1...8 {
                let angle = Double(i) * .pi / 4
                let radius = i.isMultiple(of:2) ? r : r * 0.26
                star.addLine(to: CGPoint(x:x+sin(angle)*radius, y:y-cos(angle)*radius))
            }
            canvas.fill(star,with:.color(.white))
        }

        if complete {
            for i in 0..<11 {
                let theta = Double(i) * 2 * .pi / 11 + time * 0.06
                var ray = Path()
                ray.move(to: CGPoint(x:162,y:156))
                for angle in [theta,theta+0.24] {
                    ray.addLine(to: CGPoint(x:162+cos(angle)*285,y:156+sin(angle)*285))
                }
                canvas.fill(ray,with:.color(.white.opacity(0.10)))
            }
            var ridge = Path()
            ridge.move(to:CGPoint(x:21,y:278))
            ridge.addQuadCurve(to:CGPoint(x:156,y:191),control:CGPoint(x:95,y:227))
            ridge.addQuadCurve(to:CGPoint(x:302,y:278),control:CGPoint(x:204,y:237))
            canvas.fill(ridge,with:.color(Color(rose:0xf5b7df)))
            var snow = Path()
            snow.move(to:CGPoint(x:88,y:229))
            for p in [CGPoint(x:156,y:191),CGPoint(x:215,y:236),CGPoint(x:157,y:212),
                      CGPoint(x:138,y:226),CGPoint(x:130,y:219)] { snow.addLine(to:p) }
            canvas.fill(snow,with:.color(.white))
            stroke(CGPoint(x:108,y:214),via:CGPoint(x:103,y:125),to:CGPoint(x:96,y:40),4,.white)
            var flag = Path()
            flag.move(to:CGPoint(x:96,y:42))
            flag.addCurve(to:CGPoint(x:25,y:60+swell*6), control1:CGPoint(x:70,y:28), control2:CGPoint(x:56,y:80+swell*4))
            flag.addQuadCurve(to:CGPoint(x:100,y:85),control:CGPoint(x:55,y:112+swell*6))
            canvas.fill(flag,with:.color(Color(rose:0xffb444)))
            for i in 0..<9 {
                let x = Double((i * 59 + 40) % 308)
                let y = Double((i * 106 + 27) % 176)
                sparkle(x,y,4+sin(time*2+Double(i))*2)
            }
            for i in [0,1] {
                let x = (i == 0 ? 0.0 : 220.0)+swell*(i == 0 ? -6 : 7)
                let y = i == 0 ? 229.0 : 213.0
                oval(x,y,100,39,.white.opacity(0.9))
                oval(x+15,y-15,52,53,.white)
                oval(x+53,y-4,34,37,pale)
            }
        } else if rest {
            for i in 0..<9 {
                let x = Double((i * 59 + 12) % 315)
                let y = Double((i * 43 + 29) % 184) + sin(time+Double(i))*6
                let d = Double(11 + i % 4 * 6)
                oval(x,y,d,d,.white.opacity(0.1))
                oval(x+4,y+3,d/4,d/5,.white.opacity(0.27))
            }
            pill(71,214,190,46,14,Color(rose:0x79c8dc))
            pill(59,206,205,25,12,Color(rose:0xc7f1fa))
            oval(98,205,139,18,ink.opacity(0.12))
        } else {
            for i in 0..<3 {
                let y = Double(40+i*72)
                var trail = Path()
                trail.move(to:CGPoint(x:-10,y:y))
                trail.addCurve(to:CGPoint(x:330,y:y+swell*14),control1:CGPoint(x:94,y:y-80+swell*10),
                               control2:CGPoint(x:244,y:y+125))
                canvas.stroke(trail,with:.color(.white.opacity(0.17)),style:StrokeStyle(lineWidth:10,lineCap:.round))
            }
            oval(82,222,156,17,ink.opacity(0.18))
        }

        // Feet stay planted beside the bench or on the ridge while the
        // shoulders rise. A second transform lets the face tilt with the case.
        let baseX = complete ? 171.0 : 160.0
        let baseY = complete ? 176.0 : rest ? 190.0 : 197.0
        for s in [-1.0,1.0] {
            let foot = CGPoint(x:baseX+s*33,y:baseY+(complete ? 25:27))
            stroke(CGPoint(x:baseX+s*20,y:baseY-10+lift),via:CGPoint(x:baseX+s*33,y:baseY+10),to:foot,8,pale)
            oval(foot.x-14,foot.y-6,28,12,.white)
        }
        let background = canvas
        canvas.translateBy(x:baseX,y:baseY+lift-66)
        canvas.rotate(by:.degrees((rest ? -7:complete ? 11:-5) + swell*2.5))
        for s in [-1.0,1.0] {
            let endX = s*(complete ? 78.0 : rest ? 70 : 58)
            let endY = complete ? -47 + 9 * sin(time*5+s) : rest && s>0 ? -30 + swell*5 : 40 + swell*3
            stroke(CGPoint(x:s*42,y:11),via:CGPoint(x:s*67,y:complete ? 5:37),
                   to:CGPoint(x:endX,y:endY),8,.white)
            oval(endX-9,endY-10,18,19,.white)
            if rest && s>0 {
                pill(endX-13,endY-15,31,25,7,Color(rose:0xffc773))
                for j in 0..<2 {
                    let x = endX-5+Double(j)*12
                    stroke(CGPoint(x:x,y:endY-22),via:CGPoint(x:x+7*swell,y:endY-31),
                           to:CGPoint(x:x-3,y:endY-40),3,.white.opacity(0.8))
                }
            }
        }
        pill(-22,-76,44,21,6,Color(rose:0xc8daed))
        pill(-48,-63,96,132,17,ink.opacity(0.16))
        pill(-48,-66,96,132,17,.white)
        pill(-41,-59,82,118,13,Color(rose:0xe3eaf4))
        let top = (complete ? -54.0 : rest ? -42 : -31)+swell*1.4
        pill(-41,top,82,59-top,13,leaf)
        pill(-35,top+7,7,65,3,.white.opacity(0.28))
        let blink = time.truncatingRemainder(dividingBy:3.8)
        for s in [-1.0,1.0] {
            let x = s*18
            if (blink > 3.54 && blink < 3.68) || (page==1 && swell>0.4) {
                stroke(CGPoint(x:x-9,y:0),via:CGPoint(x:x,y:7),to:CGPoint(x:x+9,y:0),3.5,ink)
            } else {
                oval(x-10,-10,20,24,.white)
                oval(x-6+(rest ? 3:0),-6,12,17,ink)
                oval(x-2,-5,4,5,.white)
            }
            let angle = page==1 ? 5.0 : -2
            stroke(CGPoint(x:x-9*s,y:-17-angle),via:CGPoint(x:x,y:-22),to:CGPoint(x:x+8*s,y:-17+angle),3,ink)
            oval(x-7,17,14,7,Color(rose:0xea757e).opacity(0.6))
        }
        stroke(CGPoint(x:-8,y:24),via:CGPoint(x:0,y:page==1 ? 18:34),to:CGPoint(x:8,y:24),3,ink)
        if page == 1 {
            stroke(CGPoint(x:-66,y:39),via:CGPoint(x:-4,y:66+swell*3),to:CGPoint(x:63,y:32),12,Color(rose:0xf598d7))
            stroke(CGPoint(x:-66,y:39),via:CGPoint(x:-4,y:66+swell*3),to:CGPoint(x:63,y:32),3,.white.opacity(0.42))
        }
        canvas = background
    }
}
