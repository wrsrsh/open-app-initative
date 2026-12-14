import Foundation

extension WeatherSculpture {
    static func verifyMaterials(directory: String?) throws {
        for skin in WeatherSkin.allCases {
            let cloud = self.cloud(skin == .play ? .mostly : .cloudy,day:true,skin:skin,density:1)
            let digits: [Character] = skin == .play ? ["2","1"] : skin == .chroma ? ["1","1"] : ["9"]
            let glyphs = digits.enumerated().map { index, value in
                numeral(value,skin:skin,density:1,alternate:index == 1)
            }
            if skin == .chroma {
                let changed = zip(glyphs[0].rgba,glyphs[1].rgba).filter { $0.0 != $0.1 }.count
                precondition(changed > 1_000)
                for glyph in glyphs {
                    var cool = 0, warm = 0, shadow = 0
                    for column in 0..<glyph.width {
                        for row in 0..<glyph.height {
                            let index = (row * glyph.width + column) * 4
                            if glyph.rgba[index+3] == 0 { continue }
                            let red = Int(glyph.rgba[index]),blue = Int(glyph.rgba[index+2])
                            if row < 125, blue > red + 48 { cool += 1 }
                            if row > 240, red > blue + 48 { warm += 1 }
                            if (135...215).contains(row), red < 40 && blue < 70 { shadow += 1 }
                        }
                    }
                    precondition(cool > 600 && warm > 420 && shadow > 1_200)
                }
            }
            for object in [cloud]+glyphs {
                let coverage = stride(from:3,to:object.rgba.count,by:4).filter { object.rgba[$0] == 255 }.count
                precondition(coverage > 3000 && coverage < object.width*object.height)
            }
            guard let directory else { continue }
            let width = 392, height = 620
            let base: [UInt8] = skin.light ? [238,231,218] : [35,33,36]
            var pixels: [UInt8] = []
            pixels.reserveCapacity(width*height*3)
            for _ in 0..<(width*height) { pixels.append(contentsOf:base) }
            func insert(_ image: SkyBitmap,at x: Int,_ y: Int) {
                for row in 0..<image.height {
                    for column in 0..<image.width {
                        let src = 4*(row*image.width+column)
                        let dst = 3*((y+row)*width+x+column)
                        if image.rgba[src+3] > 0 {
                            for i in 0..<3 { pixels[dst+i] = image.rgba[src+i] }
                        }
                    }
                }
            }
            insert(cloud,at:0,8)
            for (index,bitmap) in glyphs.enumerated() { insert(bitmap,at:(width-129*glyphs.count)/2+129*index,245) }
            var data = Data("P6\n\(width) \(height)\n255\n".utf8)
            data.append(contentsOf:pixels)
            try data.write(to:URL(fileURLWithPath:directory+"/"+skin.rawValue+".ppm"))
        }
        for digit in "12359" {
            let study = numeral(digit,skin:.play,density:1)
            let filled = stride(from:3,to:study.rgba.count,by:4).filter { study.rgba[$0] == 255 }.count
            precondition(filled >= 13_000 && filled < 35_000)
        }
        for number in "0123456789-" {
            let glyph = numeral(number,skin:.graphite,density:1)
            precondition(glyph.rgba.contains(255))
        }
        print("Weather sculptures passed silhouette coverage across eleven materials and all numerals")
    }
}
