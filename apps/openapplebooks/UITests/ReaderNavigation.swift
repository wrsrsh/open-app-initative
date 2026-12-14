import XCTest

extension OpenAppleBooksUITests {
    func testLaterChapterAndReturn() {
        start()
        guard reading() else { return }
        tap("reader.title")
        XCTAssertTrue(expect("reader.title").label.contains("left in chapter"))
        let initial = expect("reader.position").label
        snap(74, "chapter-progress")
        tap("reader.menu")
        snap(75, "before-contents", "reader.contents")
        let before = expect("reader.contents").label
        tap("reader.contents")
        snap(76, "chapter-directory", "contents.chapter.0")
        position("contents.chapter.49", near: 0.57, limit: 14)
        snap(77, "later-chapters")
        tap("contents.chapter.49")
        snap(78, "fiftieth-chapter", "reader.return")
        XCTAssertNotEqual(expect("reader.position").label, initial)
        tap("reader.menu")
        snap(79, "later-progress", "reader.contents")
        XCTAssertNotEqual(expect("reader.contents").label, before)
        screenPoint(0.20, 0.45).tap()
        checkReaderTarget("reader.return")
        tap("reader.return")
        XCTAssertEqual(expect("reader.position").label, initial)
    }

    func testPassageSearchAndHistory() {
        start()
        guard reading() else { return }
        tap("reader.menu")
        snap(75, "before-passage-search", "reader.search")
        tap("reader.search")
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        snap(80, "new-passage-search")
        field.tap()
        field.typeText("Rosings")
        snap(81, "matching-passages", "reader.firstResult")
        tap("reader.firstResult")
        snap(82, "highlighted-result", "reader.return")
        checkReaderTarget("reader.return")
        tap("reader.menu")
        tap("reader.search")
        snap(83, "previous-queries", "reader.history.Rosings")
        tap("reader.history.Rosings")
        expect("reader.firstResult")
        tap("reader.firstResult")
        tap("reader.menu")
        tap("reader.search")
        tap("reader.historyClear")
        XCTAssertTrue(element("reader.history.Rosings").waitForNonExistence(timeout: 6))
        XCTAssertFalse(element("reader.historyClear").exists)
    }
}
