import SwiftUI
import AVFoundation

@main
struct OpenTolanApp: App {
    var body: some Scene {
        WindowGroup { CompanionHome() }
    }
}

@MainActor
final class Companion: ObservableObject {
    private let file: URL
    private let encoder = JSONEncoder()
    @Published var writeError = false
    @Published var known = false
    @Published var diary: SkyDiary {
        didSet { if known { save() } }
    }
    let study: Bool
    @Published var showingChat = false
    @Published var showingQuestions = false
    @Published var thread = "chat"
    @Published var voiceMode = false
    @Published var page: Visit?
    @Published var manageNote: UUID?

    enum Visit: String, Identifiable {
        case memories, journal, settings
        var id: String { rawValue }
    }
    init() {
        let arguments = ProcessInfo.processInfo.arguments
        study = arguments.contains("-study")
        file = URL.applicationSupportDirectory.appending(path: study ? "orbit-study.json" : "orbit.json")
        if study && arguments.contains("-reset") { try? FileManager.default.removeItem(at: file) }
        if let bytes = try? Data(contentsOf: file),
           var saved = try? JSONDecoder().decode(SkyDiary.self, from: bytes) {
            saved.interrupt()
            diary = saved
            known = true
        } else {
            diary = SkyDiary(name: "Alex")
            if study && arguments.contains("-arrived") { known = true }
            else if FileManager.default.fileExists(atPath: file.path) { writeError = true }
        }
    }
    func save() {
        guard known else { return }
        do {
            let folder = file.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try encoder.encode(diary).write(to: file, options: [.atomic, .completeFileProtection])
            var local = file, attributes = URLResourceValues()
            attributes.isExcludedFromBackup = true
            try local.setResourceValues(attributes)
        } catch {
            writeError = true
        }
    }
    func meet(_ name: String, speak: Bool) {
        known = true
        diary = SkyDiary(name: name)
        open("chat", voice: speak)
    }
    func open(_ thread: String, voice: Bool = false) {
        page = nil
        showingQuestions = false
        self.thread = thread
        voiceMode = voice
        showingChat = true
    }
    func backHome() {
        diary.interrupt()
        showingChat = false
        voiceMode = false
        manageNote = nil
    }
    func endProfile() {
        do {
            if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
            page = nil
            known = false
            diary = SkyDiary(name: "")
            showingChat = false
            thread = "chat"
            manageNote = nil
        } catch {
            writeError = true
        }
    }
}

struct MicaValley: View {
    let habitat: Habitat
    var mist = false
    var body: some View {
        let sky = switch habitat {
        case .meadow: [0x79cce0, 0xffeda8, 0xfff3ac]
        case .lagoon: [0x597bc4, 0x81e2f2, 0xd5fae6]
        case .dusk: [0x453873, 0xdd88b2, 0xffba8b]
        }
        let land = switch habitat {
        case .meadow: [0x96c358, 0x6bb061, 0x428e5c, 0x246f5f]
        case .lagoon: [0x70cecf, 0x48b9ce, 0x2e97b9, 0x247fa9]
        case .dusk: [0x8660aa, 0x7151a0, 0x594280, 0x413362]
        }
        ZStack {
            LinearGradient(colors: sky.map { Color.orbit($0) }, startPoint: .top, endPoint: .bottom)
            Canvas { c, s in
                let w = s.width, h = s.height
                c.spotInSky(w: w, h: h)
                for i in 0..<4 {
                    let y = h * (0.51 + Double(i) * 0.079)
                    let dy = i.isMultiple(of: 2) ? -h * 0.12 : h * 0.1
                    var p = Path()
                    p.move(to: CGPoint(x: -4, y: y + dy))
                    p.addCurve(to: CGPoint(x: w + 4, y: y - dy), control1: CGPoint(x: w * 0.37, y: y + dy * 1.3),
                               control2: CGPoint(x: w * 0.60, y: y - dy * 1.32))
                    p.addLine(to: CGPoint(x: w + 4, y: h))
                    p.addLine(to: CGPoint(x: -4, y: h))
                    p.closeSubpath()
                    c.fill(p, with: .color(.orbit(land[i])))
                }
                for i in 1...98 {
                    let x = w * Double((i * 61) % 113) / 113
                    let y = h * (0.68 + Double((i * 19) % 37) / 134)
                    let r = 2.2 * Double(i % 3 + 1)
                    c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 1.5, height: r)),
                           with: .color((i.isMultiple(of: 5) ? Color.orbit(0xffdd88) : .white).opacity(i % 4 == 0 ? 0.84 : 0.31)))
                }
            }
            if mist { LinearGradient(colors: [.clear, .black.opacity(0.32)], startPoint: .center, endPoint: .bottom) }
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}

private extension GraphicsContext {
    func spotInSky(w: Double, h: Double) {
        let sun = CGPoint(x: w * 0.76, y: h * 0.22)
        let ray = CGRect(x: sun.x - 127, y: sun.y - 127, width: 254, height: 254)
        fill(Path(ellipseIn: ray), with: .radialGradient(Gradient(colors: [.white, .yellow.opacity(0.1), .clear]),
                                                        center: sun, startRadius: 29, endRadius: 126))
        for i in 0..<8 {
            let x = w * (0.45 + 0.59 * cos(Double(i * 27)))
            let y = h * (0.24 + 0.1 * sin(Double(i * 423)))
            fill(Path(ellipseIn: CGRect(x: x, y: y, width: 97, height: 25)), with: .color(.white.opacity(0.53)))
        }
    }
}

struct CircleKey: View {
    var icon: String
    var label: String
    var id: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Color.midnight).frame(width: 48, height: 48)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.52)))
        }
        .accessibilityIdentifier(id).accessibilityLabel(label)
    }
}

struct CompanionHome: View {
    @Environment(\.scenePhase) private var phase
    @StateObject private var orbit = Companion()
    @StateObject private var voice = VoiceDraft()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var waveAt: TimeInterval?
    var body: some View {
        Group {
            if !orbit.known {
                Arrive(preview: orbit.study) { name, voice in orbit.meet(name, speak: voice) }
            } else if orbit.showingChat {
                MoonChat(orbit: orbit, voice: voice).id(orbit.thread)
            } else {
                hub
            }
        }
        .environment(\.font, .system(.body, design: .rounded))
        .preferredColorScheme(orbit.known ? .light : nil)
        .fullScreenCover(isPresented: $orbit.showingQuestions) {
            DailyQuestions(orbit: orbit)
        }
        .sheet(item: $orbit.page) { page in
            switch page {
            case .memories: MemoryShelf(orbit: orbit)
            case .journal: DaysJournal(orbit: orbit)
            case .settings: OrbitSettings(orbit: orbit)
            }
        }
        .alert("Your last change couldn’t be saved", isPresented: $orbit.writeError) {
            Button("Dismiss", role: .cancel) {}
        } message: {
            Text("Check the free space on this device and try again.")
        }
        .onChange(of: phase) { _, new in
            if new != .active { waveAt = nil }
            if new != .active && voice.state == .listening { voice.stop() }
            if new == .background {
                voice.discard()
                orbit.diary.interrupt()
                orbit.save()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { _ in voice.stop() }
    }

    private var hub: some View {
        ZStack {
            MicaValley(habitat: orbit.diary.habitat, mist: true)
            GeometryReader { bounds in
                if textSize.isAccessibilitySize || bounds.size.height < 570 {
                    ScrollView {
                        valleyContent(compact: true)
                            .frame(minHeight: bounds.size.height)
                    }
                    .accessibilityIdentifier("home.scroll")
                } else {
                    valleyContent(compact: false).frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .onDisappear { waveAt = nil }
    }

    private func wavingMica(compact: Bool) -> some View {
        Button {
            waveAt = Date.timeIntervalSinceReferenceDate
        } label: {
            SkyClock { time in
                let elapsed = waveAt.map { reduceMotion ? 0.62 : max(0, time - $0) }
                Mica(time: time, waveSeconds: elapsed)
            }
            .frame(maxWidth: 385, minHeight: 100, maxHeight: compact ? 229 : 360)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Wave to Mica")
        .accessibilityValue(waveAt == nil ? "Ready" : "Waving back")
        .accessibilityIdentifier("home.wave")
        .task(id: waveAt) {
            guard let start = waveAt else { return }
            do { try await Task.sleep(for: .seconds(MicaPose.waveDuration)) }
            catch { return }
            if waveAt == start { waveAt = nil }
        }
    }

    private func valleyContent(compact: Bool) -> some View {
        let actions = textSize.isAccessibilitySize ?
            AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
        return VStack(spacing: 12) {
            HStack {
                CircleKey(icon: "gearshape", label: "Settings", id: "settings") { orbit.page = .settings }
                Spacer()
                CircleKey(icon: "sparkles", label: "Memories", id: "memories") { orbit.page = .memories }
                CircleKey(icon: "book.closed", label: "Journal", id: "journal") { orbit.page = .journal }
            }
            Spacer(minLength: 7)
            Text("Hi, \(orbit.diary.name)!")
                .font(.system(.largeTitle, design: .rounded, weight: .black)).foregroundStyle(Color.midnight)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("home.greeting")
            if let memory = orbit.diary.memories.first?.memory {
                Button { orbit.page = .memories } label: {
                    Label(memory, systemImage: "sparkle").font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.midnight).lineLimit(2)
                        .padding(12).background(.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 17))
                }.accessibilityIdentifier("home.memory")
            }
            wavingMica(compact: compact)
            Spacer(minLength: 0)
            Button { orbit.showingQuestions = true } label: {
                HStack {
                    Image(systemName: "sun.max.fill").font(.title).foregroundStyle(Color.orbit(0xd98a1a))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Today’s questions").font(.headline)
                        TimelineView(.everyMinute) { tick in
                            let day = SkyDiary.day(tick.date)
                            Text(orbit.diary.intentions[day] ?? SkyDiary.question(day: day, index: 0))
                                .font(.footnote).lineLimit(2)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                }
                .foregroundStyle(Color.midnight).padding(18).background(Color.ivory, in: RoundedRectangle(cornerRadius: 23))
            }.accessibilityIdentifier("questions")
            actions {
                Button { orbit.open("chat") } label: {
                    Label("Message", systemImage: "bubble.left.fill").frame(maxWidth: .infinity)
                        .padding(.vertical, 19).background(.white, in: Capsule())
                }.foregroundStyle(Color.midnight).accessibilityIdentifier("chat")
                Button { orbit.open("chat", voice: true) } label: {
                    Label("Talk", systemImage: "mic.fill").frame(maxWidth: .infinity)
                        .padding(.vertical, 19).background(Color.midnight, in: Capsule())
                }.foregroundStyle(.white).accessibilityIdentifier("talk")
            }.font(.headline)
            Text("Offline practice · Local replies").font(.caption).foregroundStyle(.white)
        }.padding(.horizontal, 21).padding(.vertical, 8)
    }
}
