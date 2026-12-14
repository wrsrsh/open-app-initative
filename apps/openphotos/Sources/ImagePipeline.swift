import AVFoundation
import CoreImage
import CoreImage.CIFilterBuiltins
import ImageIO
import SwiftUI

enum Ratio: String, Codable, Hashable, CaseIterable, Identifiable, Sendable {
    case original = "Original", freeform = "Freeform", square = "Square", wallpaper = "9:19.5"
    case tall = "9:16", portrait = "4:5", printTall = "5:7", standard = "4:3", print = "3:2", wide = "16:9"
    var id: Self { self }
    var value: Double? {
        switch self {
        case .original, .freeform: nil
        case .square: 1
        case .wallpaper: 9 / 19.5
        case .tall: 9 / 16
        case .portrait: 0.8
        case .printTall: 5 / 7
        case .standard: 4 / 3
        case .print: 1.5
        case .wide: 16 / 9
        }
    }
}

enum Dial: String, Codable, Hashable, CaseIterable, Identifiable, Sendable {
    case auto = "Auto", exposure = "Exposure", brilliance = "Brilliance", highlights = "Highlights"
    case shadows = "Shadows", contrast = "Contrast", brightness = "Brightness", blackPoint = "Black Point"
    case saturation = "Saturation", vibrance = "Vibrance", warmth = "Warmth", tint = "Tint"
    case sharpness = "Sharpness", definition = "Definition", noise = "Noise Reduction", vignette = "Vignette"
    var id: Self { self }
    var symbol: String {
        switch self {
        case .auto: "wand.and.stars"
        case .exposure: "plusminus.circle"
        case .brilliance: "circle.lefthalf.filled"
        case .highlights: "sun.max"
        case .shadows: "circle.bottomhalf.filled"
        case .contrast: "circle.righthalf.filled"
        case .brightness: "sun.high"
        case .blackPoint: "circle.circle.fill"
        case .saturation: "drop.fill"
        case .vibrance: "rainbow"
        case .warmth: "thermometer.sun"
        case .tint: "drop.halffull"
        case .sharpness: "triangle"
        case .definition: "triangle.inset.filled"
        case .noise: "circle.dotted"
        case .vignette: "circle.dashed"
        }
    }
    var positive: Bool { [.auto, .sharpness, .definition, .noise].contains(self) }
}

struct Adjustment: Hashable, Codable, Sendable {
    var annotations: [AnnotationMark] = []
    var eyeCorrections: [EyeCorrection]?
    var values: [Dial: Double] = [:]
    var look: Look = .original
    // Set only on the transient copy used by the memory preview or export.
    var memoryLook: Look?
    var strength: Double = 100
    var turns = 0
    var flipped = false
    var angle: Double = 0
    var ratio: Ratio = .original
    var cropBox: CropBox?
    var reverseRatio: Bool?
    var zoom: Double = 1
    var x: Double = 0
    var y: Double = 0
    var vertical: Double = 0
    var horizontal: Double = 0
    subscript(_ dial: Dial) -> Double {
        get { values[dial, default: 0] }
        set { values[dial] = newValue == 0 ? nil : newValue }
    }
    mutating func resetCrop() {
        ratio = .original
        cropBox = nil
        reverseRatio = nil
        zoom = 1
        x = 0
        y = 0
        angle = 0
        vertical = 0
        horizontal = 0
        turns = 0
        flipped = false
    }

    private func crop(_ source: CIImage) -> CIImage {
        var output = source
        if flipped { output = output.oriented(.upMirrored) }
        if turns > 0 { for _ in 0..<turns { output = output.oriented(.left) } }
        if vertical != 0 || horizontal != 0 {
            let box = output.extent
            let dx = horizontal * box.width / 1000
            let dy = vertical * box.height / 1000
            let filter = CIFilter.perspectiveTransform()
            filter.inputImage = output
            filter.topLeft = CGPoint(x: box.minX + dx, y: box.maxY - dy)
            filter.topRight = CGPoint(x: box.maxX - dx, y: box.maxY + dy)
            filter.bottomLeft = CGPoint(x: box.minX - dx, y: box.minY + dy)
            filter.bottomRight = CGPoint(x: box.maxX + dx, y: box.minY - dy)
            if let warped = filter.outputImage {
                output = warped.cropped(to: box.insetBy(dx: abs(dx), dy: abs(dy)))
            }
        }
        let box = output.extent
        let radians = -angle * .pi / 180
        var w = box.width
        var h = box.height
        if let ratio = cropRatio {
            if w / h > ratio { w = h * ratio } else { h = w / ratio }
        }
        var allowed = box
        if radians != 0 {
            let transform = CGAffineTransform(translationX: box.midX, y: box.midY).rotated(by: radians)
                .translatedBy(x: -box.midX, y: -box.midY)
            output = output.transformed(by: transform)
            let c = abs(cos(radians)), s = abs(sin(radians))
            let fit = min(box.width / (w * c + h * s), box.height / (w * s + h * c))
            w *= fit
            h *= fit
            allowed = CGRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h)
        }
        w /= zoom
        h /= zoom
        let region = CGRect(x: allowed.midX - w / 2 + x * (allowed.width - w) / 2,
                            y: allowed.midY - h / 2 - y * (allowed.height - h) / 2,
                            width: w, height: h)
        return output.cropped(to: cropBox?.imageRect(region) ?? region)
    }

    func apply(_ source: CIImage) -> CIImage {
        guard self != Adjustment() else { return source }
        var image = crop(source)
        func apply(_ name: String, _ parameters: [String: Any]) {
            image = image.applyingFilter(name, parameters: parameters)
        }
        let auto = self[.auto] / 100
        let brilliance = self[.brilliance] / 100
        if self[.exposure] != 0 || auto > 0 {
            apply("CIExposureAdjust", [kCIInputEVKey: self[.exposure] / 38 + 0.14 * auto])
        }
        if self[.shadows] != 0 || self[.highlights] != 0 || brilliance != 0 || auto != 0 {
            apply("CIHighlightShadowAdjust", ["inputShadowAmount": self[.shadows] / 115 + brilliance * 0.44 + auto * 0.3,
                                              "inputHighlightAmount": 1 + self[.highlights] / 140 - brilliance * 0.25 - auto * 0.18])
        }
        let black = self[.blackPoint] / 100
        apply("CIColorControls", [kCIInputSaturationKey: 1 + self[.saturation] / 100 + 0.17 * auto,
                                  kCIInputBrightnessKey: self[.brightness] / 200 - 0.13 * black,
                                  kCIInputContrastKey: 1 + self[.contrast] / 130 + 0.14 * brilliance + 0.06 * auto + 0.27 * black])
        if self[.vibrance] != 0 { apply("CIVibrance", [kCIInputAmountKey: self[.vibrance] / 100]) }
        if self[.warmth] != 0 || self[.tint] != 0 {
            apply("CITemperatureAndTint", ["inputNeutral": CIVector(x: 6500 + self[.warmth] * 35, y: self[.tint])])
        }
        if self[.noise] != 0 {
            apply("CINoiseReduction", ["inputNoiseLevel": self[.noise] / 2000])
        }
        if self[.sharpness] != 0 {
            apply("CISharpenLuminance", [kCIInputSharpnessKey: self[.sharpness] / 55])
        }
        if self[.definition] != 0 {
            apply("CIUnsharpMask", [kCIInputRadiusKey: image.extent.width / 95, kCIInputIntensityKey: self[.definition] / 125])
        }
        if self[.vignette] != 0 {
            apply("CIVignette", [kCIInputRadiusKey: 1.2, kCIInputIntensityKey: self[.vignette] / 45])
        }
        let before = image
        switch look {
        case .original: return image
        case .mono: apply("CIPhotoEffectMono", [:])
        case .silvertone: apply("CIPhotoEffectTonal", [:])
        case .noir: apply("CIPhotoEffectNoir", [:])
        case .fade, .warmFade, .coolFade:
            apply("CIColorControls", [kCIInputSaturationKey: 0.78, kCIInputContrastKey: 0.86, kCIInputBrightnessKey: 0.045])
        case .vivid, .vividCool, .vividWarm:
            apply("CIColorControls", [kCIInputSaturationKey: 1.36, kCIInputContrastKey: 1.10, kCIInputBrightnessKey: 0.035])
        case .dramatic, .dramaticCool, .dramaticWarm:
            apply("CIColorControls", [kCIInputSaturationKey: 0.76, kCIInputContrastKey: 1.24, kCIInputBrightnessKey: -0.022])
        }
        if [.vividWarm, .dramaticWarm, .vividCool, .dramaticCool, .warmFade, .coolFade].contains(look) {
            let kelvin: CGFloat = [.vividWarm, .dramaticWarm, .warmFade].contains(look) ? 8200 : 4800
            apply("CITemperatureAndTint", ["inputNeutral": CIVector(x: kelvin, y: 0)])
        }
        return before.applyingFilter("CIDissolveTransition", parameters: [
            kCIInputTargetImageKey: image, kCIInputTimeKey: strength / 100
        ]).cropped(to: before.extent)
    }
}

extension Photo {
    func inMemory(_ look: Look) -> Photo {
        var result = self
        result.edit.memoryLook = isVideo || look == .original ? nil : look
        return result
    }
}

private extension MemoryGrade {
    func render(_ input: CIImage) -> CIImage {
        var image = input
        switch film {
        case .mono: image = image.applyingFilter("CIPhotoEffectMono")
        case .noir: image = image.applyingFilter("CIPhotoEffectNoir")
        case .tonal: image = image.applyingFilter("CIPhotoEffectTonal")
        case nil: break
        }
        image = image.applyingFilter("CIColorControls", parameters: [
            kCIInputSaturationKey: saturation, kCIInputContrastKey: gain, kCIInputBrightnessKey: brightness
        ])
        if kelvin != 6500 {
            image = image.applyingFilter("CITemperatureAndTint", parameters: [
                "inputNeutral": CIVector(x: kelvin, y: 0)
            ])
        }
        return image.cropped(to: input.extent)
    }
}

enum PhotoRenderer {
    private static let context = CIContext(options: [.cacheIntermediates: false])
    private static let thumbnails: NSCache<NSString, UIImage> = {
        let result = NSCache<NSString, UIImage>()
        result.totalCostLimit = 56 * 1_048_576
        return result
    }()

    static func clearCache() { thumbnails.removeAllObjects() }

    static func rendered(_ source: UIImage, edit: Adjustment) -> UIImage? {
        if edit == Adjustment() { return source }
        let corrected = EyeCorrection.render(edit.eyeCorrections ?? [], on: source)
        guard let image = CIImage(image: corrected) else { return nil }
        let base = edit.apply(image)
        let grade = edit.memoryLook.flatMap { MemoryGrade($0) }
        let adjusted = grade?.render(base) ?? base
        guard let output = context.createCGImage(adjusted, from: adjusted.extent) else { return nil }
        return AnnotationMark.render(edit.annotations, on: UIImage(cgImage: output))
    }

    static func still(_ url: URL, second: Double, size: Int = 0) async throws -> UIImage {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        if size > 0 { generator.maximumSize = CGSize(width: size, height: size) }
        generator.requestedTimeToleranceAfter = .zero
        generator.requestedTimeToleranceBefore = .zero
        let (image, _) = try await generator.image(at: CMTime(seconds: second, preferredTimescale: 600))
        return UIImage(cgImage: image)
    }

    static func load(_ url: URL, movie: Bool, edit: Adjustment, size: Int) async -> UIImage? {
        let key = "\(url.path)-\(size)-\(edit.hashValue)" as NSString
        let cache = size > 0 && size <= 1200
        if cache, let image = thumbnails.object(forKey: key) { return image }
        let result: UIImage?
        if movie {
            result = try? await still(url, second: 0, size: size)
        } else {
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
            var options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true
            ]
            if size > 0 { options[kCGImageSourceThumbnailMaxPixelSize] = size }
            guard let bitmap = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                  !Task.isCancelled else { return nil }
            result = rendered(UIImage(cgImage: bitmap), edit: edit)
        }
        if let result, cache, let cg = result.cgImage {
            thumbnails.setObject(result, forKey: key, cost: cg.bytesPerRow * cg.height)
        }
        return result
    }

    static func shareURL(_ url: URL, item: Photo) async throws -> URL {
        guard !item.isVideo && item.edited else { return url }
        guard let result = await load(url, movie: false, edit: item.edit, size: 0),
              let data = result.jpegData(compressionQuality: 0.97) else { throw MediaError.failedToExport }
        let export = URL.temporaryDirectory.appendingPathComponent("OpenPhotos-\(UUID().uuidString).jpg")
        try data.write(to: export, options: [.atomic, .completeFileProtection])
        return export
    }
}

struct Thumbnail: View {
    @Environment(Library.self) private var library
    let item: Photo
    var size: Int = 512
    var mode: ContentMode = .fill
    @State private var result: UIImage?
    @State private var missing = false

    var body: some View {
        let url = library.mediaURL(item)
        ZStack {
            if let result {
                Image(uiImage: result).resizable().aspectRatio(contentMode: mode)
            } else {
                Color(uiColor: .secondarySystemBackground)
                if missing { Image(systemName: "exclamationmark.triangle").foregroundStyle(.secondary) }
            }
        }
        .task(id: "\(url.lastPathComponent)-\(item.edit.hashValue)-\(size)") {
            missing = false
            let loaded = await PhotoRenderer.load(url, movie: item.isVideo, edit: item.edit, size: size)
            if !Task.isCancelled { result = loaded; missing = loaded == nil }
        }
        .accessibilityHidden(true)
    }
}
