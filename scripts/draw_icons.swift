// Reproducible vector marks for OpenFlighty and OpenFlo. Run from the repository root.
import AppKit
import CoreGraphics
import Foundation

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
func color(_ value: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((value >> 16) & 255) / 255,
            green: CGFloat((value >> 8) & 255) / 255,
            blue: CGFloat(value & 255) / 255, alpha: a)
}
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
func gradient(_ ctx: CGContext, _ colors: [CGColor], _ a: CGPoint, _ b: CGPoint) {
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations:nil)!
    ctx.drawLinearGradient(gradient, start:a, end:b, options:[.drawsBeforeStartLocation, .drawsAfterEndLocation])
}
func draw(_ product: String, _ painter: (CGContext) -> Void) throws {
    let path = URL(fileURLWithPath:"apps/\(product.lowercased())/Sources/Resources/Assets.xcassets",isDirectory:true)
    let set = path.appendingPathComponent("AppIcon.appiconset",isDirectory:true)
    try FileManager.default.createDirectory(at:set,withIntermediateDirectories:true)
    let ctx = CGContext(data:nil,width:2048,height:2048,bitsPerComponent:8,bytesPerRow:0,
                        space:space, bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.translateBy(x:0,y:2048)
    ctx.scaleBy(x:2,y:-2)
    ctx.setLineJoin(.round)
    ctx.setLineCap(.round)
    painter(ctx)
    let final = CGContext(data:nil,width:1024,height:1024,bitsPerComponent:8,bytesPerRow:0,
                          space:space,bitmapInfo:CGImageAlphaInfo.noneSkipLast.rawValue)!
    final.interpolationQuality = .high
    final.draw(ctx.makeImage()!,in:CGRect(x:0,y:0,width:1024,height:1024))
    let png = NSBitmapImageRep(cgImage:final.makeImage()!).representation(using:.png,properties:[:])!
    try png.write(to:set.appendingPathComponent(product + ".png"))
    let info = ["author":"xcode","version":1] as [String:Any]
    let image = ["filename":product+".png","size":"1024x1024","platform":"ios","idiom":"universal"]
    for (url,contents) in [(path,["info":info] as [String:Any]),(set,["info":info,"images":[image]])] {
        let data = try JSONSerialization.data(withJSONObject:contents,options:[.prettyPrinted,.sortedKeys])
        try data.write(to:url.appendingPathComponent("Contents.json"))
    }
    print(product,png.count)
}
try draw("OpenFlighty") { ctx in
    gradient(ctx, [color(0x41D0FA), color(0x1584F6), color(0x123BB7)], p(210,-50), p(750,1050))
    ctx.setLineWidth(4.5)
    ctx.setStrokeColor(color(0xDEFAFF,0.22))
    for d: CGFloat in [0,124,271] {
        ctx.strokeEllipse(in:CGRect(x:104-d,y:100-d,width:820+2*d,height:820+2*d))
    }
    ctx.move(to:p(-40,880))
    ctx.addCurve(to:p(430,499),control1:p(248,951),control2:p(196,556))
    ctx.setStrokeColor(color(0xC6F7FF,0.93))
    ctx.setLineWidth(18)
    ctx.strokePath()
    ctx.setFillColor(white)
    ctx.fillEllipse(in:CGRect(x:203,y:717,width:57,height:57))
    ctx.setFillColor(color(0x218CF9))
    ctx.fillEllipse(in:CGRect(x:217,y:731,width:29,height:29))
    ctx.saveGState()
    ctx.setShadow(offset:CGSize(width:0,height:-14),blur:32,color:color(0x001D82,0.32))
    ctx.move(to:p(202,389))
    ctx.addLine(to:p(825,172))
    ctx.addQuadCurve(to:p(850,196),control:p(864,157))
    ctx.addLine(to:p(634,811))
    ctx.addQuadCurve(to:p(578,816),control:p(611,870))
    ctx.addLine(to:p(472,555))
    ctx.addLine(to:p(208,446))
    ctx.addQuadCurve(to:p(202,389),control:p(144,414))
    ctx.setFillColor(white)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.move(to:p(472,555))
    ctx.addLine(to:p(776,247))
    ctx.addLine(to:p(545,592))
    ctx.addLine(to:p(578,816))
    ctx.closePath()
    ctx.setFillColor(color(0xACDBFF))
    ctx.fillPath()
    ctx.move(to:p(473,556))
    ctx.addLine(to:p(656,373))
    ctx.addLine(to:p(430,538))
    ctx.setFillColor(color(0xE0F5FF))
    ctx.fillPath()
}
try draw("OpenFlo") { ctx in
    gradient(ctx,[color(0xFF917E),color(0xFF557C),color(0xDB376F)],p(-40,0),p(1050,998))
    // Two folds of a continuous ribbon, with an open center.
    ctx.saveGState()
    ctx.setShadow(offset:CGSize(width:0,height:-20),blur:35,color:color(0x9A123D,0.23))
    ctx.move(to:p(483,123))
    ctx.addCurve(to:p(815,560),control1:p(596,196),control2:p(815,363))
    ctx.addCurve(to:p(501,866),control1:p(816,742),control2:p(676,866))
    ctx.addCurve(to:p(207,615),control1:p(347,866),control2:p(212,763))
    ctx.addCurve(to:p(386,377),control1:p(201,496),control2:p(289,425))
    ctx.addCurve(to:p(483,123),control1:p(475,327),control2:p(520,245))
    ctx.closePath()
    ctx.setFillColor(white)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.move(to:p(407,704))
    ctx.addCurve(to:p(528,459),control1:p(350,579),control2:p(462,523))
    ctx.addCurve(to:p(608,341),control1:p(565,425),control2:p(592,391))
    ctx.addCurve(to:p(698,584),control1:p(671,444),control2:p(698,498))
    ctx.addCurve(to:p(407,704),control1:p(697,742),control2:p(508,788))
    ctx.closePath()
    ctx.clip()
    gradient(ctx,[color(0xFFA696),color(0xF3396A)],p(408,400),p(689,728))
    ctx.move(to:p(359,653))
    ctx.addCurve(to:p(652,536),control1:p(458,668),control2:p(613,661))
    ctx.addQuadCurve(to:p(374,783),control:p(596,752))
    ctx.setFillColor(color(0xFFE3E0))
    ctx.fillPath()
}
