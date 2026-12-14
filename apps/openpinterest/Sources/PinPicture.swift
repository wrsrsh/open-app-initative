import SwiftUI
import ImageIO

@MainActor
enum IdeaImages {
    private static let cache: NSCache<NSString,UIImage> = {
        let result = NSCache<NSString,UIImage>()
        result.totalCostLimit = 72*1024*1024
        return result
    }()

    static func image(_ pin: PhotoIdea,desk: DiscoveryDesk,full:Bool = false) async -> UIImage? {
        let key = (pin.id+(full ? "-large" : "-small")) as NSString
        if let hit = cache.object(forKey:key) { return hit }
        let image: UIImage?
        if pin.asset.hasPrefix("poster:") { image = PosterSet.render(pin) }
        else if let url = desk.asset(pin) {
            let pixels = full ? 1800 : 560
            image = await Task.detached(priority:.userInitiated) {
                let options = [kCGImageSourceShouldCacheImmediately:true,
                               kCGImageSourceCreateThumbnailFromImageAlways:true,
                               kCGImageSourceCreateThumbnailWithTransform:true,
                               kCGImageSourceThumbnailMaxPixelSize:pixels] as CFDictionary
                guard let imageFile = CGImageSourceCreateWithURL(url as CFURL,nil),
                      let frame = CGImageSourceCreateThumbnailAtIndex(imageFile,0,options) else { return nil as UIImage? }
                return UIImage(cgImage:frame)
            }.value
        } else { image = nil }
        guard !Task.isCancelled,let image else { return nil }
        if let frame = image.cgImage { cache.setObject(image,forKey:key,cost:frame.bytesPerRow*frame.height) }
        return image
    }
}

struct PinPicture: View {
    let desk: DiscoveryDesk
    let pin: PhotoIdea
    var full = false
    var fit = false
    @State private var image: UIImage?
    @State private var loaded: String?
    @State private var failed = false

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let image,loaded == pin.id {
                    Image(uiImage:image).resizable().interpolation(.high)
                        .aspectRatio(contentMode:fit ? .fit : .fill)
                        .frame(width:geo.size.width,height:geo.size.height)
                } else {
                    Color(pin:pin.samples[4]).opacity(failed ? 0.18 : 0.6)
                    if failed {
                        VStack(spacing:5) {
                            Image(systemName:"photo.badge.exclamationmark")
                            Text("Image unavailable").font(.caption.weight(.semibold))
                        }
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.primary)
                    }
                }
            }
            .frame(width:geo.size.width,height:geo.size.height)
            .clipped()
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(failed ? "\(pin.title). Image unavailable." : pin.title)
        .task(id:pin.id) {
            failed = false
            let requested = pin
            let result = await IdeaImages.image(requested,desk:desk,full:full)
            guard !Task.isCancelled else { return }
            image = result
            failed = result == nil
            loaded = requested.id
        }
    }
}

struct PinMedallion: View {
    var size: CGFloat = 88
    var body: some View {
        ZStack {
            Circle().fill(Color.pinRed)
            Image(systemName:"pin.fill")
                .resizable().scaledToFit().frame(width:size*0.48,height:size*0.73)
                .rotationEffect(.degrees(19))
                .foregroundStyle(.white)
            Circle().fill(Color.pinRed).frame(width:size*0.095)
                .offset(x:size*0.05,y:-size*0.23)
        }
        .frame(width:size,height:size)
        .accessibilityHidden(true)
    }
}

struct PinAvatar: View {
    let desk: DiscoveryDesk
    var idea: PhotoIdea?
    var diameter: CGFloat = 35
    var body: some View {
        Group {
            if let picture = idea ?? desk.pin(desk.archive.avatar) ?? desk.shelf.ideas.dropFirst().first {
                PinPicture(desk:desk,pin:picture)
            } else { PinMedallion(size:diameter) }
        }
        .frame(width:diameter,height:diameter)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

struct PinCapsuleStyle: ButtonStyle {
    var ink: Color = .pinText
    var color: Color = .pinGray
    var height: CGFloat = 47
    var full = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .font(.system(size:16,weight:.semibold))
            .lineLimit(2)
            .padding(.horizontal,18)
            .frame(maxWidth:full ? .infinity : nil,minHeight:height)
            .foregroundStyle(ink)
            .background(color,in:Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.965 : 1)
            .opacity(!enabled ? 0.42 : configuration.isPressed ? 0.8 : 1)
    }
}

extension ButtonStyle where Self == PinCapsuleStyle {
    static var savePin:PinCapsuleStyle { PinCapsuleStyle(ink:.white,color:.pinRed) }
    static var actionPin:PinCapsuleStyle { PinCapsuleStyle(ink:.white,color:.pinRed,height:57,full:true) }
    static var lightPin:PinCapsuleStyle { PinCapsuleStyle(height:49,full:true) }
}
