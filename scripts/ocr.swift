// swiftc -O scripts/ocr.swift -o .build/ocr
// Usage: .build/ocr <input directory of numbered screens> <private results directory>
import Foundation
import Vision

struct Segment: Codable {
    let text: String
    let confidence: Float
    let x, y, w, h: CGFloat
}

let args = CommandLine.arguments
guard args.count == 3 else { fatalError("Expected input directory and output directory") }
let files = FileManager.default
let source = URL(fileURLWithPath: args[1], isDirectory: true)
let destination = URL(fileURLWithPath: args[2], isDirectory: true)
try files.createDirectory(at: destination, withIntermediateDirectories: true)
let inputs = try files.contentsOfDirectory(at: source, includingPropertiesForKeys: nil)
    .filter { ["png","jpg","jpeg","webp"].contains($0.pathExtension.lowercased()) }
    .sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
var failed = 0
for (i, file) in inputs.enumerated() {
    autoreleasepool {
        let out = destination.appendingPathComponent(file.deletingPathExtension().lastPathComponent + ".json")
        if let prev = try? out.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
           let current = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate,
           prev > current { return }
        do {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["en-US"]
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(url: file, options: [:])
            try handler.perform([request])
            let rows: [Segment] = (request.results ?? []).compactMap { observation in
                guard let item = observation.topCandidates(1).first else { return nil }
                let r = observation.boundingBox
                return Segment(text: item.string, confidence: item.confidence, x: r.minX, y: 1-r.maxY, w: r.width, h: r.height)
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            try encoder.encode(rows).write(to: out, options: .atomic)
            if (i+1) % 25 == 0 { print("\(i+1)/\(inputs.count)"); fflush(stdout) }
        } catch {
            failed += 1
            print(file.lastPathComponent, error)
        }
    }
}
print("Scanned \(inputs.count) screens, \(failed) failed")
if failed != 0 { exit(1) }
