import SwiftUI
import Vision
import CoreImage
import UniformTypeIdentifiers

struct PhotoCutout: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    let source: String
    let png: Data
}

extension Library {
    var availableCutouts: [PhotoCutout] {
        let visibleIDs=Set(visible.map(\.id))
        return (state.cutouts ?? []).filter {visibleIDs.contains($0.source)}
    }
    func addCutout(_ cutout:PhotoCutout) -> Bool {
        guard photo(cutout.source)?.visible == true else {return false}
        return change { state in
            var shelf=state.cutouts ?? []
            shelf.removeAll {$0.source == cutout.source && $0.png == cutout.png}
            shelf.insert(cutout,at:0)
            state.cutouts=shelf
        }
    }
    func removeCutout(_ item:PhotoCutout) {
        change {$0.cutouts?.removeAll {$0.id == item.id}}
    }
}

/// Analyze only the selected edit, locally. All previews and exports use the
/// same pixels so a path that falls back to a manual crop is always evident.
private enum SubjectMaker {
    static func detect(_ image:UIImage) -> UIImage? {
        guard let bitmap=image.cgImage else {return nil}
        do {
            let request=VNGenerateForegroundInstanceMaskRequest()
            let handler=VNImageRequestHandler(cgImage:bitmap,orientation:.up,options:[:])
            try handler.perform([request])
            guard let result=request.results?.first,!result.allInstances.isEmpty else {return nil}
            let buffer=try result.generateMaskedImage(ofInstances:result.allInstances,from:handler,croppedToInstancesExtent:true)
            let frame=CIImage(cvPixelBuffer:buffer)
            guard let cropped=CIContext().createCGImage(frame,from:frame.extent) else {return nil}
            return UIImage(cgImage:cropped)
        } catch {return nil}
    }
    static func crop(_ image:UIImage,offset:CGSize,zoom:Double,circle:Bool,dimension:CGFloat=480) -> UIImage {
        let factor=dimension/min(image.size.width,image.size.height)*zoom
        let width=image.size.width*factor, height=image.size.height*factor
        let x=max(dimension-width,min(0,(dimension-width)/2+offset.width*dimension))
        let y=max(dimension-height,min(0,(dimension-height)/2+offset.height*dimension))
        let format=UIGraphicsImageRendererFormat()
        format.scale=1
        let bounds=CGRect(x:0,y:0,width:dimension,height:dimension)
        return UIGraphicsImageRenderer(size:bounds.size,format:format).image { _ in
            if circle {UIBezierPath(ovalIn:bounds).addClip()}
            image.draw(in:CGRect(x:x,y:y,width:width,height:height))
        }
    }
    static func compact(_ image:UIImage) -> Data? {
        let ratio=min(1,480/max(image.size.width,image.size.height))
        let dimensions=CGSize(width:max(1,round(image.size.width*ratio)),height:max(1,round(image.size.height*ratio)))
        let format=UIGraphicsImageRendererFormat()
        format.scale=1
        return UIGraphicsImageRenderer(size:dimensions,format:format).image { _ in
            image.draw(in:CGRect(origin:.zero,size:dimensions))
        }.pngData()
    }
}

struct SubjectSheet:View {
    let photo:Photo
    @Environment(\.dismiss) private var dismiss
    @Environment(Library.self) private var library
    @State private var original:UIImage?
    @State private var automatic:UIImage?
    @State private var detecting=true
    @State private var mode="Subject"
    @State private var scale=1.0
    @State private var translation:CGSize = .zero
    @State private var offset:CGSize = .zero
    @State private var message=""
    @State private var share:SharedItems?
    @State private var added=false
    private var picture:UIImage? {
        guard let original else {return nil}
        if mode == "Subject" {return automatic}
        let drag=CGSize(width:offset.width+translation.width,height:offset.height+translation.height)
        return SubjectMaker.crop(original,offset:drag,zoom:scale,circle:mode == "Circle")
    }
    var body:some View {
        NavigationStack {
            VStack(spacing:18) {
                Picker("Selection",selection:$mode) {
                    if automatic != nil || detecting {Text("Subject").tag("Subject")}
                    Text("Circle").tag("Circle")
                    Text("Square").tag("Square")
                }.pickerStyle(.segmented).padding(.horizontal)
                Spacer(minLength:0)
                if let picture {
                    preview(picture)
                    if mode != "Subject" {
                        HStack {
                            Image(systemName:"minus.magnifyingglass")
                            Slider(value:$scale,in:1...4)
                            Image(systemName:"plus.magnifyingglass")
                        }.padding(.horizontal,32).accessibilityLabel("Cutout zoom")
                        Text("Drag the photo to frame your sticker.").font(.footnote).foregroundStyle(.secondary)
                    }
                    Spacer(minLength:0)
                    HStack(spacing:10) {
                        Button("Copy",systemImage:"doc.on.doc") {
                            if let data=picture.pngData() {
                                UIPasteboard.general.setItems([[UTType.png.identifier:data]],
                                    options:[.localOnly:true,.expirationDate:Date().addingTimeInterval(120)])
                                message="Copied for two minutes"
                            }
                        }
                        Button("Add Sticker",systemImage:"plus.circle") {
                            guard let data=SubjectMaker.compact(picture),library.addCutout(PhotoCutout(source:photo.id,png:data)) else {
                                message="Couldn’t save the sticker."
                                return
                            }
                            added=true
                        }.buttonStyle(.borderedProminent).accessibilityIdentifier("subject.add")
                        Button("Share",systemImage:"square.and.arrow.up") {prepareShare(picture)}
                            .accessibilityIdentifier("subject.share")
                    }.labelStyle(.titleOnly).buttonStyle(.bordered).controlSize(.large)
                } else if detecting {
                    ProgressView("Finding the subject…").padding()
                } else {
                    ContentUnavailableView("No Preview",systemImage:"photo.badge.exclamationmark",
                        description:Text("The selected photo could not be read."))
                }
                if !message.isEmpty {Text(message).font(.footnote).foregroundStyle(.secondary).padding(.horizontal)}
                Spacer(minLength:0)
            }
            .padding(.vertical).navigationTitle("Lift Subject").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.cancellationAction){ Button(role:.cancel){dismiss()}.accessibilityIdentifier("subject.close") }}
            .sheet(item:$share) { payload in SystemShare(payload:payload) { _ in share=nil }.onDisappear{payload.cleanUp()} }
            .sheet(isPresented:$added) {
                StickerShelf { _ in added=false }.presentationDetents([.medium,.large])
            }
            .task {
                let item=await PhotoRenderer.load(library.mediaURL(photo),movie:false,edit:photo.edit,size:1400)
                guard !Task.isCancelled else {return}
                original=item
                if let item {
                    let result=await Task.detached(priority:.userInitiated) {SubjectMaker.detect(item)}.value
                    guard !Task.isCancelled else {return}
                    automatic=result
                    if result == nil {
                        if mode == "Subject" {mode="Circle"}
                        message="Automatic selection is unavailable. Choose a crop."
                    }
                }
                detecting=false
            }
        }
    }
    private func preview(_ image:UIImage) -> some View {
        Image(uiImage:image).resizable().scaledToFit().shadow(color:.black.opacity(0.15),radius:6,y:3)
            .frame(maxWidth:272,maxHeight:272).aspectRatio(1,contentMode:.fit)
            .contentShape(.rect).accessibilityIdentifier("subject.preview")
            .gesture(DragGesture().onChanged { value in
                translation=CGSize(width:value.translation.width/272,height:value.translation.height/272)
            }.onEnded { _ in
                guard let original else {return}
                let minimum=min(original.size.width,original.size.height)
                let dx=(scale*original.size.width/minimum-1)/2
                let dy=(scale*original.size.height/minimum-1)/2
                offset=CGSize(width:max(-dx,min(dx,offset.width+translation.width)),
                              height:max(-dy,min(dy,offset.height+translation.height)))
                translation = .zero
            },isEnabled:mode != "Subject")
    }
    private func prepareShare(_ image:UIImage) {
        let url=URL.temporaryDirectory.appendingPathComponent("OpenPhotos-\(UUID().uuidString).png")
        do {
            guard let data=image.pngData() else {throw MediaError.failedToExport}
            try data.write(to:url,options:[.atomic,.completeFileProtection])
            share=SharedItems(urls:[url],photoIDs:[])
        } catch {message=MediaError.failedToExport.localizedDescription}
    }
}

struct StickerShelf:View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Library.self) private var library
    @State private var editing=false
    @State private var emoji=false
    var includeEmoji=false
    var select:(PhotoCutout?)->Void
    var symbol:((String)->Void)?
    private let symbols=["🌻","☀️","🪴","🍓","🐙","🌈","🏖️","🦕","🌟","✨","🥳","🌳","🎨","📸","🦋","🎂","🚲","🐝","🎸","🫶"]
    var body:some View {
        NavigationStack {
            VStack {
                if includeEmoji {
                    Picker("Category",selection:$emoji) {
                        Label("Stickers",systemImage:"photo.on.rectangle.angled").tag(false)
                        Label("Emoji",systemImage:"face.smiling").tag(true)
                    }.pickerStyle(.segmented).padding(.horizontal)
                }
                ScrollView {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:78),spacing:10)],spacing:12) {
                        if emoji {
                            ForEach(symbols,id:\.self) { glyph in
                                Button(glyph){symbol?(glyph);dismiss()}.font(.system(size:46)).frame(height:78)
                            }
                        } else {
                            ForEach(library.availableCutouts) { item in
                                Button {
                                    if editing {library.removeCutout(item)}
                                    else {select(item);dismiss()}
                                } label: {
                                    if let image=UIImage(data:item.png) {
                                        Image(uiImage:image).resizable().scaledToFit().frame(height:75)
                                            .shadow(color:.black.opacity(0.18),radius:4,y:2)
                                            .overlay(alignment:.topTrailing) {
                                                if editing {Image(systemName:"minus.circle.fill").foregroundStyle(.white,.red)}
                                            }
                                    }
                                }.accessibilityLabel(editing ? "Remove photo sticker":"Photo sticker")
                                .accessibilityIdentifier("sticker.item")
                            }
                        }
                    }.padding()
                    if !emoji && library.availableCutouts.isEmpty {
                        ContentUnavailableView("No Stickers",systemImage:"face.smiling",
                            description:Text("Choose Lift Subject in a photo’s More menu to make a sticker."))
                    }
                }
            }
            .navigationTitle("Stickers").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !emoji && !library.availableCutouts.isEmpty {
                    ToolbarItem(placement:.topBarLeading){Button(editing ? "Done":"Edit"){editing.toggle()}}
                }
                ToolbarItem(placement:.topBarTrailing) {Button(role:.cancel){dismiss()}.accessibilityIdentifier("stickers.close")}
            }
        }
    }
}
