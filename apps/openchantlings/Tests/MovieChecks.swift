import Foundation

extension GroveMoviePlan {
    static func check(_ take: Performance) {
        // 100 ms of silence, a third, one muted part and a drum at 600 ms,
        // then 300 ms of natural decay in this exact take.
        let plan = Self(take,reduced:false,closeUp:true,withSound:true)!
        precondition(plan.sampleCount == 72_000 && plan.frameCount == 36)
        precondition(plan.sample(at:-1) == 0 && plan.sample(at:1000) == 72_000)
        precondition(plan.pose(at:2).energy == .zero && plan.pose(at:3).energy[2] > 0)
        precondition(plan.pose(at:14).beat == 0 && plan.pose(at:15).beat > 0.90)
        precondition(plan.pose(at:15).energy[2] == 0 && plan.pose(at:15).energy[1] > 0)
        precondition(plan.pose(at:20).beat > 0 && plan.pose(at:21).beat == 0)
        precondition(plan.pose(at:28).energy[1] > 0 && plan.pose(at:29).energy == .zero)
        precondition(plan.accepts(duration:1.5,size:size,videoCount:1,audioCount:1,audioDuration:1.5))
        precondition(!plan.accepts(duration:1.5,size:size,videoCount:1,audioCount:0,audioDuration:nil))
        precondition(!plan.accepts(duration:1.5,size:size,videoCount:1,audioCount:1,audioDuration:1.2))
        precondition(!plan.accepts(duration:1.5,size:.zero,videoCount:1,audioCount:1,audioDuration:1.5))
        precondition(!plan.accepts(duration:1.5,size:size,videoCount:2,audioCount:1,audioDuration:1.5))
        precondition(!plan.accepts(duration:.nan,size:size,videoCount:1,audioCount:1,audioDuration:1.5))

        let pcm = take.wave(sampleRate:rate)
        precondition(pcm.count == 44 + 2 * plan.sampleCount)
        let samples = pcm.dropFirst(44).withUnsafeBytes { Array($0.bindMemory(to:Int16.self)) }
        precondition(samples.prefix(4800).allSatisfy { $0 == 0 })
        precondition(samples[4800..<6000].contains { abs(Int($0)) > 100 })
        var frames = 0
        for time in [1.50, 1.50001, 1.50002, 2.00, 2.019, 7.24145, 120.3] {
            var varied = take
            varied.duration = time
            let silent = Self(varied,reduced:true,closeUp:false,withSound:false)!
            precondition(silent.pose(at:3).reduced)
            precondition(silent.accepts(duration:time,size:size,videoCount:1,audioCount:0,audioDuration:nil))
            precondition(!silent.accepts(duration:time,size:size,videoCount:1,audioCount:1,audioDuration:time))
            var lastSample = 0
            for n in 0..<silent.frameCount {
                let first = silent.sample(at:n)
                let next = silent.sample(at:n+1)
                precondition(first == lastSample && next > first && next - first <= 2000)
                precondition(abs(silent.pose(at:n).clock - Double(n)/24) < 1e-9)
                lastSample = next
                frames += 1
            }
            precondition(lastSample == Int((time*48_000).rounded()))
        }
        var invalid = take
        invalid.duration = .infinity
        precondition(Self(invalid,reduced:false,closeUp:false,withSound:true) == nil)
        print("Movie plan passed \(frames) frame boundaries, onset and release, aligned PCM and track validation.")
    }
}
