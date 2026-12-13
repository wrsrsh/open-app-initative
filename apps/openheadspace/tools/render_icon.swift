/// Regenerate the original, opaque app icon with macOS Core Graphics.
/// Run with "swift apps/openheadspace/tools/render_icon.swift" from the repository root.
import CoreGraphics
import ImageIO
import Foundation

let path = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Sources/Resources/Assets.xcassets/AppIcon.appiconset/OpenHeadspace.png")
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
let c = CGContext(data: nil, width: 1024, height: 1024, bitsPerComponent: 8, bytesPerRow: 4096,
                  space: colorSpace, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
c.setShouldAntialias(true)
c.translateBy(x: 0, y: 1024)
c.scaleBy(x: 1, y: -1)
c.setLineCap(.round)
func color(_ rgb: UInt32) -> CGColor {
    CGColor(colorSpace: colorSpace,
            components: [CGFloat((rgb >> 16) & 255) / 255,
                         CGFloat((rgb >> 8) & 255) / 255,
                         CGFloat(rgb & 255) / 255, 1])!
}
func gradient(_ top: UInt32, _ bottom: UInt32, _ y: CGFloat = 0, _ height: CGFloat = 1024) {
    let g = CGGradient(colorsSpace: colorSpace, colors: [color(top), color(bottom)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(g, start: CGPoint(x: 512, y: y), end: CGPoint(x: 512, y: y + height),
                         options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}
func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
    c.addEllipse(in: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r))
}
func cloud(_ x: CGFloat, _ y: CGFloat, _ scale: CGFloat, _ top: UInt32, _ bottom: UInt32) {
    c.saveGState()
    c.translateBy(x: x, y: y)
    c.scaleBy(x: scale, y: scale)
    circle(-260, 5, 214)
    circle(-39, -40, 249)
    circle(184, 65, 179)
    c.addRect(CGRect(x: -432, y: 61, width: 766, height: 706))
    if x < 0 { c.addRect(CGRect(x: 0, y: 126, width: 643, height: 474)) }
    c.clip()
    gradient(top, bottom, -260, 480)
    c.restoreGState()
}
func star(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat) {
    c.move(to: CGPoint(x: x, y: y-size))
    for (a,b): (CGFloat, CGFloat) in [(1,0), (0,1), (-1,0), (0,-1)] {
        c.addQuadCurve(to: CGPoint(x: x + size*a, y: y + size*b), control: CGPoint(x: x, y: y))
    }
    c.setFillColor(color(0xfffbef))
    c.fillPath()
}
func arc(_ x0: CGFloat, _ x1: CGFloat, _ y: CGFloat, _ drop: CGFloat, _ width: CGFloat) {
    c.move(to: CGPoint(x: x0, y: y))
    c.addQuadCurve(to: CGPoint(x: x1, y: y), control: CGPoint(x: (x0+x1)*0.5, y: y+2*drop))
    c.setStrokeColor(color(0x37213b))
    c.setLineWidth(width)
    c.strokePath()
}

gradient(0xffbf00, 0xffdf54)
// Continue the cloud bank behind the sun so no sky shows through at its base.
c.setFillColor(color(0xffc4ce))
c.fill(CGRect(x: 178, y: 721, width: 665, height: 303))
star(275, 192, 79)
star(829, 339, 41)
circle(379, 139, 13)
circle(777, 208, 17)
c.setFillColor(color(0xfffbef))
c.fillPath()
cloud(-46, 616, 0.94, 0xfffbf1, 0xffacca)
cloud(1087, 671, 1.01, 0xfffbf4, 0xffb0c6)
c.saveGState()
circle(512, 575, 319)
c.clip()
gradient(0xff8211, 0xff5606, 289, 547)
c.restoreGState()
arc(389, 476, 481, 29, 29)
arc(548, 635, 481, 29, 29)
arc(334, 690, 544, 83, 30)
cloud(-17, 958, 1.16, 0xfffcf7, 0xffdfdc)
cloud(1020, 955, 1.02, 0xfffaf7, 0xffddd9)
c.saveGState()
c.move(to: CGPoint(x: -82, y: 934))
c.addQuadCurve(to: CGPoint(x: 1120, y: 915), control: CGPoint(x: 522, y: 694))
c.addLine(to: CGPoint(x: 1120, y: 1070))
c.addLine(to: CGPoint(x: -82, y: 1070))
c.closePath()
c.clip()
gradient(0xffffff, 0xfff8f0, 775, 249)
c.restoreGState()
let output = CGImageDestinationCreateWithURL(path as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(output, c.makeImage()!, nil)
precondition(CGImageDestinationFinalize(output))
