import Foundation

// Run from tools/export-icons.sh with the same lighting and geometry as the forecast.
@main
struct WeatherIcon {
    static func main() throws {
        for skin in [WeatherSkin.graphite, .play] {
            let density = 5
            let cloud = WeatherSculpture.cloud(.cloudy, day: true, skin: skin, density: density)
            let side = 2048
            let title = skin == .play ? "AppIconPlay" : "AppIcon"
            var image = Data("P6\n\(side) \(side)\n255\n".utf8)
            var rgb = [UInt8](repeating: 0, count: side * side * 3)
            for y in 0..<side {
                let py = Double(y) / Double(side)
                for x in 0..<side {
                    let px = Double(x) / Double(side)
                    let i = (y * side + x) * 3
                    let warm = skin == .play
                    let shade = (0.4 * px + 0.6 * py)
                    var color = warm ? SIMD3<Double>(255,246,219) : SIMD3<Double>(244,239,229)
                    color -= SIMD3<Double>(2,5,7) * shade
                    let sx = (px - 0.603) / 0.225
                    let sy = (py - 0.372) / 0.225
                    let r = sx * sx + sy * sy
                    if r <= 1 {
                        let shine = max(0, (1 - r).squareRoot() * 0.55 - sy * 0.76 - sx * 0.12)
                        color = warm ? SIMD3(255,115+31*shine,19+17*shine) : SIMD3(255,156+34*shine,33+35*shine)
                    }
                    let tx = Int(Double(x - side/2) * 1.085) + cloud.width / 2
                    let ty = Int(Double(y - 1240) * 1.085) + cloud.height / 2
                    if tx >= 0, tx < cloud.width, ty >= 0, ty < cloud.height {
                        let j = 4 * (ty * cloud.width + tx)
                        if cloud.rgba[j+3] > 0 {
                            color = SIMD3(Double(cloud.rgba[j]), Double(cloud.rgba[j+1]), Double(cloud.rgba[j+2]))
                        }
                    }
                    for c in 0..<3 { rgb[i+c] = UInt8(clamping: Int(color[c])) }
                }
            }
            image.append(contentsOf: rgb)
            try image.write(to: URL(fileURLWithPath: CommandLine.arguments[1]+"/"+title+".ppm"))
        }
    }
}
