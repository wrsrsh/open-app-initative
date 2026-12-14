import Foundation

enum CameraChecks {
    static func run() throws {
        let sizes = [CGSize(width: 320, height: 624), CGSize(width: 440, height: 854),
                     CGSize(width: 768, height: 1000), CGSize(width: 1278, height: 760)]
        let frames = [CGRect(x: -200, y: -48, width: 710, height: 520),
                      CGRect(x: 0, y: 0, width: 110, height: 92),
                      CGRect(x: -2300, y: -5000, width: 18600, height: 48000)]
        func equal(_ point: CGPoint, _ expected: CGPoint) {
            precondition(abs(point.x - expected.x) < 1e-7 && abs(point.y - expected.y) < 1e-7)
        }
        var checked = 0
        for size in sizes {
            for frame in frames {
                let view = BoardCamera.fit(frame, in: size)
                precondition(view.saved.valid)
                let top = view.project(frame.origin)
                let end = view.project(CGPoint(x: frame.maxX, y: frame.maxY))
                precondition(top.x >= 20 && top.y >= 20 && end.x < size.width && end.y < size.height)
                for x in 0...10 {
                    for y in 0...10 {
                        let anchor = CGPoint(x: Double(x) / 10, y: Double(y) / 10)
                        let screen = CGPoint(x: size.width * anchor.x, y: size.height * anchor.y)
                        let target = view.world(screen)
                        equal(view.project(target), screen)
                        for factor: CGFloat in [0.001, 0.91, 1, 1.43, 2.5, 500] {
                            let zoom = view.zoomed(factor, at: anchor)
                            precondition(zoom.saved.valid)
                            equal(zoom.world(screen), target)
                            let shifted = zoom.panned(CGSize(width: -46.2, height: 106))
                            equal(shifted.project(target), CGPoint(x: screen.x - 46.2, y: screen.y + 106))
                            equal(shifted.world(shifted.project(frame.origin)), frame.origin)
                            let note = CGRect(x: -27, y: 214, width: 260, height: 120)
                            let moved = zoom.moved(note, by: CGSize(width: 21, height: -58),
                                                   snap: false, grid: false)
                            let start = zoom.project(note.origin)
                            equal(zoom.project(moved.origin), CGPoint(x: start.x + 21, y: start.y - 58))
                            let snapped = zoom.moved(note, by: CGSize(width: 21, height: -58),
                                                     snap: true, grid: true)
                            let cell = zoom.gridStep
                            precondition(cell * zoom.scale >= 14 - 1e-7)
                            equal(snapped.origin, CGPoint(x: (moved.minX / cell).rounded() * cell,
                                                          y: (moved.minY / cell).rounded() * cell))
                            let scaled = zoom.resized(note, by: CGSize(width: 11, height: -9))
                            precondition(abs(scaled.width - min(1800, 260 + 11 / zoom.scale)) < 1e-8)
                            precondition(abs(scaled.height - max(52, 120 - 9 / zoom.scale)) < 1e-8)
                            checked += 1
                        }
                    }
                }
            }
        }

        var work = MuseWorkspace(title: "Camera")
        let root = work.root
        let child = work.store(MuseCard(.board, "Child"))
        work.place(child, on: root)
        var history = MuseHistory(work)
        let home = BoardPosition(center: CGPoint(x: 30, y: 99), scale: 0.25)
        let nested = BoardPosition(center: CGPoint(x: 11, y: -590), scale: 2.6)
        precondition(history.remember(home, on: root) && !history.canUndo)
        precondition(!history.remember(home, on: root))
        history.edit { $0.cards[child]?.title = "Revised" }
        history.navigate(to: child)
        precondition(history.remember(nested, on: child))
        history.undo()
        precondition(history.workspace.boards[child]?.position == nested && history.canRedo)
        precondition(history.remember(nil, on: root))
        history.redo()
        precondition(history.workspace.boards[root]?.position == nil)
        precondition(history.workspace.boards[child]?.position == nested)
        let broken = BoardPosition(center: CGPoint(x: 0, y: CGFloat.nan), scale: 1)
        precondition(!history.remember(broken, on: child))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let archive = MuseArchive(folder: folder)
        try archive.save(history.workspace)
        let restored = try archive.load()
        let camera = BoardCamera.restore(restored.boards[child]?.position, bounds: frames[0], size: sizes[2])
        equal(camera.project(nested.center), CGPoint(x: sizes[2].width / 2, y: sizes[2].height / 2))
        precondition(camera.scale == nested.scale)
        print("Checked \(checked) board anchors, panning, content undo, fit, viewport persistence and size changes")
    }
}
