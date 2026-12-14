import Foundation

/// Two original harmonic spectra per character. Tables are built before the
/// render callback starts, then vowel motion crossfades between them.
private struct Throat: Sendable {
    static let count = 2048
    let round: [Double]
    let open: [Double]

    init(index: Int) {
        let reference = [261.63,196.0,329.63,130.81][index]
        let color = [1.0,0.89,1.31,0.72][index]
        let softness = [0.63,0.83,0.40,0.91][index]
        func formant(_ a: Double, _ b: Double, _ c: Double) -> [Double] {
            var samples = [Double](repeating:0,count:Self.count)
            for harmonic in 1...12 {
                let frequency = Double(harmonic)*reference
                func ridge(_ center: Double, _ width: Double) -> Double {
                    exp(-pow((frequency-center*color)/width,2))
                }
                let gain = (0.62+ridge(a,140)*1.9+ridge(b,185)*1.32+ridge(c,290)*0.78)
                    / pow(Double(harmonic),softness)
                let phase = sin(Double(harmonic*harmonic+index))*0.42
                for n in 0..<Self.count {
                    let angle = 2*Double.pi*Double(n*harmonic)/Double(Self.count)
                    samples[n] += gain*sin(angle+phase)
                }
            }
            let peak = samples.reduce(0.01) { max($0,abs($1)) }
            for n in samples.indices { samples[n] /= peak }
            return samples
        }
        round = formant(385,796,2226)
        open = formant(735,1258,2674)
    }

    func voice(_ phase: Double, _ vowel: Double) -> Double {
        let pos = phase * Double(Self.count)
        let integer = Int(pos)
        let i = integer & (Self.count-1)
        let j = (i+1) & (Self.count-1)
        let fraction = pos-Double(integer)
        let a = round[i]+(open[i]-round[i])*vowel
        let b = round[j]+(open[j]-round[j])*vowel
        return a+(b-a)*fraction
    }
}

/// The same oscillator and envelope implementation drives real-time playback,
/// replay and exported PCM, keeping pitch, timing and vocal color consistent.
struct VocalSynth: Sendable {
    private static let vowels = (0..<4).map { Throat(index:$0) }
    private static let shimmer = (0..<1024).map { sin(Double($0)*2 * .pi/1024) }
    private let sampleRate: Double
    private let attack: Double
    private let release: Double
    private let glide: Double
    private let drumDecay: Double
    private var pitch = SIMD4<Double>(repeating:0)
    private var phase = SIMD4<Double>(0.13,0.23,0.41,0.60)
    private var vibrato = SIMD4<Double>(0.13,0.47,0.67,0.82)
    private var vibratoSpeed: SIMD4<Double>
    private var gain = SIMD4<Double>(repeating:0)
    private var vowel = 0.5
    private var current = ChoirFrame()
    private var drumPhase = 0.0
    private var drum = 0.0
    private var noise: UInt32 = 7
    private var volume = 0.0
    private var output = 0.0

    init(sampleRate: Double) {
        _ = Self.vowels
        _ = Self.shimmer
        self.sampleRate = sampleRate
        attack = 1-exp(-1/(0.016*sampleRate))
        release = 1-exp(-1/(0.052*sampleRate))
        glide = 1-exp(-1/(0.013*sampleRate))
        drumDecay = exp(-1/(0.135*sampleRate))
        vibratoSpeed = SIMD4<Double>(4.62,5.17,5.43,4.11)/sampleRate
    }

    mutating func set(_ frame: ChoirFrame, volume: Double) {
        if frame.beat != 0 && frame.beat != current.beat { drum = 1; drumPhase = 0 }
        current = frame
        output = min(1,max(0,volume))
    }

    mutating func sample() -> Float {
        var mix = 0.0
        vowel += (current.vowel-vowel)*glide
        volume += (output-volume)*glide
        for i in 0..<4 {
            let target = current.gain[i]
            gain[i] += (target-gain[i]) * (target > gain[i] ? attack : release)
            if gain[i] < 0.00001 { gain[i] = 0; continue }
            if current.pitch[i] > 0 {
                if pitch[i] == 0 || gain[i] < 0.002 { pitch[i] = current.pitch[i] }
                else { pitch[i] += (current.pitch[i]-pitch[i])*glide }
            }
            vibrato[i] += vibratoSpeed[i]
            if vibrato[i] >= 1 { vibrato[i] -= 1 }
            let drift = 1+0.0032*Self.shimmer[Int(vibrato[i]*1024) & 1023]
            phase[i] += pitch[i] * drift / sampleRate
            if phase[i] >= 1 { phase[i] -= 1 }
            mix += Self.vowels[i].voice(phase[i],vowel)*gain[i]*0.31
        }
        if drum > 0.0001 {
            noise = 1664525 &* noise &+ 1013904223
            let rustle = Double(noise)/Double(UInt32.max)-0.5
            drumPhase += (67+drum*drum*143)/sampleRate
            if drumPhase >= 1 { drumPhase -= 1 }
            let fundamental = Self.shimmer[Int(drumPhase*1024) & 1023]
            mix += 0.55*drum*fundamental+rustle*0.39*drum*drum*drum
            drum *= drumDecay
        }
        let value = mix*volume
        return Float(value/(1+abs(value)*0.55))
    }
}

extension Performance {
    /// 16-bit mono PCM with sample-accurate events and the recorded release tail.
    func wave(sampleRate: Int = 44100) -> Data {
        guard valid, (16000...96000).contains(sampleRate) else { return Data() }
        let samples = Int((duration*Double(sampleRate)).rounded())
        var data = Data(capacity:44+samples*2)
        func field<T: FixedWidthInteger>(_ number: T) {
            var little = number.littleEndian
            withUnsafeBytes(of:&little) { data.append(contentsOf:$0) }
        }
        data.append(contentsOf:"RIFF".utf8)
        field(UInt32(36+samples*2))
        data.append(contentsOf:"WAVEfmt ".utf8)
        field(UInt32(16)); field(UInt16(1)); field(UInt16(1))
        field(UInt32(sampleRate)); field(UInt32(sampleRate*2)); field(UInt16(2)); field(UInt16(16))
        data.append(contentsOf:"data".utf8)
        field(UInt32(samples*2))
        var synth = VocalSynth(sampleRate:Double(sampleRate))
        var buffer = [Int16](repeating:0,count:samples)
        var index = 0
        for n in buffer.indices {
            while index < events.count && Double(n) >= events[index].at*Double(sampleRate) {
                synth.set(events[index].frame,volume:0.91)
                index += 1
            }
            buffer[n] = Int16(clamping:Int(synth.sample()*32767)).littleEndian
        }
        buffer.withUnsafeBytes { data.append(contentsOf:$0) }
        return data
    }
}
