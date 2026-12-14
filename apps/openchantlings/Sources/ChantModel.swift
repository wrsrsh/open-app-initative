import Foundation

struct PitchEstimate: Equatable, Sendable {
    let frequency: Double
    let confidence: Double
    let strength: Double
    let brightness: Double
    var midi: Int { Int((69+12*log2(frequency/440)).rounded()) }
    var name: String { Self.note(midi) }

    static func hz(_ note: Int) -> Double { 440*pow(2,Double(note-69)/12) }
    static func note(_ number: Int) -> String {
        let names = ["C","C♯","D","D♯","E","F","F♯","G","G♯","A","A♯","B"]
        return names[(number%12+12)%12] + String(Int(floor(Double(number)/12))-1)
    }
}

/// A normalized difference pitch detector. Locate the first credible trough, then
/// use parabolic interpolation to avoid snapping to whole input sample periods.
enum PitchFinder {
    static func measure(_ signal: [Float], sampleRate: Double) -> PitchEstimate? {
        guard signal.count >= 256, sampleRate.isFinite, sampleRate >= 8000, sampleRate <= 384000 else { return nil }
        let stride = max(1,Int(sampleRate / 11500))
        let rate = sampleRate/Double(stride)
        let count = min(1100,signal.count/stride)
        let limit = min(count/2-1,Int(rate/63))
        let minimum = max(2,Int(rate/1180))
        guard limit > minimum+3 else { return nil }
        var values = [Double](repeating:0,count:count)
        let start = signal.count-count*stride
        var mean = 0.0, amplitude = 0.0, color = 0.0
        for n in 0..<count {
            var sample = 0.0
            for j in 0..<stride { sample += Double(signal[start+n*stride+j]) }
            let value = sample / Double(stride)
            guard value.isFinite else { return nil }
            values[n] = value
            mean += value
            if n > 0 { color += abs(values[n]-values[n-1]) }
        }
        mean /= Double(count)
        for value in values { amplitude += (value-mean)*(value-mean) }
        let rms = sqrt(amplitude/Double(count))
        guard rms > 0.007 else { return nil }
        var difference = [Double](repeating:1,count:limit+1)
        var total = 0.0
        for lag in 1...limit {
            var delta = 0.0
            for n in 0..<(count-limit) {
                let error = values[n]-values[n+lag]
                delta += error*error
            }
            total += delta
            difference[lag] = delta*Double(lag)/max(1e-15,total)
        }
        var best = minimum
        for lag in minimum..<limit {
            if difference[lag] < difference[best] { best = lag }
            if difference[lag] < 0.145 && difference[lag] <= difference[lag+1] { best = lag; break }
        }
        guard difference[best] < 0.28 else { return nil }
        let before = difference[best-1], peak = difference[best], after = difference[best+1]
        let curve = before-2*peak+after
        let offset = abs(curve) < 1e-12 ? 0 : min(0.5,max(-0.5,(before-after)/(2*curve)))
        let frequency = rate/(Double(best)+offset)
        guard (65...1150).contains(frequency) else { return nil }
        let bright = min(1,max(0,color/(Double(count)*rms)*rate/(frequency*8.4)-0.53))
        return PitchEstimate(frequency:frequency,confidence:max(0,1-peak),
                             strength:min(1,pow(rms*5.9,0.62)),brightness:bright)
    }
}

enum Singer: Int, CaseIterable, Codable, Identifiable, Sendable {
    case sola, mallow, sprig, rill, pip
    var id: Int { rawValue }
    var name: String { ["Sola","Mallow","Sprig","Rill","Pip"][rawValue] }
    var description: String { ["Warm alto","Velvet tenor","Silver soprano","Soft bass","Seed drum"][rawValue] }
    var note: Int { [60,55,67,48,43][rawValue] }
    var mask: Int { 1 << rawValue }
    static var voices: [Singer] { [.sola,.mallow,.sprig,.rill] }
}

enum Arrangement: String, CaseIterable, Codable, Sendable {
    case dawn = "Dawn"
    case dusk = "Dusk"
    case mist = "Mist"
    case echo = "Echo"
    var intervals: [Int] {
        switch self {
        case .dawn: [0,-5,4,-12]
        case .dusk: [0,-5,3,-12]
        case .mist: [0,-7,7,-12]
        case .echo: [0,0,12,-12]
        }
    }
}

struct ChoirPreferences: Codable, Equatable, Sendable {
    var harmony = Arrangement.dawn
    var lead = Singer.sola
    var enabled = 15
    var muted = false
    var volume = 0.74
    var octave = 4
    var quantize = true
    var reduced = false
    var latch = false

    func enabled(_ singer: Singer) -> Bool { enabled & singer.mask != 0 }
    mutating func toggle(_ singer: Singer) { enabled ^= singer.mask }

    func role(_ singer: Singer) -> Int {
        if singer == lead { return 0 }
        if singer == .sola && lead != .pip { return lead.rawValue }
        return singer.rawValue
    }

    func chord(root: Double, strength: Double, vowel: Double = 0.52) -> ChoirFrame {
        var frame = ChoirFrame()
        guard root.isFinite, (35...1800).contains(root), strength > 0 else { return frame }
        let base = quantize ? 440*pow(2,(12*log2(root/440)).rounded()/12) : root
        let intervals = harmony.intervals
        for voice in Singer.voices where enabled(voice) {
            let i = voice.rawValue
            let interval = intervals[role(voice)]
            frame.pitch[i] = min(1700,max(42,base*pow(2,Double(interval)/12)))
            frame.gain[i] = min(1,strength)*(voice == lead ? 1 : 0.72)
        }
        frame.vowel = min(1,max(0,vowel))
        return frame
    }
}

struct ChoirFrame: Codable, Equatable, Sendable {
    var pitch = SIMD4<Double>(repeating:0)
    var gain = SIMD4<Double>(repeating:0)
    var vowel = 0.50
    var beat = 0
    var silent: Bool { gain == .zero && beat == 0 }
}

struct NoteChange: Codable, Equatable, Sendable {
    var at: Double
    var frame: ChoirFrame
}

struct Performance: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    var title: String
    var date: Date
    var duration: Double
    var events: [NoteChange]
    static let maxLength = 120.0

    private func eventIndex(at time: Double) -> Int? {
        guard time >= 0, time < duration, !events.isEmpty, time >= events[0].at else { return nil }
        var left = 0, right = events.count
        while left < right {
            let middle = (left+right)/2
            if events[middle].at <= time { left = middle+1 } else { right = middle }
        }
        return max(0,left-1)
    }

    func frame(at time: Double) -> ChoirFrame {
        guard let index = eventIndex(at:time) else { return ChoirFrame() }
        return events[index].frame
    }

    /// Recover the percussion envelope from recorded event time. Seeking
    /// through a held chord must not start another beat at the new position.
    func pulse(at time: Double) -> Double {
        guard var index = eventIndex(at:time) else { return 0 }
        let beat = events[index].frame.beat
        guard beat != 0 else { return 0 }
        while index > 0, events[index-1].frame.beat == beat {
            index -= 1
            if time-events[index].at >= 0.27 { return 0 }
        }
        return max(0,1-(time-events[index].at)/0.27)
    }

    var valid: Bool {
        guard duration.isFinite, duration > 0, duration <= Self.maxLength+0.4, !events.isEmpty else { return false }
        var previous = -1.0
        for event in events {
            guard event.at >= previous, event.at.isFinite, (0...duration).contains(event.at),
                  (0...1).contains(event.frame.vowel) else { return false }
            for n in 0..<4 {
                guard (0...1900).contains(event.frame.pitch[n]),(0...1).contains(event.frame.gain[n]) else { return false }
            }
            previous = event.at
        }
        return true
    }
}

struct TakeBuilder: Sendable {
    private var events: [NoteChange] = []
    private var sounding = false

    mutating func update(_ next: ChoirFrame, at time: Double) {
        guard time >= 0, time <= Performance.maxLength, time >= (events.last?.at ?? 0) else { return }
        guard events.last?.frame != next else { return }
        if !next.silent { sounding = true }
        events.append(NoteChange(at:time,frame:next))
    }

    func finish(at time: Double, name: String, date: Date = Date()) -> Performance? {
        guard sounding, !events.isEmpty else { return nil }
        let end = min(Performance.maxLength,max(0.08,time,events.last?.at ?? 0))
        var tail = ChoirFrame()
        tail.beat = events.last?.frame.beat ?? 0
        return Performance(id:UUID(),title:name,date:date,duration:end+0.3,
                           events:events+[NoteChange(at:end,frame:tail)])
    }
}

struct PulseClock {
    private(set) var interval: Double?
    private var taps = [Double]()
    private var due = 0.0

    mutating func tap(at t: Double) {
        if let last = taps.last, !(0.23...1.35).contains(t-last) { reset() }
        taps.append(t)
        taps = Array(taps.suffix(4))
        guard taps.count >= 3 else { return }
        let differences = zip(taps,taps.dropFirst()).map { $0.1-$0.0 }
        let average = differences.reduce(0,+)/Double(differences.count)
        if differences.allSatisfy({ abs($0-average) < max(0.08,average*0.16) }) {
            interval = average
            due = t+average
        }
    }

    mutating func tick(at t: Double) -> Bool {
        guard let interval, t >= due else { return false }
        due = t+interval-(t-due).truncatingRemainder(dividingBy:interval)
        return true
    }

    mutating func reset() { interval = nil; taps.removeAll(); due = 0 }
}

struct ChoirBook: Codable, Equatable, Sendable {
    var settings = ChoirPreferences()
    var takes: [Performance] = []

    static func load(_ path: URL) throws -> Self {
        guard FileManager.default.fileExists(atPath:path.path) else { return Self() }
        let model = try PropertyListDecoder().decode(Self.self,from:Data(contentsOf:path))
        guard model.takes.allSatisfy(\.valid), model.settings.lead != .pip,
              (0...1).contains(model.settings.volume), (2...6).contains(model.settings.octave) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return model
    }

    func save(_ path: URL) throws {
        try FileManager.default.createDirectory(at:path.deletingLastPathComponent(),withIntermediateDirectories:true)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(self).write(to:path,options:.atomic)
    }
}
