import Foundation

enum StarterChecks {
    static func run(_ shelf: IdeaShelf) throws {
        let keys = Set(shelf.ideas.map(\.id))
        for starter in PageStarter.allCases {
            let original = ScrapbookPage(title: "A private page", background: 0xAACCFF)
            var history = PageHistory(original)
            history.start(starter)
            let page = history.page
            precondition(page.id == original.id && page.title == original.title)
            precondition(page.images.count >= 3 && page.valid(allowed: keys))
            let encoded = try PropertyListEncoder().encode(page)
            let roundTrip = try PropertyListDecoder().decode(ScrapbookPage.self, from: encoded)
            precondition(roundTrip == page)
            precondition(history.focused?.content == .words(starter.rawValue))
            history.start(starter)
            precondition(history.page == page)
            history.undo()
            precondition(history.page == original && !history.canUndo)
            history.redo()
            precondition(history.page == page && history.page.pieces.count > 4)
            let ids = Set(page.pieces.map(\.id))
            precondition(Set(starter.page().pieces.map(\.id)).isDisjoint(with: ids))
            for piece in page.pieces {
                var moved = piece
                moved.adjust(x: 0.42, y: 0.91, width: 0.39, angle: 110)
                history.change { $0.replace(moved) }
                precondition(history.page.piece(piece.id) == moved && history.page.valid(allowed: keys))
                history.undo()
                precondition(history.page == page)
            }
        }
        print("Verified three editable collage starters, photo links, layer edits and undo across serialization")
    }
}
