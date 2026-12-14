import SwiftUI

/// Original artwork for the first four recordings in Spoken Verse. All paths
/// share a 200 pt em square to keep large and thumbnail editions identical.
struct VerseScene: View {
    let id: String
    private let paper: UInt32 = 0xFFF3D7
    private let navy: UInt32 = 0x163148

    var body: some View {
        Canvas { graphics, size in
            graphics.scaleBy(x: size.width / 200, y: size.height / 200)
            var art = Ink(context: graphics)
            switch id {
            case "daffodils": field(&art)
            case "dover": sea(&art)
            case "shadow": street(&art)
            default: bird(&art)
            }
            // Fine, deterministic flecks reproduce the paper grain without
            // making the cover flicker as the shelf scrolls.
            var seed: UInt32 = 1147
            func next() -> CGFloat {
                seed = 1664525 &* seed &+ 1013904223
                return CGFloat(seed >> 16) / 65536
            }
            for shade in [paper, navy] {
                var grain = Path()
                for _ in 0..<520 {
                    let dot = 0.22 + 0.49 * next()
                    grain.addRect(CGRect(x: next() * 200, y: next() * 200, width: dot, height: dot))
                }
                art.context.fill(grain, with: .color(Color(rgb: shade).opacity(0.17)))
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }

    private struct Ink {
        var context: GraphicsContext
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: UInt32) {
            context.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(Color(rgb: color)))
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ color: UInt32) {
            let bounds = CGRect(x: x-rx, y: y-ry, width: 2*rx, height: 2*ry)
            context.fill(Path(ellipseIn: bounds), with: .color(Color(rgb: color)))
        }
        func shape(_ color: UInt32, _ coordinates: [CGFloat]) {
            var path = Path()
            path.move(to: CGPoint(x: coordinates[0], y: coordinates[1]))
            for i in stride(from: 2, to: coordinates.count, by: 2) {
                path.addLine(to: CGPoint(x: coordinates[i], y: coordinates[i+1]))
            }
            path.closeSubpath()
            context.fill(path, with: .color(Color(rgb: color)))
        }
        func arc(_ color: UInt32, _ weight: CGFloat, _ x: CGFloat, _ y: CGFloat,
                 _ cx: CGFloat, _ cy: CGFloat, _ endX: CGFloat, _ endY: CGFloat) {
            var p = Path()
            p.move(to: CGPoint(x: x, y: y))
            p.addQuadCurve(to: CGPoint(x: endX, y: endY), control: CGPoint(x: cx, y: cy))
            context.stroke(p, with: .color(Color(rgb: color)), lineWidth: weight)
        }
    }

    private func field(_ a: inout Ink) {
        a.rect(0,0,200,200,0xFFE5AB)
        a.oval(149,88,27,27,0xF19755)
        a.shape(0x83A487,[0,105,24,99,68,103,103,89,138,99,175,90,200,90,200,146,0,146])
        a.shape(0x407563,[0,91,23,84,48,93,80,96,117,117,200,106,200,160,0,160])
        a.shape(0x164E49,[0,141,30,119,59,114,84,118,113,109,148,119,177,118,200,127,200,200,0,200])
        for i in 0..<33 {
            let x = CGFloat((i * 47) % 206) - 3
            let y = CGFloat((i * 13) % 31 + 123)
            a.arc(0x91A84C,1,x,y,x+5,y+12,x+7,y+34)
            a.oval(x,y,2,1.5,0xFFE46A)
        }
        let flowers: [(CGFloat,CGFloat,CGFloat)] = [(17,108,10),(53,74,14),(82,108,10),(143,132,14),(178,102,8)]
        for (x,y,r) in flowers {
            a.arc(0x92B14D,2.6,x,y,x+r,y+23,x+r*0.6,167)
            a.shape(0x78953A,[x+3,165,x-10,y+26,x+4,146,x+8,162])
            for i in 0..<6 {
                let angle = CGFloat(i)*CGFloat.pi/3
                let cx = x+cos(angle)*r*0.64
                let cy = y+sin(angle)*r*0.64
                a.oval(cx,cy,r*0.51,r*0.51,i.isMultiple(of:2) ? 0xFFCF28 : 0xFFF379)
            }
            a.oval(x+1,y,r*0.56,r*0.52,0xF28320)
            a.oval(x+3,y,r*0.28,r*0.3,0xB75718)
        }
        a.rect(0,167,200,33,0x164E49)
    }

    private func sea(_ a: inout Ink) {
        a.rect(0,0,200,200,0xDDEBE8)
        a.oval(138,84,18,18,paper)
        a.rect(0,107,200,93,0x568795)
        a.shape(0xC1C8BC,[0,81,49,89,87,103,98,109,47,125,0,126])
        a.shape(0xF9F3DD,[0,70,23,76,69,93,70,114,52,122,50,102,41,120,0,134])
        a.shape(0x75887F,[0,65,42,79,66,92,32,84,11,79,0,91])
        a.shape(0x2D5568,[0,120,21,119,36,132,74,143,132,142,178,126,200,125,200,200,0,200])
        for i in 0..<46 {
            let x = CGFloat((i*79)%169)+14
            let y = CGFloat(i%14)*3.7 + 111
            let w = CGFloat((i*7)%21)+6
            a.arc(i%3 == 0 ? paper : 0x90B4B7,0.78,x,y,x+w*0.5,y-2,x+w,y)
        }
        for v in [CGPoint(x:98,y:78),CGPoint(x:113,y:70),CGPoint(x:174,y:86)] {
            a.arc(navy,1,v.x-7,v.y-2,v.x-2,v.y-3,v.x,v.y)
            a.arc(navy,1,v.x,v.y,v.x+1,v.y-5,v.x+7,v.y-4)
        }
        a.rect(0,166,200,34,navy)
    }

    private func street(_ a: inout Ink) {
        a.rect(0,0,200,200,0xF6C54D)
        a.oval(127,89,29,29,paper)
        a.shape(0xDD683C,[0,77,40,84,40,107,64,107,64,127,0,172])
        a.shape(0xA04438,[0,52,27,72,27,133,0,151])
        a.shape(0xE27B47,[200,78,160,91,160,110,145,110,145,124,200,157])
        a.shape(0xAF523F,[200,61,179,78,179,139,200,157])
        a.shape(0xF0A158,[0,154,78,116,139,116,200,155,200,200,0,200])
        a.shape(0x94444B,[99,138,106,137,80,154,61,173,35,179,14,175,45,159,73,151])
        a.oval(28,177,19,10,0x94444B)
        a.oval(104,94,7,8,navy)
        a.shape(navy,[97,101,109,99,112,121,119,134,113,136,104,123,97,140,89,140,98,119])
        a.arc(navy,4,101,103,90,106,89,115)
        a.arc(navy,4,108,102,117,110,122,108)
        a.shape(0xB83F35,[95,99,107,95,117,97,145,89,125,103,103,101])
        a.rect(0,174,200,26,0x52283D)
    }

    private func bird(_ a: inout Ink) {
        a.rect(0,0,200,200,0x176379)
        a.oval(100,115,52,52,0xE9DBAA)
        a.shape(0xE96D31,[55,76,102,101,132,123,107,147,78,119])
        a.shape(0x183B54,[28,54,83,86,90,105,50,86])
        a.shape(0x078890,[61,78,110,84,132,119,113,120,85,98])
        a.shape(0x164664,[105,117,70,125,32,116,15,92,56,106,86,92])
        a.shape(0x04A69E,[98,115,58,120,29,108,62,110,82,100])
        a.shape(0x143651,[106,91,101,55,142,81,132,110])
        a.shape(0x26B7C4,[110,92,110,72,134,84,125,114])
        a.oval(126,123,20,18,navy)
        a.oval(125,127,16,13,0xD45B21)
        a.shape(paper,[94,113,127,120,123,129,104,128])
        a.shape(navy,[137,123,183,156,134,134])
        a.oval(133,121,4.3,4.3,paper)
        a.oval(134,121,2.8,2.8,navy)
        for j in 0..<6 {
            let x = CGFloat(j)*5
            a.arc(0x95E3D3,1.4,111+x,83+x*0.42,116+x,91+x*0.4,115+x,100+x*0.4)
        }
        a.rect(0,169,200,31,0x14485B)
    }
}
