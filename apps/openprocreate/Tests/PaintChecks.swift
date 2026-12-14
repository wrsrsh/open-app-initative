import Foundation

@main
struct PaintChecks {
    static func main() throws {
        try TipChecks.run()
        try BrushChecks.run()
        try PresetChecks.run()
        PaletteChecks.run()
        try ColorDiscChecks.run()
        ViewportChecks.run()
        ShapeChecks.run()
        FloodChecks.run()
        TransformChecks.run()
        ToneChecks.run()
        try LayerChecks.run()
        try TemplateChecks.run()
        try StudyPlate.check(previewDirectory: CommandLine.arguments.dropFirst().first)
        for rgb in [0x874dfc, 0xff5d31, 0x22eea7, 0x99cc88, 0, 0xffffff, 0x7788ff, 0x1234de] {
            let pigment = Pigment(rgb), hsv = pigment.hsv
            precondition(Pigment(hue: hsv.h, saturation: hsv.s, value: hsv.v).hex == pigment.hex)
        }
        var raster = InkRaster(width: 11, height: 13)
        for y in 0..<13 {
            let index = (y*11+5)*4
            raster.bytes[index+3] = 255
        }
        precondition(raster.drop(Pigment(0x0074AB), atX: 1, y: 3) == 65)
        precondition(raster.drop(Pigment(0x0074AB), atX: 1, y: 3) == 0)
        precondition(raster.drop(Pigment(0x0074AC), atX: 1, y: 3) == 65)
        precondition(raster.drop(Pigment(0xffffff), atX: -1, y: 0) == 0)
        precondition(raster.drop(Pigment(0xFA743D), atX: 7, y: 12) == 65)
        precondition(raster.drop(Pigment(0x112233), atX: 5, y: 6) == 13)
        precondition(raster.bytes[0] == 0 && raster.bytes[1] == 116 && raster.bytes[2] == 172)
        var shelf = StudioShelf.examples
        let ids = Set(shelf.works.prefix(2).map(\.id))
        shelf.group(ids, into: "Study")
        shelf.duplicate(ids)
        precondition(shelf.works.count == Study.allCases.count + 2)
        precondition(Set(shelf.works.map(\.id)).count == shelf.works.count)
        precondition(shelf.works.filter { $0.stack == "Study" }.count == 4)
        var edit = EditingHistory(Artwork("Poppies", width: 1600, height: 1200))
        let firstID = edit.artwork.selected
        edit.edit("Add") { $0.insert() }
        edit.edit("Move") { $0.moveLayer(by: -1) }
        precondition(edit.artwork.index == 0)
        edit.edit("Lock") { $0.active.locked = true }
        precondition(!edit.edit("Delete") { $0.removeLayer() })
        edit.select(firstID)
        var mark = InkStroke(nib: .script, color: Pigment(0xd50b32), diameter: 16, flow: 0.75,
                             erase: false, points: [InkPoint(x: 0, y: 50)])
        for n in 1...50 { mark.append(InkPoint(x: Double(n), y: 51), smoothing: 0.5) }
        mark.append(InkPoint(x: 51, y: 50), smoothing: 0.5, final: true)
        mark.straighten()
        precondition(mark.points.count == 2 && mark.points.last?.x == 51)
        edit.edit("Paint") { $0.active.marks.append(mark) }
        precondition(edit.undo() == "Paint" && edit.artwork.strokeCount == 0)
        precondition(edit.redo() == "Paint" && edit.artwork.strokeCount == 1)
        edit.edit("Duplicate") { $0.duplicateLayer() }
        precondition(edit.artwork.strokeCount == 2)
        _ = edit.undo()
        edit.edit("Rename") { $0.active.name = "Sepals" }
        precondition(!edit.canRedo)
        shelf.works.insert(edit.artwork, at: 0)
        shelf.swatches.remember(mark.color)
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        let store = StudioArchive(directory: path)
        try store.save(shelf)
        let loaded = try store.load()
        precondition(loaded.works == shelf.works && loaded.swatches == shelf.swatches)
        shelf.works.removeLast()
        shelf.works[0].layers[0].opacity = 0.4
        try store.save(shelf, changed: [shelf.works[0].id])
        let changed = try store.load()
        precondition(changed.works == shelf.works)
        shelf.works = []
        try store.save(shelf)
        let empty = try store.load()
        precondition(empty.works.isEmpty)
        print("Paint checks passed: HSV, smoothing, quick shapes, stacks, layers, history, incremental saves and relaunch")
    }
}
