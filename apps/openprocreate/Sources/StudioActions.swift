import SwiftUI

private enum ActionPage: String, CaseIterable {
    case add = "Add", canvas = "Canvas", share = "Share", preferences = "Prefs", help = "Help"
    var icon: String {
        switch self {
        case .add: "plus.square"
        case .canvas: "rectangle"
        case .share: "square.and.arrow.up"
        case .preferences: "switch.2"
        case .help: "questionmark.circle"
        }
    }
}

struct StudioActions: View {
    @Bindable var session: CanvasSession
    var onShare: () -> Void
    var onPhoto: () -> Void
    var onText: () -> Void
    @State private var page = ActionPage.add

    var body: some View {
        VStack(spacing:0) {
            PanelHead(title:"Actions")
            HStack(spacing:0) {
                ForEach(ActionPage.allCases,id:\.self) { section in
                    Button { page = section } label: {
                        VStack(spacing:6) {
                            Image(systemName:section.icon).font(.title3)
                            Text(section.rawValue).font(.caption.weight(.semibold))
                        }
                        .frame(maxWidth:.infinity,minHeight:54)
                        .foregroundStyle(section == page ? Color.blue : Color.secondary)
                    }
                    .buttonStyle(.plain).accessibilityIdentifier("actions-"+section.rawValue)
                }
            }.padding(.horizontal,8).padding(.bottom,11)
            Divider()
            ScrollView {
                VStack(alignment:.leading,spacing:0) {
                    switch page {
                    case .add: add
                    case .canvas: canvas
                    case .share: share
                    case .preferences: preferences
                    case .help: help
                    }
                }.padding(.horizontal,16)
            }
        }
    }

    private func action(_ name: String, _ icon: String, _ callback: @escaping () -> Void) -> some View {
        VStack(spacing:0) {
            Button {
                session.panel = nil
                callback()
            } label: {
                HStack(spacing:11) {
                    Image(systemName:icon).frame(width:24).foregroundStyle(.secondary)
                    Text(name)
                    Spacer()
                }.frame(minHeight:49).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("action-"+name)
            Divider()
        }
    }

    private var add: some View {
        Group {
            action("Insert a photo","photo",onPhoto)
            action("Add text","textformat",onText)
            action("Add a layer","square.stack") { session.addLayer() }
            action("Fill layer","paintbrush.fill") { session.fillLayer() }
            action("Copy canvas","doc.on.doc") {
                UIPasteboard.general.image = PaintRenderer.composite(session.art)
                session.tell("Canvas copied")
            }
            action("Paste image","doc.on.clipboard") {
                guard let data = UIPasteboard.general.image?.pngData() else { session.tell("No image to paste"); return }
                session.insertPhoto(data)
            }
        }
    }

    private var canvas: some View {
        Group {
            Toggle("Drawing guide",isOn:$session.tools.showGrid).frame(height:53)
            Divider()
            action("Fit to screen","arrow.up.left.and.arrow.down.right") { session.fitTick += 1 }
            action("Full screen","rectangle.expand.vertical") { session.fullScreen = true }
            action("QuickMenu","circle.hexagongrid") { session.panel = .quick }
            LabeledContent("Dimensions",value:session.art.dimensions).padding(.vertical,12)
            LabeledContent("Resolution",value:"\(session.art.dpi) DPI")
            LabeledContent("Layers",value:"\(session.art.layers.count) of \(session.art.layerLimit)").padding(.vertical,12)
        }
    }

    private var share: some View {
        Group {
            action("Share artwork","square.and.arrow.up",onShare)
            action("Copy canvas","doc.on.doc") {
                UIPasteboard.general.image = PaintRenderer.composite(session.art)
                session.tell("Copied")
            }
            Text("Choose PNG, JPEG or PDF in the preview. Hidden layers and drawing guides are left out.")
                .font(.footnote).foregroundStyle(.secondary).padding(.vertical,12)
        }
    }

    private var preferences: some View {
        Group {
            Toggle("Right-side controls",isOn:$session.tools.rightHandedRail).frame(minHeight:52)
            Divider()
            Toggle("Apple Pencil only",isOn:$session.tools.pencilOnly).frame(minHeight:52)
                .accessibilityIdentifier("pencil-only")
            Divider()
            Text("Stroke stabilization").padding(.top,17)
            Slider(value:$session.tools.smoothing,in:0...1).accessibilityLabel("Stroke stabilization")
            Text("Increase stabilization for smoother curves and lettering.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var help: some View {
        VStack(alignment:.leading,spacing:15) {
            Text("Pinch, twist or move with two fingers. Pinch in quickly to fit the page to the screen.")
            Text("Tap with two fingers to undo or three to redo. Keep them still on the canvas to repeat. Tap with four fingers to hide the controls.")
            Text("Finish a line, arc or shape and hold still until the outline snaps. Keep dragging to resize or turn it. Tap another finger for a regular shape or a 15° step.")
            Text("Hold one finger still before drawing, or tap the square between the sliders to pick a color. Slide across the artwork and lift to keep it. Drag the color button onto a region to fill it. Hold still before lifting and slide left or right to adjust the threshold.")
            Text("A Pencil double tap or squeeze follows your choice in Settings. Tilt the Graphite tip to shade with its side.")
            Text("Drag a blue corner to resize a selection. In Transform, use the green handle to rotate, or drag inside to move.")
            Text("Tap a selected layer to change opacity, blending, order or its name. Adjustments and transforms flatten just that layer.")
        }.font(.subheadline).padding(.vertical,14)
    }
}

struct StudioShortcuts: View {
    let session: CanvasSession
    var body: some View {
        PanelHead(title:"QuickMenu")
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:2),spacing:8) {
            quick("New layer","plus") { session.addLayer() }
            quick("Merge down","square.2.layers.3d") { session.mergeDown() }
            quick("Color drop","drop.fill") { session.choose(.drop) }
            quick("Fit to screen","rectangle") { session.fitTick += 1 }
            quick("Flip layer","arrow.left.and.right") { session.pose.flipX = true; session.applyTransform() }
            quick("Clear layer","trash") {
                if session.editable() { session.edit("Clear layer") { $0.active.replace() } }
            }
        }.padding(.horizontal,12)
    }

    private func quick(_ name: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button {
            session.panel = nil
            action()
        } label: {
            Label(name,systemImage:icon).font(.footnote.weight(.semibold))
                .frame(maxWidth:.infinity,minHeight:62)
                .background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:11))
        }.buttonStyle(.plain)
    }
}

struct StudioToneList: View {
    let session: CanvasSession
    var body: some View {
        VStack(spacing:0) {
            PanelHead(title:"Adjustments")
            Divider()
            ScrollView {
                row("Hue, Saturation, Brightness","slider.horizontal.3",ToneAdjustment())
                row("Gaussian Blur","drop",ToneAdjustment(blur:8))
                row("Monochrome","circle.lefthalf.filled",ToneAdjustment(saturation:0))
                row("Vibrance","sun.max",ToneAdjustment(saturation:1.32,contrast:1.1))
                row("High Contrast","circle.dashed",ToneAdjustment(contrast:1.48))
            }
        }
    }

    private func row(_ label: String, _ icon: String, _ tone: ToneAdjustment) -> some View {
        Button {
            guard session.editable() else { session.panel = nil; return }
            session.panel = nil
            session.editingTone = true
            session.tone = tone
        } label: {
            HStack(spacing:10) {
                Image(systemName:icon).frame(width:22).foregroundStyle(.secondary)
                Text(label).font(.subheadline.weight(.medium))
                Spacer()
                Image(systemName:"chevron.forward").font(.caption).foregroundStyle(.secondary)
            }.frame(height:46).padding(.horizontal,13).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("adjust-"+label)
    }
}

struct InsertLettering: View {
    let session: CanvasSession
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var font = "AvenirNext-Bold"
    @State private var size = 0.10
    private let typefaces = ["AvenirNext-Bold","Georgia-Italic","HelveticaNeue","Menlo-Bold","Baskerville"]

    var body: some View {
        NavigationStack {
            VStack(spacing:24) {
                TextField("Text",text:$text,axis:.vertical)
                    .font(.custom(font,size:33)).multilineTextAlignment(.center)
                    .foregroundStyle(session.tools.color.color).lineLimit(1...5)
                    .padding(20).frame(maxWidth:.infinity,minHeight:180)
                    .background((session.art.paper?.color ?? Color.gray),in:RoundedRectangle(cornerRadius:9))
                    .accessibilityIdentifier("lettering")
                Picker("Font",selection:$font) {
                    ForEach(typefaces,id:\.self) { name in Text(name).font(.custom(name,size:20)).tag(name) }
                }
                Slider(value:$size,in:0.02...0.35).accessibilityLabel("Type size")
                Spacer()
            }.padding(20)
            .navigationTitle("Add text").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Add") {
                        let points = Double(min(session.art.width,session.art.height))*size
                        if let bitmap = PaintRenderer.stamp(session.art,text:text,color:session.tools.color,font:font,size:points) {
                            session.addLayer(PaintLayer(name:String(text.prefix(30)),bitmap:bitmap))
                            session.choose(.transform)
                        }
                        dismiss()
                    }.disabled(text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
