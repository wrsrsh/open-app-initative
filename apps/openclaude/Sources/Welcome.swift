import SwiftUI

enum Clay {
    static let coral = Color(red: 0.83, green: 0.455, blue: 0.315)
    private static func tone(_ day: Int, _ night: Int) -> Color {
        Color(uiColor: UIColor { trait in
            let rgb = trait.userInterfaceStyle == .dark ? night : day
            return UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
    static let paper = tone(0xfaf9f6, 0x242423)
    static let card = tone(0xfffefc, 0x30302e)
    static let bubble = tone(0xf0efe9, 0x373733)
    static let ink = tone(0x292824, 0xf3f1eb)
    static let quiet = tone(0x74736e, 0xb6b3aa)
    static let inverted = tone(0x1e1d1b, 0xfaf9f6)
}

struct ClayBurst: View {
    var body: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            let mid = CGPoint(x: size.width / 2, y: size.height / 2)
            for i in 0..<13 {
                let angle = Double(i) * 2 * Double.pi / 13
                let length = radius * (i % 3 == 0 ? 0.82 : 0.94)
                var line = Path()
                line.move(to: mid)
                line.addLine(to: CGPoint(x: mid.x + cos(angle) * length, y: mid.y + sin(angle) * length))
                context.stroke(line, with: .color(Clay.coral), style: .init(lineWidth: radius * 0.15, lineCap: .round))
            }
        }.accessibilityHidden(true)
    }
}

/// Scalable line art for the private workspace introduction.
private struct WelcomeSketch: View {
    var body: some View {
        Canvas { context, size in
            let factor = min(size.width, size.height) / 160
            context.translateBy(x: (size.width - 160 * factor) / 2, y: (size.height - 160 * factor) / 2)
            context.scaleBy(x: factor, y: factor)
            var outline = Path()
            outline.move(to: CGPoint(x: 146, y: 11))
            outline.addCurve(to: CGPoint(x: 121, y: 36), control1: .init(x: 126, y: 15), control2: .init(x: 126, y: 24))
            outline.addCurve(to: CGPoint(x: 109, y: 56), control1: .init(x: 117, y: 47), control2: .init(x: 100, y: 45))
            outline.addCurve(to: CGPoint(x: 125, y: 95), control1: .init(x: 122, y: 68), control2: .init(x: 100, y: 83))
            outline.addCurve(to: CGPoint(x: 119, y: 147), control1: .init(x: 154, y: 108), control2: .init(x: 146, y: 140))
            outline.addCurve(to: CGPoint(x: 58, y: 124), control1: .init(x: 89, y: 151), control2: .init(x: 50, y: 149))
            outline.addCurve(to: CGPoint(x: 78, y: 42), control1: .init(x: 69, y: 92), control2: .init(x: 77, y: 87))
            outline.move(to: CGPoint(x: 69, y: 78))
            outline.addCurve(to: CGPoint(x: 42, y: 77), control1: .init(x: 44, y: 50), control2: .init(x: 25, y: 109))
            outline.addCurve(to: CGPoint(x: 61, y: 51), control1: .init(x: 50, y: 57), control2: .init(x: 67, y: 43))
            for i in 0...2 {
                let x = 61 - CGFloat(i * 11)
                outline.move(to: .init(x: x - 20, y: 76))
                outline.addCurve(to: .init(x: x, y: 51), control1: .init(x: x - 14, y: 51), control2: .init(x: x - 4, y: 44))
                outline.addQuadCurve(to: .init(x: x - 5, y: 65), control: .init(x: x + 4, y: 53))
            }
            outline.move(to: .init(x: 71, y: 70))
            outline.addCurve(to: .init(x: 70, y: 70), control1: .init(x: 88, y: 44), control2: .init(x: 116, y: 71))
            outline.addCurve(to: .init(x: 68, y: 94), control1: .init(x: 42, y: 66), control2: .init(x: 39, y: 97))
            outline.addCurve(to: .init(x: 49, y: 91), control1: .init(x: 76, y: 80), control2: .init(x: 65, y: 58))
            context.stroke(outline, with: .color(Clay.ink), style: .init(lineWidth: 4.3, lineCap: .round, lineJoin: .round))
            context.fill(Path(ellipseIn: .init(x: 55, y: 14, width: 34, height: 34)), with: .color(Clay.coral))
        }.accessibilityHidden(true)
    }
}

struct WelcomePage: View {
    @EnvironmentObject private var desk: ChatDesk
    @State private var profile = false
    @State private var localName = ""
    @FocusState private var editing: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                ClayBurst().frame(width: 25, height: 25)
                Text("OpenClaude").font(.system(size: 26, weight: .semibold, design: .serif))
            }.padding(.top, 20)
            Spacer(minLength: 10)
            WelcomeSketch().frame(maxWidth: 220, minHeight: 86, maxHeight: 210)
            Spacer(minLength: 12)
            Text("A space for problem solvers")
                .font(.system(size: 29, design: .serif)).minimumScaleFactor(0.74).lineLimit(1)
                .padding(.bottom, 28)
            if !profile {
                Button { desk.start(examples: true) } label: {
                    Text("Explore the demo workspace").font(.body.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 52).foregroundStyle(Clay.paper)
                        .background(Clay.inverted, in: Capsule())
                }.accessibilityIdentifier("welcome.demo")
                Button { profile = true; editing = true } label: {
                    Text("Create a local profile").font(.body.weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Clay.card, in: Capsule()).overlay(Capsule().stroke(.primary.opacity(0.12)))
                }.accessibilityIdentifier("welcome.profile").padding(.top, 12)
            } else {
                HStack {
                    Button { profile = false; localName = ""; editing = false } label: {
                        Image(systemName: "chevron.left").frame(width: 42, height: 42)
                    }.accessibilityLabel("Back").accessibilityIdentifier("welcome.back")
                    TextField("Local display name", text: $localName)
                        .focused($editing).multilineTextAlignment(.center).textInputAutocapitalization(.words)
                        .autocorrectionDisabled().submitLabel(.done).onSubmit { editing = false }
                        .accessibilityIdentifier("welcome.name")
                    Button {
                        desk.start(examples: false)
                        desk.renameProfile(localName)
                    } label: {
                        Image(systemName: "arrow.right").frame(width: 42, height: 42)
                            .foregroundStyle(Clay.card).background(Clay.inverted, in: Circle())
                    }.disabled(localName.trimmed.isEmpty)
                        .accessibilityLabel("Create profile").accessibilityIdentifier("welcome.create")
                }.padding(4).background(Clay.card, in: Capsule()).overlay(Capsule().stroke(.primary.opacity(0.12)))
            }
            Text("Independent offline app. Chats stay on this device. No account, email or password required.")
                .font(.system(size: 13)).foregroundStyle(Clay.quiet).multilineTextAlignment(.center)
                .padding(.vertical, 18).onTapGesture { editing = false }
        }
        .padding(.horizontal, 24).frame(maxWidth: 580).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Clay.paper.ignoresSafeArea()).foregroundStyle(Clay.ink)
        .contentShape(Rectangle())
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { editing = false }.accessibilityIdentifier("welcome.done")
            }
        }
    }
}
