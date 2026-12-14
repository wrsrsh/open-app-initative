import Foundation

@main
struct CheckMemoryTimeline {
    static func main() throws {
        let actual = try MemoryTimeline(movieLengths: [12, nil, nil], photoSeconds: 6)
        precondition(actual.duration == 14_400 && actual.seconds == 24)
        precondition(actual.clips.map(\.stillOffset) == [nil, 0, 3600])
        precondition(actual.clips.map(\.start) == [0, 7200, 10800])
        precondition(Array(actual.repeatLengths(6000)) == [6000, 6000, 2400])
        precondition(Array(actual.repeatLengths(14400)) == [14400])
        precondition(Array(actual.repeatLengths(20000)) == [14400])
        precondition(Array(actual.repeatLengths(0)).isEmpty)
        for signature in 0..<1024 {
            let mixed: [Double?] = (0..<10).map { index in
                (signature & (1 << index)) == 0 ? nil : Double(index) + 0.375
            }
            for duration in [2.0, 4, 6, 10] {
                let result = try MemoryTimeline(movieLengths: mixed, photoSeconds: duration)
                precondition(result.clips.count == mixed.count && result.clips[0].start == 0)
                for (left, right) in zip(result.clips, result.clips.dropFirst()) {
                    precondition(left.end == right.start)
                }
                precondition(result.clips.last?.end == result.duration)
                precondition(result.repeatLengths(1513).reduce(0, +) == result.duration)
                let stillCount = Int64(mixed.filter { $0 == nil }.count)
                precondition(result.stillTime == stillCount * Int64(duration) * 600)
            }
        }
        for bad in [-1.0, 0, Double.nan, .infinity, .greatestFiniteMagnitude] {
            precondition((try? MemoryTimeline(movieLengths: [bad], photoSeconds: 4)) == nil)
            precondition((try? MemoryTimeline(movieLengths: [nil], photoSeconds: bad)) == nil)
        }
        precondition((try? MemoryTimeline(movieLengths: [], photoSeconds: 4)) == nil)
        let canvas = CGSize(width: 720, height: 1280)
        let image = CGSize(width: 800, height: 600)
        let fit = MemoryTimeline.frame(image, in: canvas, closeUp: false)
        let crop = MemoryTimeline.frame(image, in: canvas, closeUp: true)
        let portrait = MemoryTimeline.frame(CGSize(width: 600, height: 1800), in: canvas, closeUp: true)
        precondition(fit == CGRect(x: 0, y: 370, width: 720, height: 540))
        precondition(crop.width > fit.width && crop.midX == fit.midX && crop.midY == fit.midY)
        precondition(portrait.height == 1280 && portrait.width < 720)
        print("4,096 image and movie timelines, durations, soundtrack boundaries and centered framing passed")
    }
}
