import Foundation

enum LayerChecks {
    static func run() throws {
        var art = Artwork("Coast", width: 640, height: 480, study: .cove)
        let upper = art.active
        var metadata = upper
        metadata.name = "Glaze"
        metadata.mode = .multiply
        metadata.opacity = 0.46
        metadata.visible = false
        metadata.locked = true
        precondition(metadata.samePixels(as:upper))
        metadata.replace(fill:Pigment(0x2827d1))
        precondition(!metadata.samePixels(as:upper))
        var stack = EditingHistory(art)
        precondition(stack.edit("Opacity") { $0.active.opacity = 0.46 })
        precondition(stack.edit("Blend") { $0.active.mode = .multiply })
        precondition(stack.edit("Lock") { $0.active.locked = true })
        let locked = stack.artwork
        precondition(!stack.edit("Move") { $0.moveLayer(by:-1) })
        precondition(!stack.edit("Move") { $0.moveLayer(upper.id,onto:art.layers[0].id) })
        precondition(!stack.edit("Delete") { $0.removeLayer() })
        precondition(!stack.edit("Blend") { $0.active.mode = .darken })
        precondition(!stack.edit("Opacity") { $0.active.opacity = 0.1 })
        precondition(!stack.edit("Clear") { $0.active.replace() })
        precondition(!stack.edit("Unlock and clear") { $0.active.locked = false; $0.active.replace() })
        precondition(!stack.edit("Delete and select") { $0.layers.removeLast(); $0.selected = $0.layers[0].id })
        precondition(stack.artwork == locked)
        precondition(stack.edit("Hide") { $0.active.visible = false })
        precondition(stack.edit("Duplicate") { $0.duplicateLayer() })
        let duplicate = stack.artwork.active
        precondition(!duplicate.locked && !duplicate.visible && duplicate.id != upper.id)
        precondition(duplicate.samePixels(as:upper) && duplicate.mode == .multiply && duplicate.opacity == 0.46)
        precondition(stack.undo() == "Duplicate")
        precondition(stack.undo() == "Hide" && stack.artwork == locked)
        precondition(stack.undo() == "Lock")
        for value in [-0.01, 1.01, .nan, -.infinity, .infinity] as [Double] {
            precondition(!stack.edit("Invalid") { $0.active.opacity = value })
        }
        precondition(stack.redo() == "Lock")
        precondition(stack.redo() == "Hide")
        precondition(stack.redo() == "Duplicate")
        let data = try JSONEncoder().encode(stack.artwork)
        let decoded = try JSONDecoder().decode(Artwork.self,from:data)
        precondition(decoded == stack.artwork)
        var combinations = 0
        for size in 3...24 {
            if size > 3 { precondition(art.insert()) }
            let ids = art.layers.map(\.id)
            for start in ids.indices {
                for finish in ids.indices {
                    var next = art
                    let moved = next.moveLayer(ids[start],onto:ids[finish])
                    precondition(moved == (start != finish))
                    if moved {
                        precondition(next.index == finish && next.selected == ids[start])
                        var expected = ids
                        expected.insert(expected.remove(at:start),at:finish)
                        precondition(next.layers.map(\.id) == expected)
                        precondition(next.moveLayer(ids[start],onto:next.layers[start].id))
                        precondition(next.layers == art.layers)
                    } else {
                        precondition(next == art)
                    }
                    next.moveLayer(by:Int.max)
                    next.moveLayer(by:Int.min)
                    precondition(!next.moveLayer(ids[start],onto:UUID()))
                    precondition(next.layers == art.layers && next.valid)
                    combinations += 1
                }
            }
        }
        print("Layer checks passed for \(combinations) source and destination pairs, lock protection, undo and relaunch")
    }
}
