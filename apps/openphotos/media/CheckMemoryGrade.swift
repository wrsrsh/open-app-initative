import Foundation

@main
struct CheckMemoryGrade {
    static func main() throws {
        var checks = 0
        for look in Look.allCases {
            guard let grade = MemoryGrade(look) else {
                precondition(look == .original)
                continue
            }
            var last = -1.0
            for step in 0...1024 {
                let input = Double(step) / 1024
                let output = (input-0.5) * grade.gain + 0.5 + grade.brightness
                precondition(abs(output - (input * grade.gain + grade.black)) < 1e-12)
                precondition(output > last)
                if input >= 0.01 && input <= 0.85 { precondition(output > 0 && output <= 1) }
                last = output
                checks += 1
            }
            let data = try JSONEncoder().encode(look)
            let restored = try JSONDecoder().decode(Look.self,from:data)
            precondition(grade == MemoryGrade(restored))
        }
        for family in [[Look.vivid, .vividWarm, .vividCool], [.dramatic, .dramaticWarm, .dramaticCool],
                       [.fade, .warmFade, .coolFade]] {
            let base = MemoryGrade(family[0])!
            let warm = MemoryGrade(family[1])!
            let cool = MemoryGrade(family[2])!
            precondition(base.black == warm.black && base.black == cool.black)
            precondition(base.gain == warm.gain && base.gain == cool.gain)
            precondition(warm.kelvin > base.kelvin && base.kelvin > cool.kelvin)
        }
        print("Checked \(checks) memory tone values, smooth ramps, shadow detail and saved look names")
    }
}
