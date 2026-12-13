import Foundation
import Combine
import AVFoundation
import MediaPlayer

struct TimedCue {
    let cue: Cue
    let start: Double
    var end: Double { start + cue.seconds }

    /// Spread the available silence between cues. A long sleepcast leaves
    /// the final stretch to the ambient bed instead of repeating its story.
    static func schedule(_ practice: Practice, duration: Double, alternate: Bool = false) -> [TimedCue] {
        let cues = alternate ? practice.alternateCues : practice.cues
        guard !cues.isEmpty else { return [] }
        let spoken = cues.reduce(0) { $0 + $1.seconds }
        let time = practice.kind == .sleepcast ? min(duration * 0.85, 300) : duration
        let gap = max(0, (time - 4 - spoken) / Double(max(1, cues.count - 1)))
        var start = 1.1
        return cues.map { cue in
            defer { start += cue.seconds + gap }
            return TimedCue(cue: cue, start: start)
        }
    }
}

@MainActor
final class PracticePlayer: ObservableObject {
    @Published private(set) var item: Practice?
    @Published private(set) var position: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var playing = false
    @Published private(set) var finished = false
    @Published private(set) var caption: String?
    @Published private(set) var courseID: String?
    @Published private(set) var guided = true
    @Published private(set) var alternate = false
    @Published private(set) var bed: Backing = .dawn
    @Published private(set) var volume: Double = 0.32
    @Published private(set) var endTimer: Double?
    @Published private(set) var error: String?
    private(set) var timeline: [TimedCue] = []

    var onEnd: ((Completion) -> Void)?
    var onProgress: ((ResumePoint) -> Void)?
    private var music: AVAudioPlayer?
    private var voice: AVAudioPlayer?
    private var cueID: String?
    private var timer: Timer?
    private var anchor = 0.0
    private var offset = 0.0
    private var listened = 0.0
    private var lastSave = 0.0
    private var registrations: [(MPRemoteCommand, Any)] = []
    private var interruption: NSObjectProtocol?
    private var routeObserver: NSObjectProtocol?
    private var uptime: Double { ProcessInfo.processInfo.systemUptime }
    var presentationPosition: Double {
        playing ? min(duration, offset + uptime - anchor) : position
    }

    init() {
        let center = NotificationCenter.default
        interruption = center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] notification in
            guard let kind = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  kind == AVAudioSession.InterruptionType.began.rawValue else { return }
            Task { @MainActor in self?.pause() }
        }
        routeObserver = center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] notification in
            guard let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
            Task { @MainActor in self?.pause() }
        }
    }

    deinit {
        if let interruption { NotificationCenter.default.removeObserver(interruption) }
        if let routeObserver { NotificationCenter.default.removeObserver(routeObserver) }
        timer?.invalidate()
    }

    func start(_ practice: Practice, duration: Int, courseID: String?, guided: Bool, backing: Backing, volume: Double, position: Double, alternate: Bool, listened: Double) {
        stop()
        self.item = practice
        self.duration = Double(duration)
        self.position = max(0, min(position, Double(duration) - 0.1))
        self.courseID = courseID
        self.guided = guided && practice.kind.spoken
        self.bed = backing
        self.volume = volume
        self.alternate = alternate
        self.timeline = TimedCue.schedule(practice, duration: Double(duration), alternate: alternate)
        self.listened = listened
        self.lastSave = 0
        self.error = nil
        self.endTimer = nil
        if practice.kind.spoken && timeline.isEmpty {
            error = "The narration file is missing. Choose another session."
            return
        }
        changeBacking(backing)
        registerCommands()
        play()
        savePosition()
    }

    func changeBacking(_ selection: Backing) {
        do {
            guard let url = Library.audio(selection.file) else { throw CocoaError(.fileNoSuchFile) }
            let next = try AVAudioPlayer(contentsOf: url)
            next.numberOfLoops = -1
            next.volume = Float(effectiveVolume)
            next.prepareToPlay()
            music?.stop()
            music = next
            bed = selection
            if playing { if !next.play() { throw CocoaError(.fileReadUnknown) } }
            savePosition()
        } catch {
            fail("The background track is unavailable. Choose another sound.")
        }
    }

    private var effectiveVolume: Double {
        item?.kind.spoken == false ? volume : volume * 0.48
    }

    func setVolume(_ value: Double) {
        volume = min(1, max(0, value))
        music?.volume = Float(effectiveVolume)
    }

    func setGuide(_ enabled: Bool) {
        guard item?.kind.spoken == true else { return }
        guided = enabled
        resetVoice()
        syncVoice()
        savePosition()
    }

    func setNarrator(alternate: Bool) {
        guard let item else { return }
        self.alternate = alternate
        timeline = TimedCue.schedule(item, duration: duration, alternate: alternate)
        setGuide(true)
    }

    func changeLength(minutes: Int) {
        guard let item, item.minutes.contains(minutes) else { return }
        duration = Double(minutes * 60)
        timeline = TimedCue.schedule(item, duration: duration, alternate: alternate)
        listened = 0
        seek(0)
    }

    func setTimer(minutes: Int?) {
        endTimer = minutes.map { Double($0 * 60) }
    }

    func play() {
        guard item != nil, !playing, !finished, let music else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            music.currentTime = position.truncatingRemainder(dividingBy: music.duration)
            music.volume = Float(effectiveVolume)
            guard music.play() else { throw CocoaError(.fileReadUnknown) }
            error = nil
            playing = true
            anchor = uptime
            offset = position
            resetVoice()
            syncVoice()
            guard playing else { return }
            timer?.invalidate()
            let pulse = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
                Task { @MainActor in self?.tick() }
            }
            RunLoop.main.add(pulse, forMode: .common)
            timer = pulse
            updateNowPlaying()
        } catch {
            fail("Audio couldn’t start. Check your audio output and try again.")
        }
    }

    func pause() {
        guard playing else { return }
        playing = false
        timer?.invalidate()
        timer = nil
        voice?.pause()
        music?.pause()
        savePosition()
        updateNowPlaying()
    }

    func toggle() { if playing { pause() } else { play() } }

    func seek(_ seconds: Double) {
        guard item != nil, !finished else { return }
        position = max(0, min(seconds, duration - 0.1))
        anchor = uptime
        offset = position
        if let music { music.currentTime = position.truncatingRemainder(dividingBy: music.duration) }
        resetVoice()
        syncVoice()
        savePosition()
        updateNowPlaying()
    }

    func stop() {
        if playing { pause() }
        tearDownAudio()
        item = nil
        finished = false
        caption = nil
        timeline = []
        error = nil
    }

    private func tick() {
        guard playing, let item else { return }
        let previous = position
        position = min(duration, offset + uptime - anchor)
        let elapsed = max(0, position - previous)
        listened += elapsed
        if let endTimer {
            self.endTimer = max(0, endTimer - elapsed)
            if endTimer <= elapsed && position < duration {
                self.endTimer = nil
                pause()
                return
            }
        }
        if position >= duration {
            playing = false
            finished = true
            tearDownAudio()
            onEnd?(Completion(id: UUID(), date: Date(), practiceID: item.id,
                              seconds: min(Int(duration), max(1, Int(listened.rounded()))), courseID: courseID))
            return
        }
        let fade = min(1, (duration - position) / 2.0, (endTimer ?? 100) / 2.0)
        music?.volume = Float(effectiveVolume * fade)
        syncVoice()
        if uptime - lastSave >= 8 { savePosition() }
    }

    private func resetVoice() {
        voice?.stop()
        voice = nil
        cueID = nil
        caption = nil
    }

    private func syncVoice() {
        guard guided, let match = timeline.first(where: { $0.start <= position && position < $0.end }) else {
            if cueID != nil { resetVoice() }
            return
        }
        guard cueID != match.cue.file else { return }
        cueID = match.cue.file
        caption = match.cue.text
        guard playing else { return }
        do {
            guard let url = Library.audio(match.cue.file) else { throw CocoaError(.fileNoSuchFile) }
            let narration = try AVAudioPlayer(contentsOf: url)
            narration.currentTime = max(0, position - match.start)
            narration.volume = 0.88
            guard narration.play() else { throw CocoaError(.fileReadUnknown) }
            voice = narration
        } catch { fail("This part of the narration couldn’t play. You can switch to sounds only.") }
    }

    private func savePosition() {
        guard let item, !finished else { return }
        lastSave = uptime
        onProgress?(ResumePoint(practiceID: item.id, courseID: courseID, duration: Int(duration),
                                position: position, guided: guided, bed: bed, alternate: alternate, listened: listened))
    }

    private func fail(_ message: String) { pause(); error = message }

    private func tearDownAudio() {
        timer?.invalidate()
        timer = nil
        music?.stop()
        music = nil
        resetVoice()
        for (command, observer) in registrations { command.removeTarget(observer) }
        if !registrations.isEmpty {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        registrations.removeAll()
    }

    private func registerCommands() {
        let center = MPRemoteCommandCenter.shared()
        let commands: [(MPRemoteCommand, @MainActor (PracticePlayer) -> Void)] = [
            (center.playCommand, { $0.play() }),
            (center.pauseCommand, { $0.pause() }),
            (center.togglePlayPauseCommand, { $0.toggle() }),
            (center.skipForwardCommand, { $0.seek($0.position + 15) }),
            (center.skipBackwardCommand, { $0.seek($0.position - 15) })
        ]
        center.skipForwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.preferredIntervals = [15]
        for (command, action) in commands {
            let token = command.addTarget { [weak self] _ in
                Task { @MainActor in if let self { action(self) } }
                return .success
            }
            registrations.append((command, token))
        }
        let seek = center.changePlaybackPositionCommand
        let token = seek.addTarget { [weak self] event in
            guard let change = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let seconds = change.positionTime
            Task { @MainActor in self?.seek(seconds) }
            return .success
        }
        registrations.append((seek, token))
    }

    private func updateNowPlaying() {
        guard let item else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: item.title,
            MPMediaItemPropertyArtist: "OpenHeadspace",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: playing ? 1.0 : 0.0
        ]
    }

    static func clock(_ seconds: Double) -> String {
        let s = max(0, Int(seconds))
        if s >= 3600 { return String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) }
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
