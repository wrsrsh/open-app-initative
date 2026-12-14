import SwiftUI

struct Arrive: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @State private var path = Arrival()
    @State private var reel = MicaReel()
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
                SkyClock(paused: reel.paused) { t in
                    LittlePlanet(time: reduce ? 0 : reel.elapsed(at: t)).frame(maxWidth: 250)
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
        .onAppear { reel.setInactive(phase != .active, at: Date.timeIntervalSinceReferenceDate) }
        .onChange(of: phase) { _, phase in
            reel.setInactive(phase != .active, at: Date.timeIntervalSinceReferenceDate)
            if phase == .background { focused = nil }
        }
    }

    private var pauseButton: some View {
        Button {
            reel.hold(!reel.paused, at: Date.timeIntervalSinceReferenceDate)
        } label: {
            Image(systemName: reel.paused ? "play.fill" : "pause.fill")
                .frame(width: 42, height: 42).background(.white.opacity(0.09), in: Circle())
        }
        .accessibilityLabel(reel.paused ? "Resume" : "Pause").accessibilityIdentifier("motion")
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
                            .keyboardType(.phonePad)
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
                .padding(.horizontal, 33).padding(.top, path.step == .code ? 62 : 47)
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
            ZStack {
                NightStage(step: path.step)
                SkyClock(paused: reel.paused) { timestamp in
                    let t = reduce ? 0 : reel.elapsed(at: timestamp)
                    cast(at: t)
                }
                stageControls
            }
            .clipped()
            .ignoresSafeArea()
            VStack {
                HStack {
                    if path.step != .greeting {
                        Button("Replay intro", systemImage: "chevron.left") {
                            reel.rewind(at: Date.timeIntervalSinceReferenceDate)
                            path.step = .greeting
                        }
                        .font(.subheadline).accessibilityIdentifier("replay")
                        .padding(.horizontal, 9).frame(minHeight: 44)
                        .background(.black.opacity(path.step == .unveiling ? 0.24 : 0), in: Capsule())
                    }
                    Spacer()
                    pauseButton.background(.black.opacity(0.22), in: Circle())
                }.padding(.horizontal, 17)
                Spacer()
                if path.step == .ready { talkChoices.padding(.horizontal, 24).padding(.bottom, 21) }
            }
        }
    }

    private func cast(at t: Double) -> some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            switch path.step {
            case .greeting:
                Mica(time: t, speaking: true, hovering: true)
                    .frame(width: min(w * 1.08, h * 0.515), height: h * 0.78)
                    .position(x: w / 2, y: h * 0.522)
                    .allowsHitTesting(false)
            case .gathering:
                StarPrism(time: t, pink: false).frame(width: min(w * 1.68, h * 0.87))
                    .position(x: w * 1.03, y: h * 0.231)
                    .allowsHitTesting(false)
                GuidingLight(time: t).allowsHitTesting(false)
                Mica(time: t, hovering: true)
                    .frame(width: min(w * 0.16, h * 0.087), height: h * 0.116)
                    .position(x: w * 0.265, y: h * 0.681)
                    .allowsHitTesting(false)
            case .unveiling:
                StarPrism(time: t, pink: true)
                    .frame(width: min(w * 1.93, h * 1.06))
                    .position(x: w * 0.52, y: h * 0.266)
                    .allowsHitTesting(false)
                Mica(time: t, hovering: true, salute: true)
                    .padding(.top, 8).frame(width: w * 0.36, height: min(w * 0.47, h * 0.26))
                    .background(.white, in: RoundedRectangle(cornerRadius: 17))
                    .shadow(color: .purple.opacity(0.27), radius: 12, y: 4)
                    .accessibilityLabel(caption).accessibilityIdentifier("arrival.\(path.step.rawValue)")
                    .position(x: w * 0.525, y: h * 0.487)
            default:
                let width = min(w * 0.90, h * 0.465)
                TurningCrystal(time: t, pink: path.step == .prism, story: $reel)
                    .frame(width: width, height: width / 0.92)
                    .position(x: w / 2, y: h * 0.361)
            }
        }
    }

    private var stageControls: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            if path.step == .greeting || path.step == .gathering {
                Text(caption)
                    .font(.system(size: 22, weight: .medium, design: .rounded))
                    .multilineTextAlignment(.center).minimumScaleFactor(0.78)
                    .lineLimit(2).frame(width: w * 0.88)
                    .shadow(color: .black, radius: 3, y: 1)
                    .shadow(color: .black.opacity(0.42), radius: 6)
                    .accessibilityIdentifier("arrival.\(path.step.rawValue)")
                    .position(x: w / 2, y: h * (path.step == .greeting ? 0.726 : 0.781))
            } else if path.step == .prism {
                Label("Drag to turn", systemImage: "arrow.left.and.right")
                    .foregroundStyle(.white.opacity(0.78)).font(.subheadline)
                    .accessibilityIdentifier("arrival.\(path.step.rawValue)")
                    .position(x: w / 2, y: h * 0.705)
            }
            if path.step != .ready {
                Button(action: advance) {
                    Image(systemName: "arrow.right")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 50, height: 50)
                        .background(.black.opacity(0.25), in: Circle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("continue").accessibilityLabel("Continue")
                .position(x: w * 0.845, y: h * (path.step == .unveiling ? 0.497 : 0.881))
            }
        }
    }

    private var talkChoices: some View {
        HStack(alignment: .bottom) {
            Button("Type instead", systemImage: "bubble.left") { complete(path.displayName, false) }
                .accessibilityIdentifier("start.text").frame(minHeight: 52)
            Spacer()
            Image(systemName: "sparkles")
                .foregroundStyle(.white.opacity(0.55)).frame(height: 52)
                .accessibilityLabel(caption)
                .accessibilityIdentifier("arrival.\(path.step.rawValue)")
            Spacer()
            Button { complete(path.displayName, true) } label: {
                VStack(alignment: .trailing, spacing: 5) {
                    Text("Tap to talk").font(.headline).foregroundStyle(Color.midnight)
                        .padding(.vertical, 30).padding(.horizontal, 24)
                        .background(.white, in: RoundedRectangle(cornerRadius: 35))
                        .rotationEffect(.degrees(7))
                    Image(systemName: "arrowtriangle.down.fill").padding(.trailing, 20)
                    Image(systemName: "mic.fill").font(.system(size: 27))
                        .frame(width: 52, height: 52)
                }
            }
            .accessibilityLabel("Tap to talk").accessibilityIdentifier("start.talk")
        }
        .buttonStyle(.plain)
    }
}

private struct GuidingLight: View {
    let time: Double
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let launch = CGPoint(x: w * 0.31, y: h * 0.728)
            let turn = CGPoint(x: w * 0.74, y: h * 0.523)
            let end = CGPoint(x: w * 0.475, y: h * 0.416)
            var path = Path()
            path.move(to: launch)
            path.addLine(to: turn)
            path.addLine(to: end)
            let pulse = (time / 2.8).truncatingRemainder(dividingBy: 1)
            context.stroke(path, with: .linearGradient(
                Gradient(colors: [.white, .white, .cyan.opacity(0.72)]),
                startPoint: launch, endPoint: end),
                style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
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
