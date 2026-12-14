import Foundation

@main
enum MemoryChecks {
    static func main() throws {
        // Keep the still writer's local clock separate from the exported film.
        let film = try MemoryTimeline(movieLengths: [nil, 0.25, nil, 1.001, nil], photoSeconds: 2.5)
        precondition(film.duration == 5251 && film.stillTime == 4500)
        precondition(film.clips.map(\.index) == Array(0...4))
        precondition(film.clips.map(\.start) == [0, 1500, 1650, 3150, 3751])
        precondition(film.clips.map(\.stillOffset) == [0, nil, 1500, nil, 3000])
        precondition(film.clips.last?.end == film.duration)
        for (left, right) in zip(film.clips, film.clips.dropFirst()) {
            precondition(left.end == right.start)
        }
        let movies = try MemoryTimeline(movieLengths: [0.5, 1.5], photoSeconds: 0)
        precondition(movies.stillTime == 0 && movies.seconds == 2)
        let oneFrame = try MemoryTimeline(movieLengths: [1.0 / 600], photoSeconds: 4)
        precondition(oneFrame.duration == 1)
        do {
            _ = try MemoryTimeline(movieLengths: [], photoSeconds: 1)
            preconditionFailure("Empty film was accepted")
        } catch MemoryTimeline.Problem.empty {}
        for bad in [0.0, -1, 0.0001, .nan, .infinity, -.infinity, 1e24] {
            for source: [Double?] in [[bad], [1, nil]] {
                do {
                    _ = try MemoryTimeline(movieLengths: source, photoSeconds: bad)
                    preconditionFailure("Invalid clip was accepted")
                } catch MemoryTimeline.Problem.duration {}
            }
        }
        do {
            _ = try MemoryTimeline(movieLengths: [1e16, 1e16], photoSeconds: 2)
            preconditionFailure("The combined film must fit its clock")
        } catch MemoryTimeline.Problem.duration {}

        // The final loop of a soundtrack must be trimmed, even for a one-tick tail.
        for ticks: Int64 in [-1, 0, 1, 150, 525, 5250, 5251, 7000, .max] {
            let loops = Array(film.repeatLengths(ticks))
            if ticks <= 0 {
                precondition(loops.isEmpty)
            } else {
                precondition(loops.reduce(0, +) == film.duration)
                precondition(loops.dropLast().allSatisfy { $0 == ticks })
                precondition((1...ticks).contains(loops.last!))
            }
        }

        let example = ["a", "hidden", "b", "trash", "c"]
        let visible: Set<String> = ["a", "b", "c"]
        func order(_ ids: [String]) -> [String] {
            SlideSequence.merging(ids, into: example, visible: visible)
        }
        precondition(order(["c", "b", "a", "new"]) == ["c", "hidden", "b", "trash", "a", "new"])
        precondition(order(["b"]) == ["b", "hidden", "trash"])
        precondition(order([]) == ["hidden", "trash"])

        let sizes = [CGSize(width: 390, height: 844), CGSize(width: 1080, height: 1920),
                     CGSize(width: 2400, height: 1500), CGSize(width: 500, height: 500)]
        for source in sizes {
            for box in sizes {
                for card in [true, false] {
                    let fit = MemoryTimeline.frame(source, in: box, closeUp: false, card: card)
                    let zoom = MemoryTimeline.frame(source, in: box, closeUp: true, card: card)
                    precondition(fit.width <= box.width + 1e-8 && fit.height <= box.height + 1e-8)
                    precondition(zoom.width + 1e-8 >= fit.width && zoom.height <= box.height + 1e-8)
                    for frame in [fit, zoom] {
                        precondition(abs(frame.width / frame.height - source.width / source.height) < 1e-8)
                        precondition(abs(frame.midX - box.width / 2) < 1e-8)
                        precondition(frame.minY > -1e-8 && frame.maxY < box.height + 1e-8)
                    }
                }
            }
        }
        precondition(MemoryTimeline.frame(.zero, in: sizes[0], closeUp: true) == .zero)
        print("Passed memory timing, soundtrack loops, framing and reversible slide order")
    }
}
