import SwiftUI
import UIKit
import CoreImage

extension Pigment {
    var uiColor: UIColor { UIColor(red:red, green:green, blue:blue, alpha:1) }
    var color: Color { Color(red:red, green:green, blue:blue) }
}

extension LayerBlend {
    var cgMode: CGBlendMode {
        switch self {
        case .normal: .normal
        case .multiply: .multiply
        case .screen: .screen
        case .overlay: .overlay
        case .darken: .darken
        case .lighten: .lighten
        case .difference: .difference
        }
    }
}

extension Artwork {
    var size: CGSize { CGSize(width:width, height:height) }
    var bounds: CGRect { CGRect(origin:.zero, size:size) }
    var previewScale: CGFloat { min(1, 1800 / max(size.width, size.height)) }
}

extension InkPoint {
    var cg: CGPoint { CGPoint(x:x, y:y) }
}

extension LayerPose {
    func transform(in bounds: CGRect) -> CGAffineTransform {
        CGAffineTransform(translationX:bounds.midX+translation.width, y:bounds.midY+translation.height)
            .rotated(by: angle * .pi / 180)
            .scaledBy(x:flipX ? -scale : scale, y:flipY ? -scale : scale)
            .translatedBy(x:-bounds.midX, y:-bounds.midY)
    }
}

/// Gallery, export, layer previews and live painting all share the same compositing path.
enum PaintRenderer {
    private static let ciContext = CIContext(options:[.cacheIntermediates:false])

    static func image(_ size: CGSize, scale: CGFloat = 1, _ paint: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = max(0.001,scale)
        format.preferredRange = .standard
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size:size, format:format)
        return renderer.image { paint($0.cgContext) }
    }

    static func layer(_ layer: PaintLayer, in art: Artwork, scale: CGFloat = 1) -> UIImage {
        image(art.size, scale:scale) { context in
            if let color = layer.fill {
                context.setFillColor(color.uiColor.cgColor)
                context.fill(art.bounds)
            }
            if let study = layer.study {
                context.saveGState()
                context.scaleBy(x:art.size.width/1000, y:art.size.height/(study.landscape ? 750 : 1250))
                context.setLineCap(.round)
                context.setLineJoin(.round)
                let plate = StudyPlate { points, rgb, width, alpha in
                    guard let first = points.first else { return }
                    let c = Pigment(rgb).uiColor.withAlphaComponent(alpha).cgColor
                    context.beginPath()
                    context.move(to:CGPoint(x:first.0,y:first.1))
                    for pt in points.dropFirst() { context.addLine(to:CGPoint(x:pt.0,y:pt.1)) }
                    if width > 0 {
                        context.setLineWidth(width)
                        context.setStrokeColor(c)
                        context.strokePath()
                    } else {
                        context.setFillColor(c)
                        context.fillPath()
                    }
                }
                plate.paint(study,plane:layer.plane)
                context.restoreGState()
            }
            if let bytes = layer.bitmap, let base = UIImage(data:bytes) { base.draw(in:art.bounds) }
            for stroke in layer.marks { draw(stroke, in:context) }
        }
    }

    static func composite(_ art: Artwork, maxEdge: CGFloat? = nil) -> UIImage {
        let scale = min(1,(maxEdge ?? 4096)/max(art.size.width, art.size.height))
        return image(art.size, scale:scale) { ctx in
            if let paper = art.paper {
                ctx.setFillColor(paper.uiColor.cgColor)
                ctx.fill(art.bounds)
            }
            for item in art.layers where item.visible {
                autoreleasepool {
                    layer(item,in:art,scale:scale).draw(in:art.bounds, blendMode:item.mode.cgMode, alpha:item.opacity)
                }
            }
        }
    }

    static func draw(_ stroke: InkStroke, in ctx: CGContext) {
        guard let first = stroke.points.first else { return }
        let width = max(0.5,stroke.diameter)
        let baseColor = stroke.color.uiColor.cgColor
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.setFillColor(baseColor)
        ctx.setStrokeColor(baseColor)
        ctx.setAlpha(stroke.flow)
        if stroke.erase { ctx.setBlendMode(.destinationOut) }
        ctx.beginTransparencyLayer(auxiliaryInfo:nil)
        defer { ctx.endTransparencyLayer() }

        var seed = stroke.seed
        func jitter() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed) / Double(UInt32.max) - 0.5
        }

        func linePass(_ diameter: Double, _ alpha: Double, dx: Double = 0, dy: Double = 0, fuzz: Double = 0) {
            ctx.setAlpha(alpha)
            if stroke.points.count == 1 {
                let r = first.force * diameter * 0.5
                ctx.fillEllipse(in:CGRect(x:first.x-r+dx,y:first.y-r+dy,width:2*r,height:2*r))
                return
            }
            var start = CGPoint(x:first.x+dx, y:first.y+dy)
            let count = stroke.points.count
            for i in 1..<count {
                let pt = stroke.points[i]
                let end = CGPoint(x:pt.x+dx+fuzz*jitter(),y:pt.y+dy+fuzz*jitter())
                let force = (pt.force + stroke.points[i-1].force) / 2
                var size = diameter * force
                if stroke.nib == .script {
                    let direction = atan2(end.y-start.y,end.x-start.x)
                    let taper = min(1,Double(min(i,count-i))/4 + 0.18)
                    size *= (0.23+0.77*abs(sin(direction-0.38))) * taper
                }
                ctx.setLineWidth(max(0.2,size))
                ctx.move(to:start)
                ctx.addLine(to:end)
                ctx.strokePath()
                start = end
            }
        }

        switch stroke.nib {
        case .studio, .liner, .script:
            linePass(width,1)
        case .spray, .wash:
            for n in (1...12).reversed() {
                let f = Double(n)/12
                let alpha = stroke.nib == .wash ? 0.038 : 0.10*(1-f*f)
                linePass(width*f,alpha,fuzz:stroke.nib == .wash ? width*0.045 : 0)
            }
        case .pencil:
            linePass(width*0.64,0.23)
            for _ in 0..<9 {
                linePass(width*0.13,0.27,dx:jitter()*width,dy:jitter()*width,fuzz:width*0.36)
            }
        case .gouache:
            for _ in 0..<22 {
                let d = jitter()*width
                linePass(width*(0.085+jitter()*0.1),0.59,dx:d*0.43,dy:d,fuzz:width*0.04)
            }
        case .scatter:
            for point in stroke.points {
                for _ in 0..<5 {
                    let x = point.x+jitter()*width, y = point.y+jitter()*width
                    let r = width*(0.033+jitter()*0.049)
                    ctx.setAlpha(0.62+jitter()*0.67)
                    ctx.fillEllipse(in:CGRect(x:x-r,y:y-r,width:r*2,height:r*2))
                }
            }
        }
    }

    static func sample(_ image: UIImage, at point: CGPoint) -> Pigment? {
        let rect = CGRect(x:floor(point.x*image.scale),y:floor(point.y*image.scale),width:1,height:1)
        guard let pixel = image.cgImage?.cropping(to:rect) else { return nil }
        var bytes = [UInt8](repeating:0,count:4)
        let result = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = bitmapContext(buffer.baseAddress,1,1) else { return false }
            context.draw(pixel,in:CGRect(x:0,y:0,width:1,height:1))
            return true
        }
        guard result, bytes[3] > 0 else { return nil }
        let a = Double(bytes[3])
        var color = Pigment(0)
        color.red = min(1,Double(bytes[0])/a)
        color.green = min(1,Double(bytes[1])/a)
        color.blue = min(1,Double(bytes[2])/a)
        return color
    }

    private static func bitmapContext(_ ptr: UnsafeMutableRawPointer?, _ width: Int, _ height: Int) -> CGContext? {
        CGContext(data:ptr,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                  space:CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo:CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    static func fillPreview(_ color: Pigment, at point: CGPoint, in bitmap: UIImage, page: CGSize) -> FloodPreview? {
        let factor = min(1,320/max(page.width,page.height))
        let width = max(1,Int((page.width*factor).rounded()))
        let height = max(1,Int((page.height*factor).rounded()))
        guard let image = bitmap.cgImage else { return nil }
        var pixels = InkRaster(width:width,height:height)
        let ready = pixels.bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = bitmapContext(buffer.baseAddress,width,height) else { return false }
            context.draw(image,in:CGRect(x:0,y:0,width:width,height:height))
            return true
        }
        guard ready else { return nil }
        let x = Int(point.x / page.width * CGFloat(width))
        let y = Int(point.y / page.height * CGFloat(height))
        return FloodPreview(source:pixels,x:x,y:y,color:color)
    }

    static func render(_ preview: FloodPreview, tolerance: Int) -> UIImage? {
        var pixels = preview.rendered(tolerance:tolerance)
        let width = pixels.width, height = pixels.height
        return pixels.bytes.withUnsafeMutableBytes { buffer -> UIImage? in
            guard let context = bitmapContext(buffer.baseAddress,width,height),
                  let cg = context.makeImage() else { return nil }
            return UIImage(cgImage:cg)
        }
    }

    static func drop(_ color: Pigment, at point: CGPoint, into art: Artwork,tolerance: Int) -> Data? {
        var pixels = InkRaster(width:art.width,height:art.height)
        guard let active = layer(art.active,in:art).cgImage else { return nil }
        let drawn = pixels.bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = bitmapContext(buffer.baseAddress,art.width,art.height) else { return false }
            context.draw(active,in:art.bounds)
            return true
        }
        guard drawn, pixels.drop(color,atX:Int(point.x),y:Int(point.y),tolerance:tolerance) > 0 else { return nil }
        return pixels.bytes.withUnsafeMutableBytes { buffer -> Data? in
            guard let ctx = bitmapContext(buffer.baseAddress,art.width,art.height),
                  let cg = ctx.makeImage() else { return nil }
            return UIImage(cgImage:cg).pngData()
        }
    }

    /// Drag pigment from behind the tip, with lower strength around the brush edge.
    static func smear(_ source: UIImage, stroke: InkStroke, rect: CGRect) -> UIImage {
        image(rect.size, scale:source.scale) { ctx in
            source.draw(in:rect)
            guard let first = stroke.points.first else { return }
            var last = first
            for pt in stroke.points.dropFirst() {
                let radius = max(1,stroke.diameter*pt.force/2)
                let distance = pt.distance(last)
                guard distance >= max(1,radius/5) else { continue }
                let offset = min(1,radius/distance)
                let dx = (pt.x-last.x)*offset, dy = (pt.y-last.y)*offset
                for strength in [1.0,0.74,0.45] {
                    let r = radius * strength
                    ctx.saveGState()
                    ctx.addEllipse(in:CGRect(x:pt.x-r,y:pt.y-r,width:r*2,height:r*2))
                    ctx.clip()
                    source.draw(in:rect.offsetBy(dx:dx,dy:dy),blendMode:.normal,alpha:0.38*stroke.flow)
                    ctx.restoreGState()
                }
                last = pt
            }
        }
    }

    static func adjusted(_ source: UIImage, by tone: ToneAdjustment, selection: CGRect? = nil,
                         canvas: CGSize? = nil) -> UIImage {
        guard tone != ToneAdjustment(), let cg = source.cgImage,
              let crop = AdjustmentCrop(selection, canvas: canvas ?? source.size,
                                        pixels: CGSize(width: cg.width, height: cg.height)) else { return source }
        let original = CIImage(cgImage:cg)
        var output = original.applyingFilter("CIColorControls",parameters:[
            "inputBrightness":tone.brightness, "inputSaturation":tone.saturation, "inputContrast":tone.contrast
        ])
        if tone.hue != 0 { output = output.applyingFilter("CIHueAdjust",parameters:["inputAngle":tone.hue]) }
        if tone.blur > 0 {
            output = output.clampedToExtent()
                .applyingFilter("CIGaussianBlur",parameters:["inputRadius":tone.blur*source.scale])
        }
        // Restrict the output, not the input. Blur samples the neighboring
        // image at the selection edge without touching pixels outside it.
        guard let result = ciContext.createCGImage(output, from: crop.bottomLeft) else { return source }
        let adjusted = UIImage(cgImage: result, scale: source.scale, orientation: .up)
        if crop.fullLayer { return adjusted }
        return image(source.size, scale: source.scale) { context in
            source.draw(at: .zero)
            let target = crop.target(scale: source.scale)
            context.clip(to: target)
            // Source-over would double the opacity of semitransparent marks.
            adjusted.draw(in: target, blendMode: .copy, alpha: 1)
        }
    }

    static func transformed(_ source: UIImage, pose: LayerPose, in bounds: CGRect, selection: CGRect?) -> UIImage {
        image(bounds.size,scale:source.scale) { ctx in
            if let selection {
                source.draw(in:bounds)
                ctx.clear(selection)
            }
            ctx.concatenate(pose.transform(in:selection ?? bounds))
            if let selection { ctx.clip(to:selection) }
            source.draw(in:bounds)
        }
    }

    static func stamp(_ art: Artwork, text: String, color: Pigment, font: String, size: Double) -> Data? {
        image(art.size) { _ in
            let p = NSMutableParagraphStyle()
            p.alignment = .center
            let attrs: [NSAttributedString.Key:Any] = [
                .font:UIFont(name:font,size:size) ?? UIFont.boldSystemFont(ofSize:size),
                .foregroundColor:color.uiColor, .paragraphStyle:p
            ]
            let line = NSAttributedString(string:text,attributes:attrs)
            let fit = line.boundingRect(with:art.size,options:[.usesLineFragmentOrigin,.usesFontLeading],context:nil)
            line.draw(in:CGRect(x:0,y:max(0,(art.size.height-fit.height)/2),width:art.size.width,height:fit.height+4))
        }.pngData()
    }
}
