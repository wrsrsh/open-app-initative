import SwiftUI
import AVFoundation

enum StagePanel: String, Identifiable {
    case choir, library, laboratory
    var id: String { rawValue }
}

@MainActor @Observable
final class Conductor {
    private let audio = StageAudio()
    private let path: URL
    private let simulateDenied: Bool
    private var readOnly = false
    private var live = true
    private var held = Set<Singer>()
    private var latched = Set<Singer>()
    private var keys: [Int] = []
    private var drone: Int?
    private var clock = PulseClock()
    private var beatSerial = 0
    private var pending: TakeBuilder?
    private var startTime = 0.0
    private var replayFrom = 0.0
    private var pausedTime = 0.0
    private var auditionEnds = 0.0
    private var audition: PitchEstimate?
    private var lastDriven: ChoirFrame?
    private var lastVolume: Double?
    private(set) var book: ChoirBook
    private(set) var frame = ChoirFrame()
    private(set) var estimate: PitchEstimate?
    private(set) var listening = false
    private(set) var requesting = false
    private(set) var playing = false
    private(set) var recording = false
    private(set) var current: Performance?
    private(set) var reviewing = false
    private(set) var interruption = false
    private(set) var elapsed = 0.0
    private(set) var beatAt = -100.0
    private(set) var keyDown: Int?
    var panel: StagePanel?
    var keyboard = false
    var message: String?
    var settings: ChoirPreferences { book.settings }
    var tempo: Int? { clock.interval.map { Int((60/$0).rounded()) } }
    var now: Double { ProcessInfo.processInfo.systemUptime }

    init() {
        let args = ProcessInfo.processInfo.arguments
        let test = args.contains("-checkpoints")
        let directory = URL.applicationSupportDirectory.appendingPathComponent(test ? "Choir-Checkpoints" : "Choir")
        let file = directory.appendingPathComponent("Songbook.plist")
        path = file
        simulateDenied = test && args.contains("-denied")
        if test && args.contains("-fresh") { try? FileManager.default.removeItem(at:directory) }
        do { book = try ChoirBook.load(file) }
        catch {
            book = ChoirBook()
            readOnly = true
            message = "The saved performances couldn’t be opened. Their original files are intact."
        }
    }

    private func save() {
        guard !readOnly else { message = "Saving is unavailable. Export the performance before closing it."; return }
        do { try book.save(path) }
        catch { message = "Couldn’t save changes. \(error.localizedDescription)" }
    }

    func preference(_ change: (inout ChoirPreferences) -> Void) {
        change(&book.settings)
        if !book.settings.latch { latched.removeAll(); drone = nil }
        refresh()
        save()
    }

    func pressed(_ singer: Singer) -> Bool { held.contains(singer) || latched.contains(singer) }
    func active(_ singer: Singer) -> Bool {
        singer == .pip ? now-beatAt < 0.22 : frame.gain[singer.rawValue] > 0.005
    }

    @discardableResult private func ensureOutput() -> Bool {
        if audio.running { return true }
        guard live else { return false }
        do {
            try audio.start(sing:false)
            lastDriven = nil
            interruption = false
            return true
        } catch {
            message = error.localizedDescription
            return false
        }
    }

    func press(_ singer: Singer, down: Bool) {
        guard current == nil, live else { return }
        if down {
            guard ensureOutput() else { return }
            if singer == .pip {
                if clock.interval != nil { clock.reset(); return }
                clock.tap(at:now)
                strike()
                return
            }
            if settings.latch {
                if !latched.insert(singer).inserted { latched.remove(singer) }
            } else { held.insert(singer) }
        } else { held.remove(singer) }
        refresh()
    }

    func key(_ note: Int, down: Bool) {
        guard current == nil, live else { return }
        keys.removeAll { $0 == note }
        if down {
            guard ensureOutput() else { return }
            if settings.latch { drone = drone == note ? nil : note }
            else { keys.append(note) }
        }
        refresh()
    }

    func shiftKeyboard(by change: Int) {
        guard keyboard, current == nil else { return }
        let previous = settings.octave
        let next = min(6,max(2,previous+change))
        guard previous != next else { return }
        // A latched key follows its visible position to the new octave.
        // Transient contacts must release before the pad IDs change.
        keys.removeAll()
        if let note = drone { drone = note + 12 * (next-previous) }
        preference { $0.octave = next }
    }

    func clearNotes() {
        held.removeAll()
        latched.removeAll()
        keys.removeAll()
        clock.reset()
        keyDown = nil
        drone = nil
        audition = nil
        auditionEnds = 0
        refresh()
    }

    private func strike() {
        beatSerial &+= 1
        beatAt = now
        refresh()
    }

    func sing() async {
        if listening { stopListening(); return }
        guard current == nil, !requesting, live else { return }
        requesting = true
        defer { requesting = false }
        let allowed: Bool
        if simulateDenied { allowed = false }
        else { allowed = await AVAudioApplication.requestRecordPermission() }
        guard live, current == nil else { return }
        guard allowed else {
            message = "Microphone access is off. Tap a singer or use the keyboard. You can allow access later in Settings."
            return
        }
        do {
            clearNotes()
            try audio.start(sing:true)
            lastDriven = nil
            listening = true
            interruption = false
            keyboard = false
        } catch {
            listening = false
            message = "The microphone couldn’t start. Touch play is available."
        }
    }

    func stopListening() {
        guard listening else { return }
        listening = false
        estimate = nil
        audio.stop()
        lastDriven = nil
        clearNotes()
    }

    func performCheck(_ frequency: Double?) {
        guard current == nil, !recording else { return }
        stopListening()
        clearNotes()
        let rate = 48000.0
        let signal: [Float] = (0..<4096).map { index in
            guard let frequency else { return 0 }
            let a = 2 * Double.pi * frequency * Double(index) / rate
            return Float(0.21*sin(a)+0.06*sin(2*a))
        }
        audition = PitchFinder.measure(signal,sampleRate:rate)
        auditionEnds = now+3
        if frequency != nil { _ = ensureOutput() }
        refresh()
    }

    func tick() {
        guard live else { return }
        let t = now
        if let current {
            if playing {
                elapsed = min(current.duration,t-replayFrom)
                if elapsed >= current.duration {
                    pause()
                    elapsed = current.duration
                } else { drive(current.frame(at:elapsed)) }
            }
            return
        }
        if clock.tick(at:t) { strike() }
        if recording {
            elapsed = t-startTime
            if elapsed >= Performance.maxLength { finishRecording(); return }
        }
        if listening || audition != nil { refresh() }
    }

    private func refresh() {
        guard current == nil else { return }
        if now >= auditionEnds { audition = nil }
        let input = listening ? audio.inputPitch : audition
        if estimate != input { estimate = input }
        var next = ChoirFrame()
        let reference = keys.last ?? drone
        if keyDown != reference { keyDown = reference }
        if let reference { next = settings.chord(root:PitchEstimate.hz(reference),strength:0.92) }
        else if let input {
            next = settings.chord(root:input.frequency,strength:input.strength,vowel:input.brightness)
        }
        for singer in held.union(latched) where singer != .pip && settings.enabled(singer) {
            next.pitch[singer.rawValue] = PitchEstimate.hz(singer.note+12*(settings.octave-4))
            next.gain[singer.rawValue] = 0.93
        }
        next.beat = beatSerial
        if recording { pending?.update(next,at:now-startTime) }
        drive(next)
    }

    private func drive(_ next: ChoirFrame) {
        let volume = settings.muted ? 0 : settings.volume
        guard next != lastDriven || volume != lastVolume else { return }
        if next.beat != 0 && next.beat != frame.beat { beatAt = now }
        frame = next
        lastDriven = next
        lastVolume = volume
        audio.update(next,volume:volume)
    }

    func startRecording() {
        guard current == nil, !recording, ensureOutput() else { return }
        pending = TakeBuilder()
        startTime = now
        elapsed = 0
        beatSerial = 0
        recording = true
        refresh()
    }

    func finishRecording() {
        guard recording else { return }
        recording = false
        let duration = now-startTime
        let title = "Clearing \(book.takes.count+1)"
        let take = pending?.finish(at:duration,name:title)
        pending = nil
        stopListening()
        clearNotes()
        audio.stop()
        elapsed = 0
        guard let take else { message = "No notes were played. Tap a singer or a key while recording."; return }
        review(take,draft:true)
    }

    func discardRecording() {
        recording = false
        pending = nil
        elapsed = 0
        stopListening()
        clearNotes()
        audio.stop()
    }

    func review(_ take: Performance, draft: Bool = false) {
        stopListening()
        clearNotes()
        audio.stop()
        playing = false
        keyboard = false
        panel = nil
        elapsed = 0
        pausedTime = 0
        frame = ChoirFrame()
        lastDriven = nil
        current = take
        reviewing = draft
    }

    func play() {
        guard let current, ensureOutput() else { return }
        if elapsed >= current.duration { elapsed = 0 }
        replayFrom = now-elapsed
        playing = true
        drive(current.frame(at:elapsed))
    }

    func pause() {
        playing = false
        pausedTime = elapsed
        audio.stop()
        lastDriven = nil
        frame = ChoirFrame()
    }

    func seek(_ t: Double) {
        guard let current else { return }
        elapsed = min(current.duration,max(0,t))
        pausedTime = elapsed
        replayFrom = now-elapsed
        if playing { drive(current.frame(at:elapsed)) }
        else { frame = current.frame(at:elapsed) }
    }

    func keep() {
        guard let current, reviewing else { return }
        book.takes.insert(current,at:0)
        reviewing = false
        save()
    }

    func remove(_ id: UUID) {
        book.takes.removeAll { $0.id == id }
        if current?.id == id { leaveReview() }
        save()
    }

    func leaveReview() {
        pause()
        current = nil
        reviewing = false
        elapsed = 0
        keyboard = false
        clearNotes()
    }

    func suspend(background: Bool = false) {
        if background { live = false }
        let hadAudio = playing || recording || listening || clock.interval != nil || !frame.silent
        if recording { finishRecording() }
        if playing { pause() }
        stopListening()
        clearNotes()
        audio.stop()
        lastDriven = nil
        interruption = hadAudio
    }

    func resume() { live = true }
}
