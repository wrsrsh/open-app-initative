import SwiftUI

struct Arrive: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var textSize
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
                    .frame(minHeight: 48).contentShape(Rectangle())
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
                        Button {
                            if !busy { path.forward() }
                        } label: {
                            Text("Skip").frame(minWidth: 60, minHeight: 48).contentShape(Rectangle())
                        }
                        .disabled(busy).accessibilityIdentifier("skip")
                        Spacer()
                        pauseButton
                    }.font(.callout).padding(.horizontal, 20).padding(.top, 8)
                    Spacer()
                    continueButton(side: 78).padding(.bottom, 32)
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
                .frame(width: 48, height: 48).background(.white.opacity(0.12), in: Circle())
                .contentShape(Rectangle())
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

    private func continueButton(side: Double) -> some View {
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
            .frame(width: side, height: side).contentShape(Circle())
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
        GeometryReader { proxy in
            let layout = ArrivalLayout(width: proxy.size.width, height: proxy.size.height,
                                       largeText: textSize.isAccessibilitySize, editing: focused != nil)
            VStack(spacing: 0) {
                ScrollViewReader { reader in
                    ScrollView {
                        introductionForm(layout)
                            .frame(maxWidth: 640, minHeight: layout.formHeight, alignment: .top)
                            .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDismissesKeyboard(.interactively)
                    .onChange(of: path.error) { _, error in
                        if error != nil { reader.scrollTo("entry.help", anchor: .bottom) }
                    }
                    .onChange(of: layout.formHeight) { _, _ in
                        if layout.compact && focused != nil {
                            reader.scrollTo("entry.field", anchor: .center)
                        }
                    }
                }
                continueButton(side: layout.continueSide)
                    .padding(.bottom, layout.bottomGap)
            }
        }
    }

    private func introductionForm(_ layout: ArrivalLayout) -> some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    focused = nil
                    path.back()
                } label: {
                    Image(systemName: "chevron.left").font(.title3.bold())
                        .frame(width: 48, height: 48).contentShape(Rectangle())
                }.accessibilityLabel("Back").accessibilityIdentifier("back")
                Spacer()
            }.padding(.leading, 10)
            Text(heading)
                .font(.system(.title, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(minHeight: layout.compact ? 36 : 64)
                .padding(.horizontal, 12)
                .padding(.top, path.step == .age ? 0 : layout.headingGap)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("intro.title")
            if path.step == .age {
                Spacer(minLength: 3)
                PracticeAgeWheel(age: $path.age)
                    .frame(maxWidth: .infinity)
                    .frame(height: layout.wheelHeight)
                Text(path.error ?? "For this practice profile only. Your age is never saved.")
                    .font(.footnote).foregroundStyle(.white.opacity(0.80))
                    .multilineTextAlignment(.center).padding(.horizontal)
                    .id("entry.help")
            } else {
                entryField
                    .focused($focused, equals: path.step)
                    .onSubmit { if path.valid { advance() } }
                    .autocorrectionDisabled()
                    .font(.system(.title3, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.midnight).tint(Color.midnight)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: layout.compact ? 49 : 55)
                    .background(Color.orbit(0xf2eff4), in: RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                    .onTapGesture { focused = path.step }
                    .environment(\.colorScheme, .light)
                    .padding(.horizontal, layout.inset).padding(.top, layout.fieldGap(for: path.step))
                    .id("entry.field")
                    .task {
                        guard path.step == .phone else { return }
                        try? await Task.sleep(for: .milliseconds(380))
                        if !Task.isCancelled && path.step == .phone { focused = .phone }
                    }
                help.padding(.horizontal, layout.inset).padding(.top, layout.compact ? 8 : 15)
                    .id("entry.help")
            }
            Spacer(minLength: layout.compact ? 6 : 12)
        }
    }

    @ViewBuilder private var entryField: some View {
        switch path.step {
        case .name:
            TextField("Name", text: $path.name)
                .textInputAutocapitalization(.words).submitLabel(.next)
                .accessibilityIdentifier("name")
        case .phone:
            TextField("Phone number", text: $path.exampleField)
                .keyboardType(.phonePad)
                .accessibilityHint("Use the fictional number below. This demo never sends a message.")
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

    private var help: some View {
        VStack(spacing: 4) {
            if let error = path.error {
                Text(error).foregroundStyle(.yellow).accessibilityIdentifier("entry.error")
            }
            switch path.step {
            case .name:
                Text("Choose a nickname for this offline example.\nYour profile stays on this device.")
            case .phone:
                Text("Use this fictional number. No SMS will be sent.")
                Button {
                    path.exampleField = Arrival.example
                } label: {
                    Text("Use (202) 555-0143").font(.callout.bold())
                        .frame(minHeight: 46).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("use.example")
            default:
                Text("This code works only with (202) 555-0143.")
                Button {
                    path.code = Arrival.verification
                    focused = .code
                } label: {
                    Text("Use practice code 471209").font(.callout.bold())
                        .frame(minHeight: 46).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("use.code")
            }
        }
        .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.86))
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
            GeometryReader { bounds in
                let layout = ArrivalLayout(width: bounds.size.width, height: bounds.size.height,
                                           largeText: textSize.isAccessibilitySize)
                VStack {
                    HStack {
                        if path.step != .greeting {
                            Button {
                                reel.rewind(at: Date.timeIntervalSinceReferenceDate)
                                path.step = .greeting
                            } label: {
                                Label("Replay intro", systemImage: "chevron.left")
                                    .font(.subheadline).padding(.horizontal, 10)
                                    .frame(minHeight: 48)
                                    .background(.black.opacity(0.43), in: Capsule())
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain).accessibilityIdentifier("replay")
                        }
                        Spacer(minLength: 8)
                        pauseButton.background(.black.opacity(0.43), in: Circle())
                    }.padding(.horizontal, 17)
                    Spacer(minLength: 0)
                    if path.step == .ready {
                        talkChoices(layout)
                            .padding(.horizontal, layout.compactChoices ? 16 : 24)
                            .padding(.bottom, layout.compactChoices ? 10 : 21)
                    }
                }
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
                    .font(.system(.title2, design: .rounded, weight: .medium))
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
                        .background(.black.opacity(0.48), in: Circle())
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("continue").accessibilityLabel("Continue")
                .position(x: w * 0.845, y: h * (path.step == .unveiling ? 0.497 : 0.881))
            }
        }
    }

    private func talkChoices(_ layout: ArrivalLayout) -> some View {
        let compact = layout.compactChoices
        let stack = textSize.isAccessibilitySize ?
            AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(alignment: .bottom, spacing: 11))
        return VStack(spacing: 8) {
            if compact {
                Text(caption)
                    .font(.headline)
                    .accessibilityIdentifier("arrival.\(path.step.rawValue)")
            }
            stack {
                Button { complete(path.displayName, false) } label: {
                    Label("Type instead", systemImage: "bubble.left")
                        .font(.body.weight(.medium))
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(.black.opacity(compact ? 0.39 : 0), in: Capsule())
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("start.text")
                if !compact {
                    Image(systemName: "sparkles")
                        .foregroundStyle(.white.opacity(0.65)).frame(height: 52)
                        .accessibilityLabel(caption)
                        .accessibilityIdentifier("arrival.\(path.step.rawValue)")
                }
                Button { complete(path.displayName, true) } label: {
                    if compact {
                        Label("Talk", systemImage: "mic.fill")
                            .font(.headline).foregroundStyle(Color.midnight)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Color.ivory, in: Capsule())
                            .contentShape(Rectangle())
                    } else {
                        VStack(alignment: .trailing, spacing: 5) {
                            Text("Tap to talk").font(.headline).foregroundStyle(Color.midnight)
                                .padding(.vertical, 28).padding(.horizontal, 22)
                                .background(.white, in: RoundedRectangle(cornerRadius: 35))
                                .rotationEffect(.degrees(7))
                            Image(systemName: "arrowtriangle.down.fill").padding(.trailing, 20)
                            Image(systemName: "mic.fill").font(.system(size: 27))
                                .frame(width: 52, height: 52)
                        }
                        .contentShape(Rectangle())
                    }
                }
                .accessibilityLabel("Tap to talk").accessibilityIdentifier("start.talk")
            }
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
