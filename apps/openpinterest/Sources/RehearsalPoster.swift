import SwiftUI

/// Original two-ink gig poster. The static lettering is drawn separately so
/// the loops, spindle and meter can animate without re-laying out the type.
struct RehearsalPoster: View {
    let clock: PosterClock
    let animate: Bool

    var body: some View {
        ZStack {
            Color.black
            GeometryReader { geo in
                let unit = min(geo.size.width / 360, geo.size.height / 620)
                ZStack {
                    RehearsalPrint()
                    TimelineView(.animation(minimumInterval: 1.0 / 24, paused: !animate || clock.paused)) { tick in
                        RehearsalMotion(phase: animate ? clock.progress(at: tick.date) : 0)
                    }
                }
                .frame(width: 360 * unit, height: 620 * unit)
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Find your rhythm. A monochrome music poster with a spinning record and a pulsing meter.")
    }
}

private struct RehearsalPrint: View {
    private enum Face {
        case headline, stamp, serif, script, italic, type, thin
        var font: Font {
            switch self {
            case .headline: .system(size: 42, weight: .black)
            case .stamp: .system(size: 42, weight: .bold, design: .rounded)
            case .serif, .script: .system(size: 42, weight: .semibold, design: .serif)
            case .italic: .system(size: 42, weight: .semibold)
            case .type: .system(size: 42, weight: .semibold, design: .monospaced)
            case .thin: .system(size: 42, weight: .light)
            }
        }
    }

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 360, y: size.height / 620)
            let paper = Color(pin: 0x09090B)
            let chalk = Color(pin: 0xF6F0EB)
            let chalkRose = Color(pin: 0xDBA2A6)
            context.fill(Path(CGRect(x: 0, y: 0, width: 360, height: 620)), with: .color(paper))

            func letter(_ title: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                        _ face: Face, _ angle: Double = 0, _ alpha: Double = 0.95) {
                var ink = context
                ink.translateBy(x: x, y: y)
                ink.rotate(by: .degrees(angle))
                let letters = Text(verbatim: title).font(face.font)
                let slanted = face == .script || face == .italic
                var type = ink.resolve(slanted ? letters.italic() : letters)
                let bounds = type.measure(in: CGSize(width: 4096, height: 180))
                guard bounds.width > 0 && bounds.height > 0 else { return }
                type.shading = .color((face == .italic ? chalkRose : chalk).opacity(alpha))
                ink.scaleBy(x: w / bounds.width, y: h / bounds.height)
                ink.draw(type, at: .zero, anchor: .center)
            }
            func line(_ a: CGPoint, _ b: CGPoint, _ weight: CGFloat = 1, _ alpha: Double = 0.66) {
                var path = Path()
                path.move(to: a)
                path.addLine(to: b)
                context.stroke(path, with: .color(chalk.opacity(alpha)), lineWidth: weight)
            }
            func ring(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ alpha: Double, _ width: CGFloat = 1) {
                let rect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
                context.stroke(Path(ellipseIn: rect), with: .color(chalk.opacity(alpha)), lineWidth: width)
            }
            func frame(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat = 4) {
                let path = Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius)
                context.stroke(path, with: .color(chalk.opacity(0.79)), lineWidth: 1.05)
            }
            func spark(_ x: CGFloat, _ y: CGFloat, _ length: CGFloat, _ rays: Int) {
                for index in 0..<rays {
                    let angle = CGFloat(index) * .pi / CGFloat(rays)
                    let r = index.isMultiple(of: 2) ? length : length * 0.46
                    let dx = cos(angle) * r, dy = sin(angle) * r
                    line(CGPoint(x: x - dx, y: y - dy), CGPoint(x: x + dx, y: y + dy), 0.85)
                }
            }

            letter("WAKE THE", 55, 16, 94, 26, .headline, -4)
            letter("NEIGHBORS", 55, 41, 97, 33, .headline, -4)
            letter("a radio for the restless", 57, 67, 98, 12, .italic, -11)
            letter("LOW POWER FM   /   93.6", 59, 81, 93, 10, .type, -11, 0.72)
            for r in stride(from: CGFloat(17), through: 48, by: 2.9) { ring(163, 55, r, 0.26, 0.55) }
            ring(163, 55, 49, 0.96, 1.5)
            ring(163, 55, 15, 0.86, 1.4)
            ring(163, 55, 2, 1, 1.5)
            spark(110, 9, 7, 4)
            frame(220, 10, 124, 46, 9)
            letter("PLEASE REWIND", 282, 24, 106, 17, .type)
            letter("before returning", 282, 43, 101, 20, .script)
            letter("FOR THE RECORD", 272, 80, 116, 27, .thin, -7)
            letter("I WAS HERE", 283, 101, 113, 23, .headline, -7)
            spark(345, 68, 12, 6)

            letter("FREQUENCY", 14, 170, 142, 24, .italic, -90)
            letter("SIDE", 54, 112, 46, 27, .stamp)
            letter("B", 54, 153, 43, 69, .serif)
            letter("TAKE   04", 54, 190, 47, 12, .type, 0, 0.8)
            letter("an after-hours session", 148, 123, 126, 19, .script, 5)
            frame(85, 143, 118, 69)
            frame(91, 149, 106, 42)
            ring(114, 169, 12, 0.87)
            ring(175, 169, 12, 0.87)
            frame(132, 163, 25, 12, 1)
            for j in 0..<9 {
                let x = CGFloat(104 + j * 10)
                line(CGPoint(x: x, y: 197), CGPoint(x: x, y: 205), 0.85)
            }
            letter("THE", 277, 131, 119, 29, .thin)
            letter("NIGHT", 276, 163, 124, 49, .headline)
            letter("SHIFT", 277, 200, 114, 35, .stamp)
            spark(345, 150, 11, 4)
            spark(342, 209, 14, 7)
            letter("Eight bars", 118, 239, 154, 39, .script, -5)
            letter("START OVER", 275, 239, 122, 24, .type, 5)
            line(CGPoint(x: 28, y: 269), CGPoint(x: 329, y: 250), 1.3)

            // A hand-set title with a loose stack of pen loops and a dial.
            for j in 0..<6 {
                var pen = context
                pen.translateBy(x: 69, y: 318)
                pen.rotate(by: .degrees(Double(j) * 27))
                pen.stroke(Path(ellipseIn: CGRect(x: -54, y: -19, width: 108, height: 38)),
                           with: .color(chalk.opacity(0.64)), lineWidth: 0.8)
            }
            ring(69, 318, 5, 1)
            letter("FIND YOUR", 211, 284, 157, 33, .headline, -5)
            letter("RHYTHM", 214, 327, 174, 65, .headline, -5)
            letter("and keep it close.", 219, 362, 165, 21, .italic, -5)
            letter("S T E R E O", 338, 313, 89, 21, .type, 90)
            spark(314, 283, 12, 4)
            spark(20, 374, 11, 6)
            letter("SLIP  •  CUE  •  PLAY", 81, 387, 123, 13, .type)
            frame(13, 398, 137, 65, 3)
            letter("NO SECOND TAKE", 243, 394, 155, 26, .serif, 3)
            letter("Live from the floor", 248, 423, 166, 26, .script, 3)
            letter("OPEN TILL SUNRISE", 251, 451, 174, 21, .type, 3, 0.8)
            spark(340, 383, 9, 8)
            ring(57, 513, 38, 0.8)
            ring(57, 513, 31, 0.5)
            letter("33⅓", 57, 509, 44, 27, .headline)
            letter("RPM", 57, 528, 27, 10, .type)
            letter("ONE MORE", 187, 491, 147, 40, .headline, -4)
            letter("SONG", 191, 527, 142, 48, .italic, -4)
            letter("04 / 08", 317, 509, 67, 34, .thin)
            letter("PRESS PLAY   •   START AGAIN", 115, 576, 201, 20, .type)
            for i in 0..<51 {
                let x = CGFloat(227) + CGFloat(i) * 2.2
                let thick: CGFloat = i.isMultiple(of: 3) ? 1.8 : 0.6
                line(CGPoint(x: x, y: 561), CGPoint(x: x, y: 595), thick)
            }
        }
    }
}

private struct RehearsalMotion: View {
    let phase: Double

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 360, y: size.height / 620)
            let paper = Color(pin: 0xF6F0EB)
            let rose = Color(pin: 0xDF979E)
            func wheel(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ turns: Double, _ spokes: Int) {
                var pen = context
                pen.translateBy(x: x, y: y)
                pen.rotate(by: .degrees(360 * phase * turns))
                for _ in 0..<spokes {
                    var path = Path()
                    path.move(to: CGPoint(x: radius * 0.37, y: 0))
                    path.addLine(to: CGPoint(x: radius, y: 0))
                    pen.stroke(path, with: .color(paper.opacity(0.82)), lineWidth: 1.4)
                    pen.rotate(by: .degrees(360 / Double(spokes)))
                }
            }
            wheel(114, 169, 10, 4, 5)
            wheel(175, 169, 10, 4, 5)
            wheel(163, 55, 13, 8, 3)
            var glint = context
            glint.translateBy(x: 163, y: 55)
            glint.rotate(by: .degrees(360 * phase * 8))
            for i in 0..<4 {
                var arc = Path()
                arc.addArc(center: .zero, radius: CGFloat(22 + 6 * i),
                           startAngle: .degrees(0), endAngle: .degrees(22 + Double(i) * 5), clockwise: false)
                glint.stroke(arc, with: .color(paper.opacity(0.82)), lineWidth: 1.1)
            }
            for lane in 0..<12 {
                let level = PosterClock.level(lane, phase: phase)
                for row in 0..<8 {
                    let r = CGRect(x: 20 + lane * 10, y: 453 - row * 7, width: 8, height: 4)
                    let lit = Double(row) < level * 8
                    context.fill(Path(r), with: .color((row > 5 ? rose : paper).opacity(lit ? 0.96 : 0.13)))
                }
            }
            let spark = 3 + 5 * PosterClock.level(0, phase: phase)
            context.fill(Path(ellipseIn: CGRect(x: 69 - spark, y: 318 - spark, width: 2 * spark, height: 2 * spark)),
                         with: .color(rose))
        }
    }
}

struct PosterScrubber: View {
    @Binding var clock: PosterClock
    let active: Bool
    let id: String

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !active || clock.paused)) { tick in
            let amount = clock.progress(at: tick.date)
            GeometryReader { geo in
                let width = max(1, geo.size.width)
                let end = width * amount
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.35)).frame(height: 3)
                    Capsule().fill(.white).frame(width: end, height: 3)
                    Circle().fill(.white).frame(width: 8, height: 8)
                        .offset(x: min(width - 8, max(0, end - 4)))
                }
                .frame(width: width, height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    clock.seek(value.location.x / width)
                })
            }
            .frame(height: 36)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Poster position")
            .accessibilityValue(Text(verbatim: "\(Int((amount * 100).rounded()))%"))
            .accessibilityIdentifier("watch-progress-" + id)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: clock.seek(amount + 0.0625)
                case .decrement: clock.seek(amount - 0.0625)
                @unknown default: break
                }
            }
        }
    }
}
