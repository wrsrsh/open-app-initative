import Foundation

enum PresetChecks {
    static func run() throws {
        let location = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: location) }
        let archive = StudioArchive(directory: location)
        var library = StudioShelf(works: [Artwork("Islands", width: 1200, height: 900)])
        let legacy = try PropertyListEncoder().encode(library.swatches)
        let existing = try PropertyListDecoder().decode(SwatchBook.self, from: legacy)
        precondition(existing.savedBrushes == nil && existing.validBrushes)
        for bad in ["", "  ", "\n", String(repeating: "a", count: 49)] {
            precondition(library.swatches.keepBrush(named: bad, settings: existing) == nil)
        }
        var comparisons = 0
        for (index, nib) in Nib.allCases.enumerated() {
            let fraction = Double(index + 1) / Double(Nib.allCases.count + 1)
            var recipe = existing.practiceSettings()
            recipe.use(nib)
            recipe.width = fraction
            recipe.flow = 1.0 - fraction
            recipe.smoothing = 0.35 + fraction / 4
            recipe.dynamics = BrushDynamics(firmness: 1 - fraction, taper: fraction)
            let name = "Harbor \(index)"
            let id = library.swatches.keepBrush(named: "\n  Harbor  \(index) ", settings: recipe)
            let preset = library.swatches.brushes[0]
            precondition(preset.id == id && preset.name == name && preset.matches(recipe))
            precondition(library.swatches.keepBrush(named: name.uppercased(), settings: recipe) == nil)
            for tool in [PaintTool.brush, .smudge, .eraser] {
                var selected = existing
                selected.activate(tool)
                selected.color = Pigment(0xAB6E20)
                let previous = selected
                selected = preset.applied(to: selected)
                precondition(selected.activeTip == previous.activeTip && selected.color == previous.color)
                precondition(preset.matches(selected) && selected.dynamics == recipe.dynamics)
                let a = BrushIllustration.stroke(recipe, pressureRamp: false)
                let b = BrushIllustration.stroke(selected, pressureRamp: false)
                precondition(a == b)
                selected.flow = 0.01
                precondition(!preset.matches(selected) && preset.matches(recipe))
                comparisons += 1
            }
        }
        precondition(library.swatches.brushes.count == Nib.allCases.count && library.swatches.validBrushes)
        let saved = library.swatches.brushes[0]
        precondition(!library.swatches.renameBrush(saved.id, to: "harbor 0"))
        precondition(library.swatches.renameBrush(saved.id, to: "Evening tide"))
        try archive.save(library)
        var reopened = try archive.load()
        precondition(reopened.swatches == library.swatches)
        precondition(reopened.swatches.brushes[0].name == "Evening tide")

        // Reject malformed metadata before touching any existing artwork.
        func reject(_ bad: [BrushPreset]) throws {
            var broken = library
            broken.works[0].name = "Uncommitted"
            broken.swatches.savedBrushes = bad
            do {
                try archive.save(broken)
                preconditionFailure("Invalid brush was accepted")
            } catch {}
            let valid = try archive.load()
            precondition(valid.works[0].name == "Islands" && valid.swatches == library.swatches)
        }
        try reject([saved, saved])
        var invalid = existing
        invalid.width = .infinity
        try reject([BrushPreset(name: "Oversize", settings: invalid)])
        invalid = existing
        invalid.flow = .nan
        try reject([BrushPreset(name: "Overpaint", settings: invalid)])
        for brush in reopened.swatches.brushes { reopened.swatches.removeBrush(brush.id) }
        precondition(reopened.swatches.savedBrushes == nil && reopened.swatches == existing)
        try archive.save(reopened)
        let emptied = try archive.load()
        precondition(emptied.swatches.brushes.isEmpty)
        print("Verified \(comparisons) brush and tool combinations, named copies, exact previews, rename, deletion and invalid metadata")
    }
}
