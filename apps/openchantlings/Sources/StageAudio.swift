import AVFoundation
import Foundation
import Synchronization

private struct OutputControl: Sendable {
    var frame = ChoirFrame()
    var volume = 0.0
}

/// The audio thread owns its oscillator state. Control changes use a try-lock
/// so the render thread never waits on the UI or microphone analysis.
private final class OutputBus: @unchecked Sendable {
    private let control = Mutex(OutputControl())
    private var renderer: VocalSynth

    init(rate: Double) { renderer = VocalSynth(sampleRate:rate) }

    func update(_ frame: ChoirFrame, volume: Double) {
        control.withLock { $0 = OutputControl(frame:frame,volume:volume) }
    }

    func render(_ count: AVAudioFrameCount, buffers: UnsafeMutablePointer<AudioBufferList>) {
        if let next = control.withLockIfAvailable({ $0 }) { renderer.set(next.frame,volume:next.volume) }
        let channels = UnsafeMutableAudioBufferListPointer(buffers)
        guard let channel = channels.first, let base = channel.mData else { return }
        let output = base.assumingMemoryBound(to:Float.self)
        let frames = min(Int(count),Int(channel.mDataByteSize)/MemoryLayout<Float>.size)
        for i in 0..<frames { output[i] = renderer.sample() }
    }
}

private struct Detection: Sendable {
    var at = 0.0
    var pitch: PitchEstimate?
}

private final class MicrophoneAnalysis: Sendable {
    private let analysis = DispatchQueue(label:"OpenChantlings.pitch",qos:.userInitiated)
    private let processing = Mutex(false)
    private let result = Mutex(Detection())
    private let samples = Mutex<[Float]>([])

    func feed(_ buffer: AVAudioPCMBuffer) {
        let count = Int(buffer.frameLength)
        let rate = buffer.format.sampleRate
        guard count > 0, rate > 0, let channel = buffer.floatChannelData?.pointee else { return }
        guard processing.withLockIfAvailable({ busy -> Bool in
            if busy { return false }
            busy = true
            return true
        }) == true else { return }
        let input = Array(UnsafeBufferPointer(start:channel,count:count))
        analysis.async { [self] in
            defer { processing.withLock { $0 = false } }
            let window = samples.withLock { values in
                values.append(contentsOf:input)
                let length = min(8192,Int(rate*0.066))
                if values.count > length { values.removeFirst(values.count-length) }
                return values
            }
            guard window.count >= Int(rate*0.043) else { return }
            let estimate = PitchFinder.measure(window,sampleRate:rate)
            result.withLock { $0 = Detection(at:ProcessInfo.processInfo.systemUptime,pitch:estimate) }
        }
    }

    func latest() -> PitchEstimate? {
        let hit = result.withLock { $0 }
        return ProcessInfo.processInfo.systemUptime-hit.at < 0.19 ? hit.pitch : nil
    }
}

enum InstrumentFailure: LocalizedError {
    case input, output
    var errorDescription: String? {
        switch self {
        case .input: "No microphone input is available. You can still play by touch."
        case .output: "This audio route couldn’t start. Choose another output and try again."
        }
    }
}

/// Exactly one engine owns both synthesis and the optional microphone tap.
@MainActor
final class StageAudio {
    private var engine: AVAudioEngine?
    private var outbound: OutputBus?
    private var capture: MicrophoneAnalysis?
    private var microphone = false
    var listening: Bool { microphone && engine?.isRunning == true }
    var running: Bool { engine?.isRunning == true }
    var inputPitch: PitchEstimate? { capture?.latest() }

    func start(sing: Bool) throws {
        if running && microphone == sing { return }
        stop()
        let route = AVAudioSession.sharedInstance()
        if sing {
            try route.setCategory(.playAndRecord,mode:.default,options:[.defaultToSpeaker,.allowBluetoothHFP])
        } else { try route.setCategory(.playback,mode:.default,options:[.mixWithOthers]) }
        try route.setPreferredIOBufferDuration(0.01)
        try route.setActive(true)
        do {
            let engine = AVAudioEngine()
            self.engine = engine
            let rate = 48_000.0
            guard let format = AVAudioFormat(standardFormatWithSampleRate:rate,channels:1),
                  engine.outputNode.outputFormat(forBus:0).sampleRate > 0 else { throw InstrumentFailure.output }
            let bus = OutputBus(rate:rate)
            let source = AVAudioSourceNode(format:format) { @Sendable _,_,frames,buffers in
                bus.render(frames,buffers:buffers)
                return noErr
            }
            engine.attach(source)
            engine.connect(source,to:engine.mainMixerNode,format:format)
            self.outbound = bus
            if sing {
                guard route.isInputAvailable else { throw InstrumentFailure.input }
                let node = engine.inputNode
                let inputFormat = node.outputFormat(forBus:0)
                guard inputFormat.channelCount > 0, inputFormat.sampleRate >= 8000 else { throw InstrumentFailure.input }
                let analysis = MicrophoneAnalysis()
                node.installTap(onBus:0,bufferSize:1024,format:inputFormat) { @Sendable buffer,_ in analysis.feed(buffer) }
                capture = analysis
                microphone = true
            }
            engine.prepare()
            try engine.start()
        } catch { stop(); throw error }
    }

    func update(_ frame: ChoirFrame, volume: Double) {
        guard let outbound else { return }
        let speaker = AVAudioSession.sharedInstance().currentRoute.outputs.contains { $0.portType == .builtInSpeaker }
        let gain = microphone && speaker ? min(0.21,volume) : volume
        outbound.update(frame,volume:gain)
    }

    func stop() {
        guard let engine else { return }
        if microphone { engine.inputNode.removeTap(onBus:0) }
        engine.stop()
        engine.reset()
        self.engine = nil
        capture = nil
        outbound = nil
        microphone = false
        try? AVAudioSession.sharedInstance().setActive(false,options:.notifyOthersOnDeactivation)
    }
}
