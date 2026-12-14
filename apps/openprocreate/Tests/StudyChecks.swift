import Foundation

extension StudyPlate {
    static func check(previewDirectory: String? = nil) throws {
        for study in Study.allCases {
            let h = study.landscape ? 750 : 1250
            var output = "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"1000\" height=\"\(h)\">"
            var counts = [Int]()
            for p in 0...2 {
                var count = 0
                let plate = StudyPlate { points, color, width, alpha in
                    precondition(points.count > 1 && points.allSatisfy { $0.0.isFinite && $0.1.isFinite })
                    precondition((0...1).contains(alpha) && (0...0xFFFFFF).contains(color))
                    count += 1
                    guard previewDirectory != nil else { return }
                    let coords = points.map { "\(Int($0.0)),\(Int($0.1))" }.joined(separator:" ")
                    let hex = Pigment(color).hex
                    if width == 0 {
                        output += "<polygon points=\"\(coords)\" fill=\"#\(hex)\" opacity=\"\(alpha)\"/>"
                    } else {
                        output += "<polyline points=\"\(coords)\" fill=\"none\" stroke=\"#\(hex)\" stroke-width=\"\(width)\" stroke-linecap=\"round\" opacity=\"\(alpha)\"/>"
                    }
                }
                plate.paint(study, plane: p)
                precondition(count > 400)
                counts.append(count)
            }
            if let previewDirectory {
                let name = study.rawValue.replacingOccurrences(of:" ", with:"-")
                try (output+"</svg>").write(toFile:"\(previewDirectory)/\(name).svg", atomically:true, encoding:.utf8)
            }
            print(study.rawValue, counts)
        }
    }
}
