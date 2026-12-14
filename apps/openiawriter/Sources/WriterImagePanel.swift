import SwiftUI
import UIKit
import ImageIO
import UniformTypeIdentifiers

@MainActor
enum WriterImageLoader {
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 32 * 1_024 * 1_024
        return cache
    }()

    private static func decode(_ url: URL, pixels: Int) -> UIImage? {
        let options: [CFString: Any] = [kCGImageSourceShouldCache: false]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, options as CFDictionary) else { return nil }
        let settings: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let frame = CGImageSourceCreateThumbnailAtIndex(source, 0, settings as CFDictionary) else { return nil }
        return UIImage(cgImage: frame)
    }

    static func read(_ reference: WriterImageReference, from folder: WriterImageFolder?, pixels: Int = 1_800) -> UIImage? {
        guard let folder, let url = try? folder.file(reference) else { return nil }
        let key = (url.path + "@" + String(pixels)) as NSString
        if let image = cache.object(forKey: key) { return image }
        guard let image = decode(url, pixels: pixels) else { return nil }
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: key, cost: cost)
        return image
    }

    static func copy(_ url: URL, into folder: WriterImageFolder) throws -> WriterImageReference {
        guard url.isFileURL else { throw WriterImageFolder.Issue.inaccessible }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let facts = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey])
        guard facts.isSymbolicLink != true, facts.isRegularFile == true else { throw WriterImageFolder.Issue.invalid }
        guard let count = facts.fileSize, count > 0, count <= WriterImageFolder.maxBytes else {
            throw WriterImageFolder.Issue.tooLarge
        }
        guard let image = decode(url, pixels: 2_400) else { throw WriterImageFolder.Issue.invalid }
        // Draw just the oriented pixels on paper. The source file and its metadata stay in Files.
        let data = jpeg(size: image.size) { image.draw(in: $0) }
        return try folder.saveJPEG(data, named: url.lastPathComponent)
    }

    private static func jpeg(size: CGSize, draw: (CGRect) -> Void) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.88) { context in
            let page = CGRect(origin: .zero, size: size)
            UIColor.white.setFill()
            context.fill(page)
            draw(page)
        }
    }

    /// An original mountain study for the isolated example library.
    static func sample(in folder: WriterImageFolder) throws -> WriterImageReference {
        let data = jpeg(size: CGSize(width: 1_200, height: 750)) { page in
            UIColor(red: 0.96, green: 0.94, blue: 0.88, alpha: 1).setFill()
            UIRectFill(page)
            UIColor(red: 0.87, green: 0.39, blue: 0.21, alpha: 1).setFill()
            UIBezierPath(ovalIn: CGRect(x: 790, y: 95, width: 215, height: 215)).fill()
            for layer in 0..<6 {
                let depth = CGFloat(layer) / 5
                func land(_ x: CGFloat) -> CGFloat {
                    let t = x / 1_200
                    let ridge = abs(sin(t * 5.2 + depth * 9)) * (170 - depth * 110)
                    let wave = sin(t * 43 + depth * 20) * 9 + cos(t * 129) * 5
                    return 165 + depth * 470 + ridge + wave
                }
                let mountain = UIBezierPath()
                mountain.move(to: CGPoint(x: 0, y: page.height))
                for x in stride(from: CGFloat.zero, through: 1_200, by: 2) {
                    mountain.addLine(to: CGPoint(x: x, y: land(x)))
                }
                mountain.addLine(to: CGPoint(x: page.width, y: page.height))
                mountain.close()
                UIColor(red: 0.58 - depth * 0.53, green: 0.68 - depth * 0.51,
                        blue: 0.68 - depth * 0.45, alpha: 1).setFill()
                mountain.fill()
                let etching = UIBezierPath()
                for x in stride(from: CGFloat.zero, through: 1_200, by: 5) {
                    let y = land(x)
                    etching.move(to: CGPoint(x: x, y: y + 2))
                    etching.addLine(to: CGPoint(x: x - 11, y: y + 24 + 14 * sin(x * 0.6)))
                }
                UIColor.white.withAlphaComponent(0.19).setStroke()
                etching.lineWidth = 1.4
                etching.stroke()
            }
        }
        return try folder.saveJPEG(data, named: "Ridgeline.jpg")
    }
}

struct WriterImagePanel: View {
    @EnvironmentObject private var store: WriterStore
    let insert: (WriterImageReference) -> Void
    @State private var choices: [WriterImageReference] = []
    @State private var selected: WriterImageReference?
    @State private var caption = ""
    @State private var importing = false
    @State private var failure: String?

    var body: some View {
        Form {
            if let selected {
                Section {
                    if let image = WriterImageLoader.read(selected, from: store.images, pixels: 860) {
                        Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 160)
                            .frame(maxWidth: .infinity).accessibilityLabel(selected.name)
                    }
                    TextField("Caption (optional)", text: $caption)
                        .accessibilityIdentifier("image.caption")
                    Button("Insert Image", systemImage: "photo.badge.plus") {
                        if let reference = WriterImageReference(name: selected.name, caption: caption) {
                            insert(reference)
                        }
                    }.accessibilityIdentifier("image.insert")
                } header: { Text(selected.name) }
            }
            if let failure { Text(failure).foregroundStyle(.red) }
            Section {
                Button("Choose Image from Files", systemImage: "folder") { importing = true }
                    .accessibilityIdentifier("image.choose")
                ForEach(choices, id: \.name) { image in
                    Button {
                        selected = image
                        caption = ""
                        failure = nil
                    } label: {
                        HStack(spacing: 12) {
                            if let thumb = WriterImageLoader.read(image, from: store.images, pixels: 140) {
                                Image(uiImage: thumb).resizable().scaledToFill()
                                    .frame(width: 58, height: 44).clipped().accessibilityHidden(true)
                            }
                            Text(image.name).foregroundStyle(.primary).lineLimit(1)
                            Spacer()
                            if selected == image { Image(systemName: "checkmark") }
                        }.contentShape(Rectangle())
                    }.accessibilityIdentifier("image.item." + image.name)
                }
            } header: { Text("Library Images") } footer: {
                Text("Choose a JPEG, PNG or HEIC up to 16 MB. A JPEG copy stays in this library. The PDF includes the image. Markdown stores its path.")
            }
        }
        .onAppear { load() }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.jpeg, .png, .heic]) { result in
            do {
                guard let folder = store.images else { throw WriterImageFolder.Issue.inaccessible }
                selected = try WriterImageLoader.copy(result.get(), into: folder)
                caption = ""
                load()
            } catch { failure = error.localizedDescription }
        }
    }

    private func load() {
        do {
            guard let folder = store.images else { throw WriterImageFolder.Issue.inaccessible }
            choices = try folder.images()
            if store.exampleLibrary, choices.isEmpty {
                choices = [try WriterImageLoader.sample(in: folder)]
            }
            failure = nil
        } catch { failure = error.localizedDescription }
    }
}

struct WriterImageBlock: View {
    let reference: WriterImageReference
    let image: UIImage
    @State private var viewing = false
    private var label: String { reference.caption.isEmpty ? reference.name : reference.caption }

    var body: some View {
        VStack(spacing: 6) {
            Button { viewing = true } label: {
                Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 440)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .accessibilityIdentifier("writer.image." + reference.name)
            if !reference.caption.isEmpty {
                Text(reference.caption).font(.subheadline).multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
        }
        .fullScreenCover(isPresented: $viewing) {
            WriterImageReader(title: label, image: image)
        }
    }
}

private struct WriterImageReader: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let image: UIImage
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1
    private func limited(_ scale: CGFloat) -> CGFloat { min(5, max(1, scale)) }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let factor = limited(zoom * pinch)
                let fit = min(geometry.size.width / image.size.width, geometry.size.height / image.size.height)
                ScrollView([.horizontal, .vertical], showsIndicators: false) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(width: image.size.width * fit * factor, height: image.size.height * fit * factor)
                        .frame(minWidth: geometry.size.width, minHeight: geometry.size.height)
                        .accessibilityLabel(title)
                        .onTapGesture(count: 2) { zoom = zoom > 1 ? 1 : 2 }
                }
                .simultaneousGesture(MagnifyGesture()
                    .updating($pinch) { value, current, _ in current = value.magnification }
                    .onEnded { zoom = limited(zoom * $0.magnification) })
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("image.close")
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(zoom > 1 ? "Fit" : "Zoom") { zoom = zoom > 1 ? 1 : 2 }
                        .accessibilityIdentifier("image.zoom")
                }
            }
        }.preferredColorScheme(.dark)
    }
}
