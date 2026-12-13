import SwiftUI

/// An original two-part morning story rendered from the same clock as the
/// narration. Sun direction, projected glass shadow and highlights move
/// together. Pausing freezes the phase, and seeking also moves the drawing.
struct MorningFilm: View {
    @ObservedObject var player: PracticePlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: Practice
    var quoteStart: Double { max(0, player.duration - min(16, player.duration / 4)) }
    private var closing: Bool { player.position >= quoteStart }
    private var quote: String {
        item.id == "glass" ? "Even in a familiar place, a new beginning is possible." :
            "Notice one small thing that changed when you gave it a little time."
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 25, paused: reduceMotion || !player.playing)) { _ in
            let seconds = reduceMotion ? 0 : player.presentationPosition
            if closing {
                leaves(seconds)
            } else if item.id == "glass" {
                kitchen(seconds, fraction: seconds / max(1, quoteStart))
            } else {
                Artwork(.sunrise, phase: seconds / 10)
            }
        }
        // Keep the chapter title reactive to a seek even when the animation
        // clock is paused or Reduce Motion is enabled.
        .overlay {
            if closing {
                Text(quote)
                    .font(.display(26)).foregroundStyle(.white).multilineTextAlignment(.center)
                    .lineSpacing(3).padding(.horizontal, 36).offset(y: -58)
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(closing ? quote : item.title)
        .accessibilityIdentifier(closing ? "story-quote" : "story-scene")
        .accessibilityHint("Double-tap to toggle player controls.")
        .gesture(DragGesture(minimumDistance: 45).onEnded { gesture in
            guard abs(gesture.translation.width) > abs(gesture.translation.height) else { return }
            if gesture.translation.width < 0 && !closing { player.seek(quoteStart) }
            else if gesture.translation.width > 0 && closing { player.seek(0) }
        })
    }

    private func leaves(_ seconds: Double) -> some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(hex: 0x008e4d)))
            for index in 0..<12 {
                let offset = Double(index) * 2.3 + 0.16 * seconds
                let x = (Double(index * 17 % 13) / 13 + 0.15 * sin(offset)) * w
                let y = (Double(index * 47 % 19) / 19 + 0.06 * cos(offset)) * h
                let radius = (0.23 + 0.038 * Double(index % 6)) * w
                var layer = ctx
                layer.translateBy(x: x, y: y)
                layer.rotate(by: .radians(offset * 0.72))
                let rect = CGRect(x: -radius, y: -radius * 0.49, width: radius * 2, height: radius)
                layer.fill(Path(ellipseIn: rect), with: .color(Color(hex: index.isMultiple(of: 3) ? 0x035232 : 0x49d984).opacity(0.79)))
            }
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.15)))
        }.accessibilityHidden(true)
    }

    private func kitchen(_ seconds: Double, fraction: Double) -> some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: w * x, y: h * y) }
            func rect(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> CGRect {
                CGRect(x: w*x, y: h*y, width: w*width, height: h*height)
            }
            func box(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ hex: UInt32, _ opacity: Double = 1) {
                ctx.fill(Path(rect(x,y,width,height)), with: .color(Color(hex: hex).opacity(opacity)))
            }
            func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ hex: UInt32, _ opacity: Double = 1) {
                ctx.fill(Path(ellipseIn: rect(x-rx, y-ry, 2*rx, 2*ry)), with: .color(Color(hex: hex).opacity(opacity)))
            }
            func stroke(_ a: CGPoint, _ b: CGPoint, _ width: CGFloat, _ hex: UInt32, _ opacity: Double = 1) {
                var path = Path()
                path.move(to: a); path.addLine(to: b)
                ctx.stroke(path, with: .color(Color(hex: hex).opacity(opacity)), style: StrokeStyle(lineWidth: width*w, lineCap: .round))
            }
            func polygon(_ vertices: [CGPoint], _ hex: UInt32, _ opacity: Double = 1) {
                var path = Path()
                path.addLines(vertices)
                path.closeSubpath()
                ctx.fill(path, with: .color(Color(hex: hex).opacity(opacity)))
            }
            // A moving sun beyond a window. Ripple highlights lie under it.
            let sunX = 0.19 + 0.65 * fraction
            let sunY = 0.27 - 0.118 * sin(fraction * .pi)
            let sky = Gradient(colors: [Color(hex: 0x499ddb), Color(hex: 0xa1dce3), Color(hex: 0xffe4af)])
            ctx.fill(Path(rect(0,0,1,1)), with: .linearGradient(sky, startPoint: .zero, endPoint: point(0,0.37)))
            oval(sunX,sunY,0.15,0.15*w/h,0xffefb3,0.52)
            oval(sunX,sunY,0.106,0.106*w/h,0xfff5b1)
            for i in 0..<3 {
                let x = ((0.27 * Double(i) + seconds * 0.008).truncatingRemainder(dividingBy: 1.7)) - 0.16
                let y = 0.12 + Double(i) * 0.069
                oval(x,y,0.14,0.014,0xfffcf2,0.79)
                oval(x+0.047,y-0.01,0.063,0.016,0xfffcf2,0.78)
            }
            box(0,0.335,1,0.25,0x2788a4)
            for i in 0..<28 {
                let t = Double(i)
                let y = 0.34 + 0.0065*t
                let x = sunX + sin(t*1.34 + seconds*0.5) * (0.012+t*0.004)
                stroke(point(x-0.041,y),point(x+0.052+0.027*sin(1.85*t + seconds),y),0.005,0xffedb0,0.75)
            }
            for i in 0..<24 {
                let x = Double(i*23%24)/23-0.06
                let y = 0.35 + Double(i * 7 % 24) * 0.007 + 0.002 * sin(seconds + Double(i))
                stroke(point(x,y),point(x+0.03+Double(i%5)*0.02,y),0.005,0x98e4da,0.54)
            }
            // Window trim and the warm wood of the table.
            box(0.054,0,0.036,0.55,0xffe9cc)
            box(0.91,0,0.036,0.55,0xffe9cc)
            box(0,0.535,1,0.021,0xffefdc)
            box(0,0.556,1,0.044,0xc18b60)
            box(0,0.60,1,0.40,0xf3ac6f)
            for i in 0..<14 {
                let y = 0.61 + Double(i) * 0.03
                stroke(point(0,y),point(1,y-0.01),0.003,0xc97b40,0.56)
            }
            let dx = 0.56 * (0.5 - sunX)
            polygon([point(0.11,0.6), point(0.9,0.6), point(0.9+2*dx,1), point(0.11+2*dx,1)],0xffedb0,0.51)
            // Light passes through the glass, casting a blue patch and a curved caustic.
            let projected = 0.51 + dx * 1.7
            polygon([point(0.36,0.711),point(0.65,0.711),point(projected+0.127,0.892),point(projected-0.134,0.892)],0x0573bf,0.46)
            oval(projected,0.891,0.131,0.033,0x0868b5,0.48)
            oval(projected,0.89,0.107,0.021,0x78dcec,0.82)
            oval(projected+0.009,0.889,0.084,0.016,0xffdf90,0.66)
            oval(0.506,0.713,0.158,0.028,0x0f6a98,0.88)
            polygon([point(0.31,0.465),point(0.7,0.465),point(0.658,0.713),point(0.35,0.713)],0x068ed3,0.68)
            polygon([point(0.33,0.567),point(0.68,0.567),point(0.655,0.708),point(0.351,0.708)],0x005fc6,0.63)
            oval(0.505,0.568,0.175,0.024,0x8edcfa,0.87)
            oval(0.505,0.465,0.196,0.029,0xe1fbff,0.98)
            oval(0.505,0.465,0.18,0.023,0x248ab6,0.93)
            stroke(point(0.345,0.495),point(0.37,0.655),0.014,0xffffff,0.75)
            stroke(point(0.657,0.495),point(0.633,0.653),0.008,0xf3ffff,0.53)
            oval(0.526+dx*0.28,0.714,0.085,0.009,0x4af5ff,0.88)
        }.accessibilityLabel("Blue glass casting a shifting patch of light across a table by the sea")
    }
}
