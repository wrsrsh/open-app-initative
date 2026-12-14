import SwiftUI
import AVFoundation

extension Singer {
    var glow: Color {
        switch self {
        case .sola: Color(red:1,green:0.55,blue:0.26)
        case .mallow: Color(red:0.86,green:0.39,blue:0.97)
        case .sprig: Color(red:0.81,green:0.96,blue:0.17)
        case .rill: Color(red:1,green:0.74,blue:0.38)
        case .pip: Color(red:1,green:0.36,blue:0.18)
        }
    }
}

enum GroveRenderer {
    static let size = CGSize(width:414,height:896)

    static func color(_ rgb: Int, _ alpha: Double = 1) -> CGColor {
        CGColor(red:CGFloat((rgb >> 16) & 255)/255,green:CGFloat((rgb >> 8) & 255)/255,
                blue:CGFloat(rgb & 255)/255,alpha:alpha)
    }

    static func draw(_ pose: GrovePose, context: CGContext, target: CGSize, closeUp: Bool = false) {
        let scale = min(target.width/size.width,target.height/size.height) * (closeUp ? 1.225 : 1)
        context.saveGState()
        context.setFillColor(color(0x050308))
        context.fill(CGRect(origin:.zero,size:target))
        context.translateBy(x:(target.width-size.width*scale)/2,y:(target.height-size.height*scale)/2)
        context.scaleBy(x:scale,y:scale)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        MoonGrove(pose) { points,paint in
            guard let start = points.first else { return }
            context.beginPath()
            context.move(to:start)
            for p in points.dropFirst() { context.addLine(to:p) }
            if paint.line > 0 {
                context.setLineWidth(paint.line)
                context.setStrokeColor(color(paint.color,paint.opacity))
                context.strokePath()
            } else if let edge = paint.edge {
                let shades = [color(paint.color,paint.opacity),color(edge,paint.fade ? 0 : paint.opacity)] as CFArray
                guard let gradient = CGGradient(colorsSpace:CGColorSpaceCreateDeviceRGB(),colors:shades,locations:[0,1]) else { return }
                context.saveGState()
                context.closePath()
                context.clip()
                context.drawRadialGradient(gradient,startCenter:paint.center,startRadius:0,
                                           endCenter:paint.center,endRadius:paint.radius,options:[.drawsAfterEndLocation])
                context.restoreGState()
            } else {
                context.setFillColor(color(paint.color,paint.opacity))
                context.fillPath()
            }
        }.render()
        context.restoreGState()
    }
}

/// Separate native controls allow two voices to be held and released independently.
struct PlayPad: UIViewRepresentable {
    let name: String
    let identifier: String
    var value: String
    var play: (Bool) -> Void

    func makeUIView(context: Context) -> TouchNote { TouchNote(frame:.zero) }
    func updateUIView(_ note: TouchNote, context: Context) {
        note.accessibilityLabel = name
        note.accessibilityIdentifier = identifier
        note.accessibilityValue = value
        note.perform = play
    }
    static func dismantleUIView(_ note: TouchNote, coordinator: ()) { note.releaseIfHeld() }

    final class TouchNote: UIControl {
        var perform: ((Bool) -> Void)?
        private var held = false

        override init(frame: CGRect) {
            super.init(frame:frame)
            isExclusiveTouch = false
            isAccessibilityElement = true
            accessibilityTraits = [.button,.playsSound]
            addTarget(self,action:#selector(begin),for:[.touchDown,.touchDragEnter])
            addTarget(self,action:#selector(releaseIfHeld),for:[.touchUpInside,.touchUpOutside,.touchCancel,.touchDragExit])
        }
        required init?(coder: NSCoder) { nil }

        @objc private func begin() {
            guard !held else { return }
            held = true
            perform?(true)
        }

        @objc func releaseIfHeld() {
            guard held else { return }
            held = false
            perform?(false)
        }

        override func accessibilityActivate() -> Bool {
            begin()
            Task { @MainActor [weak self] in
                try? await Task.sleep(for:.milliseconds(390))
                self?.releaseIfHeld()
            }
            return true
        }
    }
}

struct GroveStage: View {
    let conductor: Conductor
    var reduced: Bool
    var intro: Bool
    var closeUp = false
    var controlsY: CGFloat?

    var body: some View {
        GeometryReader { geo in
            let cast = placement(in:geo)
            ZStack(alignment:.topLeading) {
                animation(cast)
                    .frame(width:geo.size.width,height:geo.size.height)
                if !intro && conductor.current == nil {
                    ForEach(Singer.allCases) { singer in
                        instrument(singer,in:cast)
                    }
                }
            }
        }
    }

    private func placement(in geo: GeometryProxy) -> GroveSeating {
        guard !closeUp, !intro, let controlsY else { return GroveSeating(size:geo.size) }
        let localTop = Double(controlsY - geo.frame(in:.global).minY)
        return GroveSeating(size:geo.size,controlsTop:localTop)
    }

    private func animation(_ cast: GroveSeating) -> some View {
        let paused = intro || (conductor.current != nil && !conductor.playing)
        let interval: TimeInterval = reduced ? 1.0/12.0 : 1.0/30.0
        let focused = closeUp
        return TimelineView(.animation(minimumInterval:interval,paused:paused)) { timeline in
            let expression = pose(at:timeline.date,cast:cast)
            Canvas(opaque:true,rendersAsynchronously:true) { canvas, target in
                canvas.withCGContext { context in
                    GroveRenderer.draw(expression,context:context,target:target,closeUp:focused)
                }
            }
            .allowsHitTesting(false)
        }
    }

    private func pose(at date: Date, cast: GroveSeating) -> GrovePose {
        let take = conductor.current
        let playhead = conductor.elapsed
        let sound = take?.frame(at:playhead) ?? conductor.frame
        let beat = take?.pulse(at:playhead) ?? max(0,1-(conductor.now-conductor.beatAt)/0.27)
        let time = take == nil ? date.timeIntervalSinceReferenceDate : playhead
        let enabled = take == nil ? conductor.settings.enabled : 15
        return GrovePose(energy:sound.gain,pitch:sound.pitch,vowel:sound.vowel,beat:beat,
                         reduced:reduced,clock:time,enabled:enabled,prologue:intro,seating:cast)
    }

    private func instrument(_ singer: Singer, in cast: GroveSeating) -> some View {
        let pad = cast.pad(singer)
        let enabled = singer == .pip || conductor.settings.enabled(singer)
        let state = enabled ? (conductor.active(singer) ? "Singing" : "Ready") : "Muted"
        return PlayPad(name:singer.name+", "+singer.description,identifier:"sing-"+singer.name,
                       value:state) { down in
            if enabled {
                conductor.press(singer,down:down)
            } else if down {
                conductor.preference { $0.toggle(singer) }
                conductor.press(singer,down:true)
            }
        }
        .frame(width:pad.width,height:pad.height)
        .position(x:pad.midX,y:pad.midY)
    }
}

struct StageIntro: View {
    let enter: () -> Void

    var body: some View {
        Button(action:enter) {
            ZStack {
                LinearGradient(stops:[
                    .init(color:.black.opacity(0.70),location:0),
                    .init(color:.black.opacity(0.24),location:0.17),
                    .init(color:.black.opacity(0.72),location:0.46),
                    .init(color:.black.opacity(0.63),location:0.74),
                    .init(color:.black.opacity(0.85),location:1)
                ],startPoint:.top,endPoint:.bottom)
                VStack(spacing:7) {
                    filigree.frame(width:161,height:41)
                    Text("OpenChantlings")
                        .font(.system(size:41,weight:.regular,design:.serif))
                        .tracking(-1.5)
                        .minimumScaleFactor(0.61)
                        .lineLimit(1)
                        .foregroundStyle(Color(red:1,green:0.96,blue:0.84))
                        .shadow(color:.orange.opacity(0.31),radius:11)
                    filigree.rotationEffect(.degrees(180)).frame(width:161,height:41)
                }.padding(.horizontal,26)
                VStack {
                    Spacer()
                    Text("Touch to begin").font(.system(.subheadline,design:.serif).italic())
                        .tracking(1.2).foregroundStyle(.white.opacity(0.61)).padding(.bottom,60)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel("Enter the clearing").accessibilityIdentifier("enter-stage")
    }

    private var filigree: some View {
        Canvas { context,size in
            let mid = size.width/2
            var branch = Path()
            branch.move(to:CGPoint(x:0,y:36))
            branch.addCurve(to:CGPoint(x:mid,y:25),control1:CGPoint(x:41,y:37),control2:CGPoint(x:45,y:18))
            branch.addCurve(to:CGPoint(x:size.width,y:36),control1:CGPoint(x:mid+30,y:18),control2:CGPoint(x:107,y:37))
            branch.move(to:CGPoint(x:mid,y:25))
            branch.addLine(to:CGPoint(x:mid-8,y:13))
            branch.addLine(to:CGPoint(x:mid,y:2))
            branch.addLine(to:CGPoint(x:mid+8,y:13))
            branch.closeSubpath()
            context.stroke(branch,with:.color(Color(red:1,green:0.96,blue:0.84)),
                           style:StrokeStyle(lineWidth:2.3,lineCap:.round,lineJoin:.round))
            let flourish = CGRect(x:mid-3,y:9,width:6,height:6)
            context.fill(Path(ellipseIn:flourish),with:.color(.white.opacity(0.7)))
            for x in [30.0,119] {
                context.fill(Path(ellipseIn:CGRect(x:x-2,y:28,width:4,height:4)),with:.color(.white))
            }
        }
    }
}

struct GroveKeyboard: View {
    let conductor: Conductor
    private let white = [0,2,4,5,7,9,11,12]
    private let black = [1,3,6,8,10]
    private let offsets = [1,2,4,5,6]

    var body: some View {
        let base = 12*(conductor.settings.octave+1)
        return GeometryReader { geo in
            let w = geo.size.width/8
            ZStack(alignment:.topLeading) {
                ForEach(Array(white.enumerated()),id:\.offset) { index,note in
                    key(note+base,black:false)
                        .frame(width:w-2,height:geo.size.height)
                        .offset(x:CGFloat(index)*w)
                }
                ForEach(Array(black.enumerated()),id:\.offset) { index,note in
                    key(note+base,black:true)
                        .frame(width:w*0.66,height:geo.size.height*0.59)
                        .offset(x:CGFloat(offsets[index])*w-w*0.33)
                }
            }
        }
        .frame(height:117)
        .padding(7)
        .background(Color(red:0.13,green:0.075,blue:0.085).opacity(0.9),in:RoundedRectangle(cornerRadius:20))
    }

    private func key(_ number: Int, black: Bool) -> some View {
        let active = conductor.keyDown == number
        let tint = black ? Color(red:0.16,green:0.10,blue:0.1) : Color(red:1,green:0.936,blue:0.773)
        return ZStack(alignment:.bottom) {
            RoundedRectangle(cornerRadius:black ? 6 : 11)
                .fill(active ? Singer.sola.glow : tint)
                .shadow(color:.black.opacity(0.36),radius:1.5,y:2)
            if !black {
                Text(PitchEstimate.note(number)).font(.caption.weight(.medium))
                    .foregroundStyle(.brown).padding(.bottom,11)
            }
            PlayPad(name:PitchEstimate.note(number),identifier:"key-\(number)",value:active ? "Held" : "Released") {
                conductor.key(number,down:$0)
            }
        }
    }
}
