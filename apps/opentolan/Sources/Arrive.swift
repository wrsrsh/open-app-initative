import SwiftUI

struct Arrive: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var path = Arrival()
    @State private var paused = false
    @State private var busy = false
    @FocusState private var focused: Arrival.Step?
    let preview: Bool
    let complete: (String, Bool) -> Void

    var body: some View {
        ZStack {
            switch path.step {
            case .launch:
                Color.ivory.ignoresSafeArea()
                Button("OpenTolan") { advance() }
                    .font(.system(size: 34, weight: .black, design: .rounded))
                    .tracking(-1.8).foregroundStyle(Color.midnight)
                    .accessibilityIdentifier("splash")
                    .task {
                        guard !preview else { return }
                        try? await Task.sleep(for: .milliseconds(950))
                        if !Task.isCancelled && path.step == .launch { advance() }
                    }
            case .orbit:
                Night(orbit: true)
                SkyClock(paused: paused) { t in
                    LittlePlanet(time: t).frame(maxWidth: 250)
                }
                VStack {
                    HStack {
                        Button("Skip") { advance() }.accessibilityIdentifier("skip")
                        Spacer()
                        pauseButton
                    }.font(.callout).padding(.horizontal, 20).padding(.top, 8)
                    Spacer()
                    next.padding(.bottom, 32)
                }
            case .name, .phone, .code, .age:
                Night()
                introduction.id(path.step)
            default:
                reveal.id(path.step)
            }
        }
        .foregroundStyle(.white)
        .preferredColorScheme(path.step == .launch ? .light : .dark)
        .animation(reduce ? nil : .easeInOut(duration: 0.32), value: path.step)
        .onChange(of: phase) { _, phase in
            if phase == .background { focused = nil }
        }
    }

    private var pauseButton: some View {
        Button {
            paused.toggle()
        } label: {
            Image(systemName: paused ? "play.fill" : "pause.fill")
                .frame(width: 42, height: 42).background(.white.opacity(0.09), in: Circle())
        }
        .accessibilityLabel(paused ? "Resume" : "Pause").accessibilityIdentifier("motion")
    }

    private func advance() {
        guard !busy else { return }
        if path.step == .ready {
            complete(path.displayName, false)
        } else if path.step == .orbit && !reduce {
            busy = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(preview ? 1600 : 650))
                busy = false
                if path.step == .orbit { path.forward() }
            }
        } else {
            if path.forward() { focused = nil }
        }
    }

    private var next: some View {
        Button(action: advance) {
            ZStack {
                Circle().fill(Color.white)
                if busy {
                    ProgressView().tint(Color.midnight).scaleEffect(1.2)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(Color.midnight.opacity(path.valid ? 1 : 0.36))
                }
            }
            .frame(width: 78, height: 78)
        }
        .disabled(!path.valid || busy)
        .accessibilityIdentifier("continue").accessibilityLabel("Continue")
    }

    private var heading: String {
        switch path.step {
        case .name: "What’s your name?"
        case .phone: "Try an example\nphone number"
        case .code: "Enter the 6 digit\npractice code"
        default: "How old are you?"
        }
    }

    private var introduction: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    focused = nil
                    path.back()
                } label: {
                    Image(systemName: "chevron.left").font(.title3.bold()).frame(width: 44, height: 44)
                }.accessibilityLabel("Back").accessibilityIdentifier("back")
                Spacer()
            }.padding(.leading, 10)
            Text(heading).font(.system(size: 27, weight: .bold))
                .multilineTextAlignment(.center).frame(minHeight: 64)
                .padding(.top, path.step == .age ? 0 : 18)
                .accessibilityIdentifier("intro.title")
            if path.step == .age {
                Spacer()
                PracticeAgeWheel(age: $path.age)
                    .frame(maxWidth: .infinity)
                    .frame(height: 216)
                Text(path.error ?? "For this practice profile only. Your age is never saved.")
                    .font(.footnote).foregroundStyle(.white.opacity(0.74))
                    .multilineTextAlignment(.center).padding(.horizontal)
            } else {
                Group {
                    switch path.step {
                    case .name:
                        TextField("Name", text: $path.name)
                            .textInputAutocapitalization(.words).submitLabel(.next)
                            .accessibilityIdentifier("name")
                    case .phone:
                        TextField("Phone number", text: $path.phone)
                            .keyboardType(.numberPad)
                            .onChange(of: path.phone) { _, _ in path.phone = path.digits; path.tried = false }
                            .accessibilityIdentifier("example")
                    default:
                        TextField("Verification Code", text: $path.code)
                            .keyboardType(.numberPad)
                            .onChange(of: path.code) { _, value in
                                path.code = String(value.filter { $0.isASCII && $0.isNumber }.prefix(6))
                                path.tried = false
                            }.accessibilityIdentifier("code")
                    }
                }
                .focused($focused, equals: path.step)
                .onSubmit { if path.valid { advance() } }
                .autocorrectionDisabled()
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Color.midnight).tint(Color.midnight)
                .multilineTextAlignment(.center)
                .frame(height: 55)
                .background(Color.orbit(0xf2eff4), in: RoundedRectangle(cornerRadius: 8))
                .environment(\.colorScheme, .light)
                .padding(.horizontal, 31).padding(.top, 47)
                .task {
                    guard path.step == .phone else { return }
                    try? await Task.sleep(for: .milliseconds(380))
                    if !Task.isCancelled && path.step == .phone { focused = .phone }
                }
                help.padding(.horizontal, 27).padding(.top, 15)
            }
            Spacer(minLength: 12)
            next.padding(.bottom, focused == nil ? 40 : 32)
        }
    }

    @ViewBuilder private var help: some View {
        VStack(spacing: 7) {
            if let error = path.error {
                Text(error).foregroundStyle(.yellow).accessibilityIdentifier("entry.error")
            }
            switch path.step {
            case .name:
                Text("Choose a nickname for this offline example.\nYour profile stays on this device.")
            case .phone:
                Text("Use this fictional number. No SMS will be sent.")
                Button("Use (202) 555-0143") { path.phone = Arrival.example }
                    .font(.callout.bold()).accessibilityIdentifier("use.example")
            default:
                Text("This code works only with (202) 555-0143.")
                Button("Use practice code 471209") {
                    path.code = Arrival.verification
                    focused = .code
                }
                    .font(.callout.bold()).accessibilityIdentifier("use.code")
            }
        }
        .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.83))
    }

    private var caption: String {
        switch path.step {
        case .greeting: "Meet Mica, a little moth\nwho collects stories."
        case .gathering: "Each story lights up\na corner of the night."
        case .unveiling: "Here’s a spark to start yours."
        case .prism: "A little closer…"
        default: "Say hello"
        }
    }

    private var reveal: some View {
        ZStack {
            LinearGradient(colors: [.midnight, Color.orbit(0x293859), .midnight], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            SmallLightsBackground(step: path.step)
            SkyClock(paused: paused) { t in
                GeometryReader { g in
                    let w = g.size.width, h = g.size.height
                    switch path.step {
                    case .greeting:
                        Mica(time: t, speaking: true).frame(width: min(w * 1.35, h * 0.69))
                            .position(x: w / 2, y: h * 0.45)
                    case .gathering:
                        StarPrism(time: t, pink: false).frame(width: min(w * 1.53, h * 0.83))
                            .position(x: w * 0.96, y: h * 0.22)
                        GuidingLight(time: t)
                        Mica(time: t).frame(width: min(w * 0.22, h * 0.17))
                            .position(x: w * 0.235, y: h * 0.69)
                    case .unveiling:
                        StarPrism(time: t, pink: true).frame(width: min(w * 1.90, h))
                            .position(x: w * 0.52, y: h * 0.26)
                        Mica(time: t).padding(7).frame(width: w * 0.38)
                            .background(.white, in: RoundedRectangle(cornerRadius: 19))
                            .position(x: w / 2, y: h * 0.49)
                    default:
                        StarPrism(time: t, pink: path.step == .prism).frame(width: w * 0.88)
                            .position(x: w / 2, y: h * 0.35)
                    }
                }.allowsHitTesting(false)
            }
            VStack(spacing: 20) {
                HStack {
                    Button("Replay intro", systemImage: "chevron.left") {
                        path.step = .greeting
                    }.font(.subheadline).accessibilityIdentifier("replay")
                    Spacer()
                    pauseButton
                }.padding(.horizontal)
                Spacer()
                Text(caption).font(.system(size: 22, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center).shadow(radius: 7)
                    .accessibilityIdentifier("arrival.\(path.step.rawValue)")
                if path.step == .ready {
                    HStack {
                        Button("Type instead", systemImage: "bubble.left") { complete(path.displayName, false) }
                            .accessibilityIdentifier("start.text")
                        Spacer()
                        Button("Tap to talk", systemImage: "mic.fill") { complete(path.displayName, true) }
                            .padding().background(.white, in: Capsule())
                            .foregroundStyle(Color.midnight)
                            .accessibilityIdentifier("start.talk")
                    }.padding(.horizontal, 25).padding(.bottom, 18)
                } else {
                    next.padding(.bottom, 27)
                }
            }
        }
    }
}

private struct GuidingLight: View {
    let time: Double
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let launch = CGPoint(x: w * 0.29, y: h * 0.68)
            let turn = CGPoint(x: w * 0.73, y: h * 0.49)
            let end = CGPoint(x: w * 0.40, y: h * 0.35)
            var path = Path()
            path.move(to: launch)
            path.addLine(to: turn)
            path.addLine(to: end)
            let pulse = (time / 2.8).truncatingRemainder(dividingBy: 1)
            context.stroke(path, with: .linearGradient(
                Gradient(colors: [.cyan.opacity(0.2), .white, .cyan]),
                startPoint: launch, endPoint: end),
                style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            for j in 0...11 {
                let progress = pulse - Double(j) * 0.012
                guard progress >= 0 else { continue }
                let first = progress <= 0.57
                let start = first ? launch : turn
                let stop = first ? turn : end
                let t = first ? progress / 0.57 : (progress - 0.57) / 0.43
                let x = start.x + (stop.x - start.x) * t
                let y = start.y + (stop.y - start.y) * t
                let diameter = Double(14 - j)
                let box = CGRect(x: x - diameter / 2, y: y - diameter / 2,
                                 width: diameter, height: diameter)
                context.fill(Path(ellipseIn: box), with: .color(.white.opacity(Double(12 - j) / 12)))
            }
        }
        .shadow(color: .cyan, radius: 8)
        .accessibilityHidden(true)
    }
}

private struct SmallLightsBackground: View {
    var step: Arrival.Step
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            if step.rawValue < Arrival.Step.prism.rawValue {
                let wide = step == .gathering || step == .unveiling
                Canvas { c, size in
                    for i in 0..<2600 {
                        let x = (sin(Double(i * 77)) * 0.5 + 0.5) * size.width
                        let row = cos(Double(i * 39)) * 0.5 + 0.5
                        let y = size.height * (wide ? 0.42 + row * 0.31 : row * 0.48)
                        let d = CGFloat(i % 6 + 3)
                        c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)),
                               with: .color(Color(hue: Double(i % 64) / 64, saturation: 0.82, brightness: 0.86).opacity(0.40)))
                    }
                }.blur(radius: 2.2).drawingGroup()
                Ellipse().fill(Color.orbit(wide ? 0x09253c : 0x23efed))
                    .frame(width: 2.4 * w, height: h * (wide ? 0.54 : 0.36))
                    .shadow(color: .cyan.opacity(wide ? 0.50 : 0.9), radius: 10, y: -7)
                    .position(x: w / 2, y: h * 0.99)
            } else {
                Ellipse().fill(Color.orbit(0x95a2ff)).blur(radius: 19)
                    .frame(width: w * 0.53, height: 25).position(x: w / 2, y: h * 0.77)
            }
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}
