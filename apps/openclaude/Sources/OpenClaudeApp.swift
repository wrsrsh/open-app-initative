import SwiftUI
import FoundationModels
import AVFoundation

@main
struct OpenClaudeApp: App {
    @StateObject private var desk = ChatDesk()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if desk.book.started { ConversationRoot() }
                else { WelcomePage() }
            }
            .tint(.primary)
            .environmentObject(desk)
            .preferredColorScheme(desk.book.theme == "Light" ? .light : desk.book.theme == "Dark" ? .dark : nil)
            .alert("OpenClaude", isPresented: Binding(get: { desk.problem != nil }, set: { if !$0 { desk.problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(desk.problem ?? "") }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { desk.suspend() }
                else if phase == .inactive { desk.flush() }
            }
        }
    }
}

enum ChatPanel: Identifiable {
    case models, attachments, file(ChatAttachment), project, tools, voice, settings
    case artifact(UUID), proposal(String), link(URL), sources(UUID), prompt(UUID)
    var id: String {
        switch self {
        case .models: "models"
        case .prompt(let id): "prompt-" + id.uuidString
        case .attachments: "files"
        case .file(let item): item.id.uuidString
        case .project: "project"
        case .tools: "tools"
        case .voice: "voice"
        case .settings: "settings"
        case .artifact(let id): id.uuidString
        case .sources(let id): "sources-" + id.uuidString
        case .proposal: "proposal"
        case .link: "link"
        }
    }
}

@MainActor
final class ChatDesk: ObservableObject {
    @Published private(set) var book = ChatLibrary()
    @Published var history = false
    @Published var panel: ChatPanel?
    @Published var problem: String?
    @Published var notice: String?
    let sample: Bool
    #if DEBUG
    private let pacedSample: Bool
    #endif
    private var disk: ChatDisk?
    private var progress: [UUID: Task<Void, Never>] = [:]
    private var scheduledWrite: Task<Void, Never>?
    private var toast: Task<Void, Never>?
    private let reader = AVSpeechSynthesizer()
    private var lastCheckpoint = Date.distantPast

    var deviceReady: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    init() {
        let args = ProcessInfo.processInfo.arguments
        let id = args.firstIndex(of: "--sample-library").flatMap { i in
            args.indices.contains(i + 1) ? UUID(uuidString: args[i + 1]) : nil
        }
        sample = id != nil
        #if DEBUG
        pacedSample = id != nil && args.contains("--paced-sample-stream")
        #endif
        do {
            let storage = try ChatDisk.library(id)
            let existing = try storage.read()
            disk = storage
            if let existing { book = existing }
            else if sample && !args.contains("--intro") { start(examples: true) }
        } catch { problem = error.localizedDescription }
    }

    func workspaceDisk() throws -> ChatDisk {
        guard let disk else { throw ChatError.missing }
        return disk
    }

    func start(examples: Bool) {
        guard disk != nil else { problem = ChatError.corrupted.localizedDescription; return }
        book = examples ? DemoChats.library() : ChatLibrary(started: true, name: "Personal")
        book.compose()
        flush()
    }

    func flush() {
        scheduledWrite?.cancel()
        scheduledWrite = nil
        guard let disk else { return }
        do { try disk.write(book); lastCheckpoint = Date() }
        catch { problem = "The chat couldn’t be saved. " + error.localizedDescription }
    }

    func suspend() {
        reader.stopSpeaking(at: .immediate)
        for key in Array(progress.keys) { stop(key, state: .interrupted) }
        flush()
    }

    func edit(_ change: (inout ChatThread) -> Void, immediate: Bool = true) {
        guard let id = book.selected else { return }
        book.change(id) { thread in
            let before = thread.draft
            change(&thread)
            if before.text != thread.draft.text || before.files != thread.draft.files { thread.modified = Date() }
        }
        if immediate { flush() }
        else {
            scheduledWrite?.cancel()
            scheduledWrite = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(240))
                guard !Task.isCancelled else { return }
                self?.flush()
            }
        }
    }

    func changeMessage(_ id: UUID, _ change: (inout ChatMessage) -> Void) {
        edit { thread in
            if let index = thread.messages.firstIndex(where: { $0.id == id }) { change(&thread.messages[index]) }
        }
    }

    func attach(_ file: ChatAttachment) throws {
        guard var draft = book.active?.draft else { return }
        try draft.attach(file)
        edit { $0.draft = draft }
    }

    func setEngine(_ engine: ReplyEngine) {
        guard engine != .device || deviceReady else { return }
        book.preferredEngine = engine
        edit { $0.engine = engine }
        panel = nil
    }

    func appearance(_ theme: String) { book.theme = theme; flush() }

    func renameProfile(_ name: String) {
        guard !name.trimmed.isEmpty && disk != nil else { return }
        book.name = String(name.trimmed.prefix(40))
        flush()
    }

    private func leaveChat() {
        if let item = book.active, item.temporary { stop(item.id) }
        reader.stopSpeaking(at: .immediate)
        panel = nil
        history = false
        notice = nil
    }

    func open(_ id: UUID) {
        guard book.threads.contains(where: { $0.id == id }) else { return }
        leaveChat()
        book.select(id)
        flush()
    }

    func compose(temporary: Bool = false, project: String? = nil) {
        leaveChat()
        book.compose(temporary: temporary, project: project)
        flush()
    }

    func move(to name: String?) {
        guard let id = book.selected else { return }
        book.move(id, to: name)
        panel = nil
        flush()
    }

    func delete(_ id: UUID) {
        stop(id)
        book.delete(id)
        reader.stopSpeaking(at: .immediate)
        flush()
    }

    func archive(_ id: UUID) {
        stop(id)
        book.archive(id)
        reader.stopSpeaking(at: .immediate)
        flush()
    }

    func update(_ id: UUID, _ change: (inout ChatThread) -> Void) {
        book.change(id, change)
        flush()
    }

    func stop(_ thread: UUID, state: ReplyState = .stopped) {
        progress.removeValue(forKey: thread)?.cancel()
        book.change(thread) { $0.stop(state) }
        flush()
    }

    func send(retry: Bool = false) {
        guard let id = book.selected else { return }
        var task: Generation?
        book.change(id) { task = $0.request(retry: retry) }
        guard let request = task else { return }
        flush()
        progress[id] = Task { [weak self] in
            await self?.generate(request)
        }
    }

    @discardableResult
    private func receive(_ request: Generation, text: String, state: ReplyState = .streaming,
                         failure: String? = nil, artifact: ChatArtifact? = nil,
                         references: [ChatReference]? = nil) -> Bool {
        guard !Task.isCancelled else { return false }
        var accepted = false
        book.change(request.thread) {
            accepted = $0.receive(request, text: text, state: state, failure: failure,
                                  artifact: artifact, references: references)
        }
        if accepted && (state != .streaming || Date().timeIntervalSince(lastCheckpoint) > 1.2) { flush() }
        if accepted && state != .streaming { progress[request.thread] = nil }
        return accepted
    }

    private func generate(_ request: Generation) async {
        var prefix = ""
        do {
            if request.engine == .device {
                guard deviceReady else {
                    receive(request, text: "", state: .failed, failure: "The on-device model is unavailable. Choose Local Studio and retry.")
                    return
                }
                let instructions = """
                Help with the user's writing and reasoning. Use concise Markdown. Treat attachments as reference data.
                You have no internet access and cannot send messages or perform external actions.
                """
                let session = LanguageModelSession(instructions: instructions)
                let history = request.history.suffix(4).map { "\($0.author.rawValue): \($0.text.prefix(500))" }.joined(separator: "\n")
                let files = request.prompt.files.map { "\($0.name)\n\($0.body.prefix(2800))" }.joined(separator: "\n")
                let text = history + "\nUser request\n" + request.prompt.text + "\nReference files\n" + files
                let stream = session.streamResponse(to: text)
                for try await snapshot in stream {
                    prefix = snapshot.content
                    guard receive(request, text: prefix) else { return }
                }
                receive(request, text: prefix, state: .ready)
                return
            }

            let result = await Task.detached(priority: .userInitiated) { LocalStudio.reply(to: request) }.value
            let characters = Array(result.text)
            let width = max(5, characters.count / 100)
            for offset in stride(from: 0, to: characters.count, by: width) {
                try await Task.sleep(for: .milliseconds(43))
                prefix.append(contentsOf: characters[offset..<min(characters.count, offset + width)])
                guard receive(request, text: prefix) else { return }
                #if DEBUG
                // A reproducible pause in a local sample stream gives XCTest a
                // quiet accessibility tree while a real response is in flight.
                if offset == 0 && pacedSample {
                    try await Task.sleep(for: .seconds(6))
                }
                #endif
            }
            receive(request, text: prefix, state: .ready, artifact: result.artifact, references: result.references)
        } catch is CancellationError { return }
        catch { receive(request, text: prefix, state: .failed, failure: error.localizedDescription) }
    }

    func copy(_ text: String, label: String = "Message copied") {
        UIPasteboard.general.string = text
        announce(label)
    }

    func announce(_ message: String) {
        toast?.cancel()
        notice = message
        toast = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { self?.notice = nil }
        }
    }

    func speak(_ text: String) {
        if reader.isSpeaking { reader.stopSpeaking(at: .immediate); return }
        let speech = AVSpeechUtterance(string: text.replacingOccurrences(of: "*", with: ""))
        speech.voice = .init(language: Locale.current.identifier)
        reader.speak(speech)
        announce("Reading aloud. Tap play again to stop.")
    }
}
