import SwiftUI
import UIKit
import ImageIO

@Observable
final class PaintStudio {
    private(set) var shelf: StudioShelf
    var current: CanvasSession?
    var stack: String?
    var warning: String?
    private var storage: StudioArchive
    private var canSave = true

    init() {
        let args = ProcessInfo.processInfo.arguments
        let testing = args.contains("-checkpoints")
        let root = URL.applicationSupportDirectory.appendingPathComponent(testing ? "Studio-Checkpoints" : "Studio")
        let archive = StudioArchive(directory:root)
        storage = archive
        if testing && args.contains("-fresh") { try? FileManager.default.removeItem(at:root) }
        do {
            shelf = try archive.load()
        } catch {
            shelf = StudioShelf(works:[])
            canSave = false
            warning = "Your gallery could not be opened. Its original files have been preserved. \(error.localizedDescription)"
        }
    }

    func save(changed: Set<UUID>? = nil) {
        guard canSave else {
            warning = "The gallery could not be opened. Export a copy of this canvas before leaving."
            return
        }
        do { try storage.save(shelf,changed:changed) }
        catch { warning = "Couldn’t save to this device. \(error.localizedDescription)" }
    }

    func open(_ item: Artwork) {
        current = CanvasSession(item,swatches:shelf.swatches) { [weak self] item, tools in
            guard let self, let row = self.shelf.works.firstIndex(where: { $0.id == item.id }) else { return }
            self.shelf.works[row] = item
            self.shelf.swatches = tools
            self.save(changed:[item.id])
        }
    }

    func savePreset(_ template: CanvasTemplate) {
        shelf.remember(template)
        save(changed:[])
    }

    func deletePreset(_ id: UUID) {
        shelf.templates.removeAll { $0.id == id }
        save(changed:[])
    }

    func create(_ item: Artwork, saving template: CanvasTemplate? = nil) {
        if let template { shelf.remember(template) }
        var copy = item
        copy.stack = stack
        shelf.works.insert(copy,at:0)
        save(changed:[copy.id])
        open(copy)
    }

    func close() {
        current?.save()
        current = nil
    }

    func rename(_ id: UUID, to value: String) {
        guard let row = shelf.works.firstIndex(where: { $0.id == id }) else { return }
        let name = value.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        shelf.works[row].name = name
        save(changed:[id])
    }

    func delete(_ ids: Set<UUID>) {
        shelf.works.removeAll { ids.contains($0.id) }
        save(changed:[])
    }

    func duplicate(_ ids: Set<UUID>) {
        shelf.duplicate(ids)
        save(changed:[])
    }

    func reorder(_ id:UUID,onto target:UUID) {
        guard shelf.move(id,onto:target) else { return }
        save(changed:[])
    }

    func group(_ ids: Set<UUID>, as name: String?) {
        shelf.group(ids,into:name)
        save(changed:ids)
    }

    func importImage(_ bytes: Data, name: String = "Imported artwork") {
        guard let image = StudioImport.photo(bytes), let data = image.pngData() else {
            warning = "Choose a photo or an image file that can be opened."
            return
        }
        create(Artwork(name,width:Int(image.size.width),height:Int(image.size.height),image:data))
    }
}

enum StudioImport {
    /// Decode once at the largest supported canvas size, preserving EXIF orientation.
    static func photo(_ bytes: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData,nil) else { return nil }
        let options: [CFString:Any] = [
            kCGImageSourceThumbnailMaxPixelSize:4096,
            kCGImageSourceCreateThumbnailFromImageAlways:true,
            kCGImageSourceCreateThumbnailWithTransform:true
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source,0,options as CFDictionary) else { return nil }
        return UIImage(cgImage:cg)
    }
}

enum StudioPanel: String, CaseIterable {
    case actions = "Actions"
    case tones = "Adjustments"
    case library = "Brush Library"
    case layers = "Layers"
    case colors = "Colors"
    case quick = "QuickMenu"
}

@Observable
final class CanvasSession: Identifiable {
    let id = UUID()
    private(set) var history: EditingHistory
    var tools: SwatchBook
    private var drawingTools = DrawingTools()
    var tool: PaintTool = .brush {
        didSet {
            drawingTools.recall(tool)
            tools.activate(tool)
        }
    }
    var panel: StudioPanel? {
        didSet { if panel != .layers { opacityDraft = nil } }
    }
    private var opacityDraft: (layer: UUID, value: Double)?
    var selection: CGRect?
    private var copiedBounds: CGRect?
    var pose = LayerPose()
    var tone = ToneAdjustment()
    var fitTick = 0
    var notice = ""
    var noticeID = UUID()
    var fullScreen = false
    private(set) var editingTone = false
    var originalTone = false
    var previewTone: ToneAdjustment { originalTone ? ToneAdjustment() : tone }

    func beginTone(_ preset: ToneAdjustment) {
        panel = nil
        guard editable() else { return }
        guard !art.active.isEmpty else { tell("Draw on this layer before adjusting it"); return }
        originalTone = false
        tone = preset
        editingTone = true
    }

    func resetTone() {
        tone = ToneAdjustment()
        originalTone = false
    }

    var art: Artwork { history.artwork }
    var previewArt: Artwork {
        guard let draft = opacityDraft,draft.layer == art.selected else { return art }
        var preview = art
        preview.active.opacity = draft.value
        return preview
    }

    func previewOpacity(_ value: Double, layer: UUID) {
        guard art.selected == layer,!art.active.locked,panel == .layers else { return }
        opacityDraft = (layer,max(0,min(value,1)))
    }

    func commitOpacity(_ layer: UUID) {
        guard let draft = opacityDraft,draft.layer == layer else { return }
        opacityDraft = nil
        guard art.selected == layer,!art.active.locked else { return }
        edit("Layer opacity") { $0.active.opacity = draft.value }
    }

    func moveLayer(_ id: UUID, onto destination: UUID) {
        guard let layer = art.layers.first(where: { $0.id == id }),id != destination else { return }
        guard !layer.locked else { tell("Unlock the layer to move it"); return }
        opacityDraft = nil
        edit("Move layer") { $0.moveLayer(id,onto:destination) }
    }
    private let onSave: (Artwork, SwatchBook) -> Void

    init(_ art: Artwork, swatches: SwatchBook, onSave: @escaping (Artwork, SwatchBook) -> Void) {
        history = EditingHistory(art)
        tools = swatches
        self.onSave = onSave
        tools.activate(.brush)
    }

    var diameter: Double {
        max(1.0, Double(min(art.width,art.height)) * 0.19 * pow(tools.width,1.32))
    }

    func tell(_ text: String) {
        notice = text
        noticeID = UUID()
    }

    func save() { onSave(art,tools) }

    func edit(_ name: String, _ update: (inout Artwork) -> Void) {
        guard history.edit(name,update) else { return }
        copiedBounds = nil
        save()
    }

    func select(_ id: UUID) {
        opacityDraft = nil
        history.select(id)
        copiedBounds = nil
        selection = nil
        pose = LayerPose()
        tone = ToneAdjustment()
    }

    func editable() -> Bool {
        if !art.active.visible { tell("Layer is hidden"); return false }
        if art.active.locked { tell("Layer is locked"); return false }
        return true
    }

    func undo() {
        if editingTone { cancel(); tell("Adjustment canceled"); return }
        resetTransient()
        if let action = history.undo() { tell("Undo \(action)"); save() }
        else { tell("No actions to undo") }
    }

    func redo() {
        if editingTone { cancel(); tell("Adjustment canceled"); return }
        resetTransient()
        if let action = history.redo() { tell("Redo \(action)"); save() }
        else { tell("No actions to redo") }
    }

    private func resetTransient() {
        opacityDraft = nil
        copiedBounds = nil
        resetTone()
        pose = LayerPose()
        selection = nil
        editingTone = false
        if [.select,.transform].contains(tool) { tool = .brush }
    }

    func choose(_ next: PaintTool) {
        if tool == .transform { applyTransform() }
        if editingTone { applyTone() }
        if next == .transform && !editable() { return }
        if tool == next && [.brush,.smudge,.eraser].contains(next) {
            panel = panel == .library ? nil : .library
            return
        }
        panel = nil
        if next == .transform {
            selection = selection ?? copiedBounds
        } else { selection = nil }
        copiedBounds = nil
        tool = next
        if next == .sample { tell("Touch the canvas to pick a color") }
        if next == .drop { tell("Tap a region to fill") }
    }

    func toggle(_ next: StudioPanel) {
        if tool == .transform { applyTransform() }
        if editingTone { applyTone() }
        if tool == .select && (next != .tones || selection == nil) {
            selection = nil
            tool = .brush
        }
        panel = panel == next ? nil : next
    }

    func pencilAction(_ action: UIPencilPreferredAction) {
        switch action {
        case .switchEraser, .switchPrevious:
            let next = action == .switchEraser ? drawingTools.eraserToggle : drawingTools.previous
            choose(next)
            tell(next.rawValue.capitalized)
        case .showColorPalette:
            fullScreen = false
            toggle(.colors)
        case .showInkAttributes:
            fullScreen = false
            if tool != drawingTools.current { choose(drawingTools.current) }
            toggle(.library)
        case .showContextualPalette:
            fullScreen = false
            toggle(.quick)
        case .ignore, .runSystemShortcut: break
        @unknown default: break
        }
    }

    func brush(_ nib: Nib) {
        tools.use(nib)
        save()
        panel = nil
    }

    func stroke(_ line: InkStroke) {
        guard !editingTone, editable(), !line.points.isEmpty else { return }
        if tool == .smudge {
            guard !art.active.isEmpty, line.points.count > 1 else { return }
            let source = PaintRenderer.layer(art.active,in:art)
            let result = PaintRenderer.smear(source,stroke:line,rect:art.bounds)
            replace(with:result,name:"Smudge")
        } else {
            edit(line.erase ? "Erase" : "Paint stroke") { $0.active.marks.append(line) }
        }
    }

    func replace(with image: UIImage, name: String) {
        guard editable(), let bytes = image.pngData() else { return }
        edit(name) { $0.active.replace(with:bytes) }
    }

    func fill(at point: CGPoint) {
        guard editable() else { return }
        defer { tool = .brush }
        if art.active.isEmpty {
            fillLayer()
        } else if let data = PaintRenderer.drop(tools.color,at:point,into:art,tolerance:tools.dropTolerance) {
            edit("Color drop") { $0.active.replace(with:data) }
        }
    }

    func fillLayer() {
        guard editable() else { return }
        let color = tools.color
        edit("Fill layer") { $0.active.replace(fill:color) }
    }

    func addLayer(_ layer: PaintLayer? = nil) {
        guard art.layers.count < art.layerLimit else { tell("Layer limit for this canvas reached"); return }
        edit("New layer") { $0.insert(layer) }
    }

    func mergeDown() {
        guard editable(), art.index > 0 else { return }
        let below = art.layers[art.index-1]
        guard below.visible, !below.locked else { tell("Unlock and show the layer below"); return }
        var pair = art
        pair.paper = nil
        pair.layers = [below,art.active]
        guard let data = PaintRenderer.composite(pair).pngData() else { return }
        edit("Merge down") {
            $0.removeLayer()
            $0.active.replace(with:data)
            $0.active.mode = .normal
            $0.active.opacity = 1
        }
    }

    func insertPhoto(_ data: Data) {
        guard let image = StudioImport.photo(data) else { tell("Couldn’t open this photo"); return }
        let w = art.size.width, h = art.size.height
        let fit = min(w/image.size.width,h/image.size.height)
        let size = CGSize(width:image.size.width*fit,height:image.size.height*fit)
        let bitmap = PaintRenderer.image(art.size) { _ in
            image.draw(in:CGRect(x:(w-size.width)/2,y:(h-size.height)/2,width:size.width,height:size.height))
        }
        guard let png = bitmap.pngData() else { return }
        addLayer(PaintLayer(name:"Inserted photo",bitmap:png))
    }

    func selectionAction(copy: Bool) {
        guard editable(), let selected = selection, selected.width >= 1, selected.height >= 1 else { return }
        let source = PaintRenderer.layer(art.active,in:art)
        let rendered = PaintRenderer.image(art.size) { ctx in
            if copy { ctx.clip(to:selected) }
            source.draw(in:art.bounds)
            if !copy { ctx.clear(selected) }
        }
        if copy {
            guard let bytes = rendered.pngData() else { tell("Couldn’t copy the selection"); return }
            let layer = PaintLayer(name:"From selection",bitmap:bytes)
            addLayer(layer)
            guard art.selected == layer.id else { return }
            copiedBounds = selected
        } else { replace(with:rendered,name:"Clear selection") }
        selection = nil
        tool = .brush
    }

    func applyTransform() {
        if pose != LayerPose() && editable() {
            let input = PaintRenderer.layer(art.active,in:art)
            let output = PaintRenderer.transformed(input,pose:pose,in:art.bounds,selection:selection)
            replace(with:output,name:"Transform")
        }
        resetTransient()
    }

    func applyTone() {
        if tone != ToneAdjustment() && editable() {
            let source = PaintRenderer.layer(art.active,in:art)
            let adjusted = PaintRenderer.adjusted(source, by: tone, selection: selection, canvas: art.size)
            replace(with: adjusted, name: selection == nil ? "Adjustments" : "Selection adjustment")
        }
        resetTransient()
    }

    func cancel() { resetTransient(); panel = nil }
}
