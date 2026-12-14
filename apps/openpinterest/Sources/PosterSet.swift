import UIKit
import SwiftUI

enum PosterSet {
    static func insert(into library: [PhotoIdea]) -> [PhotoIdea] {
        var ideas = library
        ideas.insert(roll,at:0)
        ideas.insert(orbit,at:min(3,ideas.count))
        ideas.insert(steps,at:min(11,ideas.count))
        return ideas
    }

    static let roll = PhotoIdea(
        id:"roll",asset:"poster:roll",width:720,height:1300,title:"Find your rhythm",
        caption:"A warm, dark poster with a stripe for every instrument. To try the effect, trace one long curve, then echo it in brighter colors.",
        category:"Design",tags:["poster","wave","typography","graphic","abstract","rainbow"],colors:["Yellow","Pink","Black","Blue"],
        samples:[0x265A67,0xEEB73C,0xA34587,0x131E21,0xAE8B52,0x171C1B,0x171C1B,0xBC733E,0x188C8D],
        curator:"Kira Stone",credit:"OpenPinterest · Original artwork",license:"Original app artwork",source:"",original:"Find your rhythm"
    )
    static let orbit = PhotoIdea(
        id:"orbit",asset:"poster:orbit",width:720,height:1020,title:"Midnight orbit",
        caption:"A study of a distant moon in layered shades of purple. A single rim of reflected light turns a flat circle into a glowing planet.",
        category:"Astronomy",tags:["planet","moon","space","stars","wallpaper","digital art"],colors:["Purple","Black","Pink"],
        samples:[0x100B20,0x130C21,0x10051B,0xA54BC0,0x522659,0x8F4CBD,0x3F1363,0x8536A7,0x231332],
        curator:"Indigo Lane",credit:"OpenPinterest · Original artwork",license:"Original app artwork",source:"",original:"Midnight orbit"
    )
    static let steps = PhotoIdea(
        id:"steps",asset:"poster:steps",width:800,height:1050,title:"Shape and shadow",
        caption:"A handful of cut-paper shapes, bricks of orange and a ladder in sea blue. A warm off-white backing pulls the pieces together.",
        category:"Art",tags:["poster","orange","abstract","wall art","paper","cutouts"],colors:["White","Orange","Blue"],
        samples:[0xF1E4C9,0xEA8248,0xF2D29B,0xA68E72,0xECDAA2,0x1C5362,0xF1E6D4,0x4A6770,0xAD6432],
        curator:"Marin Ellis",credit:"OpenPinterest · Original artwork",license:"Original app artwork",source:"",original:"Shape and shadow"
    )

    @MainActor static func render(_ idea:PhotoIdea) -> UIImage {
        let size = CGSize(width:idea.width,height:idea.height)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size:size,format:format)
        return image.image { renderer in
            let context = renderer.cgContext
            switch idea.id {
            case "roll": ribbons(context,size:size)
            case "orbit": stars(context,size:size)
            default: shapes(context,size:size)
            }
        }
    }

    private static func ribbons(_ context: CGContext,size:CGSize) {
        let palette = [0x1D8385,0x2EAFAB,0x80D8C4,0xFFFFAF,0xFFAE36,0xF4683E,0xC73C63,0x892C86,0x63347B,0x333A69]
        context.setFillColor(UIColor(pin:0x111C1C).cgColor)
        context.fill(CGRect(origin:.zero,size:size))
        for row in 0..<25 {
            let t = CGFloat(row)/24
            let x = 80+570*t
            context.beginPath()
            context.move(to:CGPoint(x:x-170,y:-70))
            context.addCurve(to:CGPoint(x:485+t*98,y:430+t*130),
                             control1:CGPoint(x:x+130,y:175),control2:CGPoint(x:490-300*t,y:90+t*125))
            context.addCurve(to:CGPoint(x:225+t*133,y:860+t*120),
                             control1:CGPoint(x:870-t*82,y:665+t*92),control2:CGPoint(x:315-t*140,y:660+t*130))
            context.addCurve(to:CGPoint(x:860-t*465,y:1430),
                             control1:CGPoint(x:75-60*t,y:1105-t*175),control2:CGPoint(x:760-t*554,y:1018+t*102))
            context.setStrokeColor(UIColor(pin:palette[row%palette.count]).cgColor)
            context.setLineWidth(29-t*10)
            context.strokePath()
        }
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .right
        paragraph.lineSpacing = -11
        let attrs:[NSAttributedString.Key:Any] = [
            .font:UIFont.systemFont(ofSize:89,weight:.black),
            .foregroundColor:UIColor(pin:0xFFE79E),
            .kern:-5.5,.paragraphStyle:paragraph
        ]
        ("FIND YOUR\nRHYTHM" as NSString).draw(in:CGRect(x:26,y:440,width:650,height:260),withAttributes:attrs)
        noise(context,size:size)
    }

    private static func stars(_ context: CGContext,size:CGSize) {
        let space = CGColorSpaceCreateDeviceRGB()
        let bounds = CGRect(origin:.zero,size:size)
        let center = CGPoint(x:425,y:525)
        let sky = CGGradient(colorsSpace:space,colors:[UIColor(pin:0xDF6DED).cgColor,UIColor(pin:0x5B1C70).cgColor,
                                                          UIColor(pin:0x0C0717).cgColor] as CFArray,locations:[0,0.33,1])!
        context.drawRadialGradient(sky,startCenter:center,startRadius:0,endCenter:center,endRadius:540,options:.drawsAfterEndLocation)
        let horizon = UIColor(pin:0xD36CFA)
        for i in 0..<460 {
            let x = (i*117+443*i*i)%720, y = (i*271+i*i*7)%1020
            context.setFillColor(UIColor.white.withAlphaComponent(CGFloat((i*7)%12)/17).cgColor)
            context.fillEllipse(in:CGRect(x:x,y:y,width:2+i%3,height:2+i%3))
        }
        context.saveGState()
        context.translateBy(x:393,y:589)
        context.rotate(by:-0.24)
        for i in 0..<19 {
            let r = 322+CGFloat(i)*15
            context.setStrokeColor(horizon.withAlphaComponent(i.isMultiple(of:5) ? 0.75 : 0.29).cgColor)
            context.setLineWidth(CGFloat(i%2)*8+2)
            context.strokeEllipse(in:CGRect(x:-r,y:-r*0.23,width:2*r,height:r*0.46))
        }
        context.restoreGState()
        context.saveGState()
        let disk = CGRect(x:184,y:291,width:486,height:486)
        context.addEllipse(in:disk); context.clip()
        let moon = CGGradient(colorsSpace:space,colors:[UIColor(pin:0x090A20).cgColor,UIColor(pin:0x281037).cgColor,
                                                           UIColor(pin:0x7F42C9).cgColor,UIColor(pin:0xDCA4FD).cgColor] as CFArray,
                              locations:[0,0.53,0.94,1])!
        context.drawRadialGradient(moon,startCenter:CGPoint(x:552,y:490),startRadius:20,endCenter:CGPoint(x:476,y:521),endRadius:299,options:[.drawsAfterEndLocation,.drawsBeforeStartLocation])
        context.restoreGState()
        for n in 0..<5 {
            let color = [0x763489,0x4D2978,0x3B2355,0x1E142F,0x10081F][n]
            context.setFillColor(UIColor(pin:color).cgColor)
            context.beginPath()
            context.move(to:CGPoint(x:0,y:bounds.maxY))
            for j in 0...120 {
                let x = CGFloat(j*6)
                let y = 860 + CGFloat(n*40) + sin(x/100+CGFloat(n))*40 + CGFloat((j*73+n*41)%41)
                context.addLine(to:CGPoint(x:x,y:y))
            }
            context.addLine(to:CGPoint(x:bounds.maxX,y:bounds.maxY)); context.closePath(); context.fillPath()
        }
        noise(context,size:size)
    }

    private static func shapes(_ context: CGContext,size:CGSize) {
        context.setFillColor(UIColor(pin:0xF5E7D0).cgColor)
        context.fill(CGRect(origin:.zero,size:size))
        context.setFillColor(UIColor(pin:0xE06731).cgColor)
        context.fillEllipse(in:CGRect(x:290,y:102,width:347,height:347))
        context.setFillColor(UIColor(pin:0x31716C).cgColor)
        context.fill(CGRect(x:96,y:398,width:271,height:526))
        context.setFillColor(UIColor(pin:0xEDB946).cgColor)
        context.fillEllipse(in:CGRect(x:221,y:476,width:466,height:466))
        context.setLineWidth(17)
        context.setStrokeColor(UIColor(pin:0x162F3C).cgColor)
        for i in 0..<6 {
            let p = CGFloat(i*34)
            context.beginPath()
            context.move(to:CGPoint(x:64+p,y:636))
            context.addCurve(to:CGPoint(x:703,y:521+p),
                             control1:CGPoint(x:694-p,y:582),control2:CGPoint(x:163+p,y:163+p))
            context.strokePath()
        }
        noise(context,size:size)
    }

    private static func noise(_ context: CGContext,size:CGSize) {
        var seed: UInt64 = 0xF7AC
        for _ in 0..<8500 {
            seed = seed &* 6364136223846793005 &+ 1
            let x = CGFloat((seed >> 18)%UInt64(size.width)), y = CGFloat((seed >> 42)%UInt64(size.height))
            context.setFillColor(UIColor(white:seed.isMultiple(of:2) ? 0 : 1,alpha:0.075).cgColor)
            context.fill(CGRect(x:x,y:y,width:1.6,height:1.6))
        }
    }
}

extension UIColor {
    convenience init(pin: Int) {
        self.init(red:CGFloat((pin>>16)&255)/255,green:CGFloat((pin>>8)&255)/255,blue:CGFloat(pin&255)/255,alpha:1)
    }
}

extension Color {
    init(pin: Int) { self.init(uiColor:UIColor(pin:pin)) }
    static let pinRed = Color(pin:0xE60023)
    static let pinGray = Color(pin:0xEFEFEF)
    static let pinText = Color(pin:0x171717)
}
