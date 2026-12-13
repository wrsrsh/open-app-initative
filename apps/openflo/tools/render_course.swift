// A short original motion-graphics series. Compile on macOS from render_course.sh.
// No reference frames, stock music, account audio or journal data are inputs.
import Foundation
import CoreGraphics
import AppKit

struct Episode:Decodable { let id:String; let title:String; let heads:[String]; let seconds:Int }
let input=URL(fileURLWithPath:"apps/openflo/Sources/Resources/Lessons.json")
let episodes=try JSONDecoder().decode([Episode].self,from:Data(contentsOf:input))
let n=Int(CommandLine.arguments[1])!
let lesson=episodes[n]
let rate=24000
let roots=[50,55,53,57,48,52]
let motifs=[[0,7,12,16,14,7,9,4],[0,12,9,7,4,7,9,4],[9,7,4,2,0,7,4,2]]
// A damped bell and a softer octave with the third partial slightly stretched.
var pcm=Data(capacity:lesson.seconds*rate*2)
for i in 0..<(lesson.seconds*rate) {
    let t=Double(i)/Double(rate)
    let index=Int(t)
    var amplitude=0.0
    for j in max(0,index-4)...index {
        let age=t-Double(j)
        let midi=roots[n]+motifs[(n+j/8)%3][j%8]
        let pitch=440*pow(2,Double(midi-69)/12)
        let phase=age*pitch*2*Double.pi
        let env=min(1,age*28)*exp(-age*1.6)
        let chime=sin(phase)+0.28*sin(phase*2.007)+0.09*sin(phase*3.02)*exp(-age*4)
        amplitude+=env*chime*(j%4==0 ? 0.24:0.155)
    }
    let tail=min(1,(Double(lesson.seconds)-t)*1.9)
    var sample=Int16(clamping:Int(amplitude*tail*32767)).littleEndian
    withUnsafeBytes(of:&sample){pcm.append(contentsOf:$0)}
}
try pcm.write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
let space=CGColorSpace(name:CGColorSpace.sRGB)!
let w=540,h=960
let paper=0xfff9ef
let ink=0x302139
let palettes=[
    [0xffccb9,0xe96759,0x873441],[0xb2e1d0,0x368c85,0x225d60],
    [0xffdf9a,0xe68841,0x8a352b],[0xb6c9f5,0x667ab9,0x392e66],
    [0xe4cafa,0xaa68ad,0x592c64],[0xf5b9d2,0xe44c85,0x943755]
]
func color(_ x:Int,_ a:CGFloat=1)->CGColor {
    CGColor(srgbRed:CGFloat((x>>16)&255)/255,green:CGFloat((x>>8)&255)/255,blue:CGFloat(x&255)/255,alpha:a)
}
let ctx=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.translateBy(x:0,y:CGFloat(h));ctx.scaleBy(x:1,y:-1)
let port=NSGraphicsContext(cgContext:ctx,flipped:true)
NSGraphicsContext.current=port
func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double,_ c:CGColor) {
    ctx.addPath(CGPath(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerWidth:r,cornerHeight:r,transform:nil))
    ctx.setFillColor(c);ctx.fillPath()
}
func dot(_ x:Double,_ y:Double,_ r:Double,_ c:CGColor) {
    ctx.setFillColor(c)
    ctx.fillEllipse(in:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
}
func label(_ text:String,_ y:Double,_ size:Double,_ value:Int,_ width:Double=462,_ weight:NSFont.Weight = .bold) {
    let style=NSMutableParagraphStyle()
    style.alignment = .center
    style.lineBreakMode = .byWordWrapping
    style.lineSpacing=2
    let attributes:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:size,weight:weight),
        .foregroundColor:NSColor(cgColor:color(value))!,.paragraphStyle:style]
    (text as NSString).draw(in:CGRect(x:270-width/2,y:y,width:width,height:188),withAttributes:attributes)
}
func frame(_ t:Double) {
    let section=Int(t)/8
    let x=t-Double(section)*8
    let p=palettes[(n+section)%palettes.count]
    let ramp=min(1,x*1.65)
    let inEase=1-pow(1-ramp,3)
    let bob=sin(x*1.9)
    rect(0,0,540,960,0,color(p[0]))
    for k in 0..<4 {
        let phase=t/4+Double(k)*Double.pi/2
        dot(270+282*cos(phase),427+380*sin(phase),173+19*sin(phase*6),color(k%2==0 ? p[1]:paper,0.32))
    }
    rect(176,99,188,43,21,color(paper,0.82))
    label("FIELD NOTES   /   0\(n+1)",109,17,p[2])
    label(lesson.heads[section],174,42,ink,460,.heavy)
    ctx.saveGState()
    ctx.translateBy(x:270,y:473+bob*6+(1-inEase)*100)
    ctx.setAlpha(inEase)
    ctx.rotate(by:-0.14+0.045*bob)
    ctx.setShadow(offset:CGSize(width:3,height:-13),blur:23,color:color(ink,0.24))
    rect(-144,-143,288,322,21,color(paper))
    ctx.setShadow(offset:.zero,blur:0,color:nil)
    rect(-144,-143,288,62,21,color(p[1]))
    rect(-144,-118,288,39,0,color(p[1]))
    for k in 0..<5 {rect(-110+52*Double(k),-157,13,33,6,color(p[2]))}
    if (n+section)%3==0 {
        for i in 0..<3 {
            let y=Double(i)*63-30
            let a=min(1,max(0,(x-1.0-1.6*Double(i))*2))
            dot(-96,y,14,color(p[1],0.29))
            if a>0 {
                ctx.saveGState();ctx.setLineWidth(6)
                ctx.setLineCap(.round);ctx.setStrokeColor(color(p[2],a))
                ctx.move(to:CGPoint(x:-107,y:y-3));ctx.addLine(to:CGPoint(x:-99,y:y+7));ctx.addLine(to:CGPoint(x:-81,y:y-14));ctx.strokePath();ctx.restoreGState()
            }
            rect(-55,y-7,152,14,7,color(ink,0.12))
            rect(-55,y-7,a*Double(138-i*16),14,7,color(p[1]))
        }
    } else if (n+section)%3==1 {
        for i in 0..<28 {
            let a=max(0,min(1,(x-Double(i)*0.16)*3))
            let u=Double(i%7)*34-104, v=Double(i/7)*47-37
            dot(u,v,10+2*a,color(i%7==6 ? p[2]:p[1],0.14+0.78*a))
            if i==0 || i==27 {dot(u,v,5,color(paper))}
        }
    } else {
        ctx.setLineWidth(4);ctx.setLineCap(.round);ctx.setStrokeColor(color(p[2]))
        for i in 0..<7 {
            let a=max(0,min(1,(x-Double(i)*0.43-0.5)*3))
            let u=Double(i)*35-104,v=pow(sin(Double(i)*0.71+Double(n)),2)*100-26
            if i>0 {ctx.addLine(to:CGPoint(x:u,y:v))} else {ctx.move(to:CGPoint(x:u,y:v))}
            dot(u,v,4+6*a,color(p[1]))
        }
        ctx.strokePath()
        rect(-105,129,210,5,2,color(ink,0.12))
    }
    ctx.restoreGState()
    for i in 0..<3 {
        let v=Double(i)
        rect(208+v*44,717,35,5,2,color(ink,0.16))
        let progress=min(1,max(0,(t-v*8)/8))
        if progress>0 {rect(208+v*44,717,35*progress,5,2,color(p[2]))}
    }
    if x>7.50 {let r=pow((x-7.5)*2,2)*1150;dot(530,920,r,color(palettes[(n+section+1)%6][0]))}
    ctx.flush()
}
for i in 0..<(lesson.seconds*24) {
    try autoreleasepool {
        frame(Double(i)/24)
        let bytes=Data(bytesNoCopy:ctx.data!,count:w*h*4,deallocator:.none)
        try FileHandle.standardOutput.write(contentsOf:bytes)
    }
}
