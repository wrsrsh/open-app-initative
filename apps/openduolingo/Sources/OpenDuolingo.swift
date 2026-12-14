import SwiftUI
import AVFoundation
import UserNotifications

@main
struct OpenDuolingoApp: App {
    var body: some Scene {
        WindowGroup { School() }
    }
}

@MainActor
final class Academy: ObservableObject {
    @Published var learner: Learner {
        didSet { if let data = try? JSONEncoder().encode(learner) { defaults.set(data, forKey: "profile") } }
    }
    @Published var showingLesson = false
    @Published var notice: String?
    @Published var tab = 0
    @Published var activity: ExtraMode?
    let study: Bool
    private let studyDay: Date?
    var now: Date { studyDay ?? Date() }
    private let defaults: UserDefaults
    private let speaker = AVSpeechSynthesizer()
    private let reminder = "openapps.language.practice"

    init() {
        let flags = ProcessInfo.processInfo.arguments
        let testing = flags.contains("-study")
        study = testing
        studyDay = StudyDay.sample(flags)
        let store = testing ? UserDefaults(suiteName: "OpenDuolingo.Practice")! : .standard
        defaults = store
        if testing && flags.contains("-reset") { store.removeObject(forKey: "profile") }
        var model = store.data(forKey: "profile").flatMap { try? JSONDecoder().decode(Learner.self, from: $0) } ?? Learner()
        if testing && !model.started {
            if flags.contains("-quick") { model.profile.version = .short }
            if flags.contains("-classic") { model.profile.version = .classic }
            if flags.contains("-enrolled") {
                model.profile.language = .french
                model.profile.goal = 10
                model.started = true
            }
        }
        learner = model
        showingLesson = model.track.receipt != nil
    }
    func show(_ unit: Int) {
        guard learner.begin(unit) else {
            notice = "Complete lesson \(learner.track.unlocked + 1) to unlock the next step."
            return
        }
        showingLesson = true
    }
    func startRecall(_ scope: WordScope, query: String = "") {
        let date = now
        guard learner.beginRecall(scope, query: query, on: date) else { return }
        showingLesson = true
    }
    func exit() {
        speaker.stopSpeaking(at: .immediate)
        showingLesson = false
    }
    func speak(_ text: String, slow: Bool = false) {
        if !playSample(text, slow: slow), showingLesson {
            learner.track.attempt?.showText = true
        }
    }
    func playSample(_ text: String, slow: Bool = false) -> Bool {
        speaker.stopSpeaking(at: .immediate)
        guard !learner.muted, let voice = AVSpeechSynthesisVoice(language: learner.language.voice) else {
            return false
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * (slow ? 0.58 : 0.9)
        speaker.speak(utterance)
        return true
    }

    func quiet() { speaker.stopSpeaking(at: .immediate) }

    func setReminder(_ on: Bool) async -> Bool {
        guard !study || ProcessInfo.processInfo.arguments.contains("-askPractice") else { return false }
        let center = UNUserNotificationCenter.current()
        if !on {
            center.removePendingNotificationRequests(withIdentifiers: [reminder])
            return false
        }
        do {
            guard try await center.requestAuthorization(options: [.alert, .sound]) else { return false }
            guard !study else { return false }
            let message = UNMutableNotificationContent()
            message.title = "A moment to practice"
            message.body = "Pick up your next language lesson with Pip."
            message.sound = .default
            let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 18, minute: 0), repeats: true)
            try await center.add(UNNotificationRequest(identifier: reminder, content: message, trigger: trigger))
            return true
        } catch { return false }
    }
}

struct School: View {
    @StateObject private var academy = Academy()
    @Environment(\.scenePhase) private var phase
    var body: some View {
        Group {
            if !academy.learner.started {
                SetCourse(academy: academy, version: academy.learner.profile.version)
            } else if academy.showingLesson {
                if let receipt = academy.learner.track.receipt {
                    ResultPage(academy: academy, receipt: receipt)
                } else if let round = academy.learner.round, let word = academy.learner.phrase {
                    ExercisePage(academy: academy, round: round, phrase: word,
                                 words: WordChoices(bank: academy.learner.bank, order: round.tiles))
                        .id("\(round.id)/\(round.cursor)")
                } else {
                    Color.white.onAppear { academy.exit() }
                }
            } else {
                Campus(academy: academy)
            }
        }
        .environment(\.font, .system(.body, design: .rounded, weight: .medium))
        .preferredColorScheme(.light).tint(Color.pool)
        .onChange(of: phase) { _, next in if next != .active { academy.quiet() } }
        .alert("OpenDuolingo", isPresented: Binding(get: { academy.notice != nil },
                                                   set: { if !$0 { academy.notice = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(academy.notice ?? "") }
    }
}
