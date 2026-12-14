import Foundation

enum TemplateChecks {
    static func run() throws {
        var checked = 0
        for dpi in [36,72,96,150,300,600,900,1200] {
            for width in stride(from:32,through:4096,by:31) {
                let source = CanvasTemplate(title:"Sun",width:width,height:4096,dpi:dpi,transparent:true)
                var draft = CanvasDraft(source)
                for unit in CanvasUnit.allCases {
                    precondition(draft.convert(to:unit))
                    precondition(draft.error == nil)
                    let converted = draft.template!
                    precondition(converted.id == source.id && converted.valid)
                    precondition(converted.width == width && converted.height == 4096 && converted.dpi == dpi)
                    precondition(converted.transparent && converted.artwork().paper == nil)
                    draft.rotate()
                    precondition(draft.template!.width == 4096 && draft.template!.height == width)
                    draft.rotate()
                    let restored = CanvasDraft(converted)
                    precondition(restored.template == converted)
                    checked += 1
                }
            }
        }
        var draft = CanvasDraft()
        for text in ["","NaN","10.0","2e3","-2","4097","31","43,21","1.5.4","4000px",String(repeating:"9",count:500)] {
            draft.width = text
            precondition(draft.template == nil && draft.error != nil)
            precondition(!draft.convert(to:.inches))
            precondition(draft.unit == .pixels && draft.width == text)
        }
        draft.width = "1500"
        for text in ["","2e2","35","1201","-300","300.2","1,200","Nan"] {
            draft.dpi = text
            precondition(draft.template == nil && draft.error != nil)
        }
        draft.dpi = "300"
        draft.title = "  Postal\n"
        precondition(draft.convert(to:.inches))
        precondition(draft.width == "5")
        draft.height = "3,5"
        precondition(draft.template?.height == 1050)
        draft.dpi = "600"
        let preset = draft.template!
        precondition(preset.width == 3000 && preset.height == 2100 && preset.name == "Postal")
        let first = preset.artwork()
        var second = preset.artwork()
        second.active.replace(fill:Pigment(0xff7538))
        precondition(first.id != second.id && first.active.id != second.active.id)
        precondition(first.active.isEmpty && !second.active.isEmpty)
        let encoded = try PropertyListEncoder().encode(preset)
        let decoded = try PropertyListDecoder().decode(CanvasTemplate.self,from:encoded)
        precondition(decoded == preset)
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:path) }
        var shelf = StudioShelf(works:[first])
        let archive = StudioArchive(directory:path)
        try archive.save(shelf)
        // Decode the manifest form shipped before reusable canvas presets.
        let index = path.appendingPathComponent("Gallery.plist")
        var legacy = try PropertyListSerialization.propertyList(from:Data(contentsOf:index),format:nil) as! [String:Any]
        legacy["templates"] = nil
        try PropertyListSerialization.data(fromPropertyList:legacy,format:.binary,options:0).write(to:index)
        shelf = try archive.load()
        precondition(shelf.works == [first] && shelf.templates.isEmpty)
        shelf.remember(preset)
        var updated = preset
        updated.width = 768
        shelf.remember(updated)
        try archive.save(shelf,changed:[])
        let saved = try archive.load()
        precondition(saved.templates == [updated] && saved.works == [first])
        shelf.templates.removeAll()
        try archive.save(shelf,changed:[])
        let removed = try archive.load()
        precondition(removed.templates.isEmpty && removed.works == [first])
        print("Validated \(checked) canvas unit conversions, orientation, invalid input and independent canvases")
    }
}
