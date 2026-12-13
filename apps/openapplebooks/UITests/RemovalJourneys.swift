import XCTest

extension OpenAppleBooksUITests {
    private func finishedOnHome() {
        start(empty: true)
        XCTAssertTrue(edition())
        XCTAssertTrue(acquireText())
        tap("books.editionMenu")
        tap("record.finished")
        tap("books.want")
        tap("reader.notice")
        choose("Close")
        XCTAssertTrue(tab("Home"))
        expect("continue.pride")
        expect("more.pride")
    }

    func testContinueEdition() {
        finishedOnHome()
        snap(160, "finished-at-home", "shelf.Want to Read")
        tap("more.pride")
        snap(161, "continue-options", "record.viewStore")
        snap(162, "view-edition-option", "record.removeContinue")
        tap("record.viewStore")
        XCTAssertEqual(expect("books.get").label, "Read")
        XCTAssertEqual(expect("books.want").label, "Remove from Want to Read")
        snap(163, "same-edition")
        position("books.get", near: 0.62)
        snap(164, "same-description", "books.publisher")
        choose("Close")
        expect("continue.pride")
    }

    func testRemoveOnlyFromContinue() {
        finishedOnHome()
        tap("more.pride")
        snap(162, "before-drop", "record.removeContinue")
        tap("record.removeContinue")
        XCTAssertTrue(element("continue.pride").waitForNonExistence(timeout: 5))
        snap(165, "removed-from-continue", "shelf.Want to Read")
        app.terminate()
        start(clean: false)
        expect("shelf.Want to Read")
        XCTAssertFalse(element("continue.pride").exists)
        XCTAssertTrue(tab("Library"))
        expect("library.pride")
    }

    func testOffloadAndRestore() {
        finishedOnHome()
        tap("more.pride")
        snap(162, "before-offload", "record.remove")
        tap("record.remove")
        snap(166, "local-copy-choices", "record.offload")
        tap("record.offload")
        XCTAssertTrue(element("continue.pride").waitForNonExistence(timeout: 5))
        position("shelf.Current Bestsellers", near: 0.27)
        snap(167, "reading-copy-removed", "current.pride")
        app.terminate()
        start(clean: false)
        XCTAssertTrue(edition())
        XCTAssertEqual(expect("books.get").label, "Restore")
        snap(168, "restore-available")
        XCTAssertTrue(acquireText())
        tap("books.editionMenu")
        // The finished date belongs to reading history and survives offloading.
        expect("record.date")
        tap("record.date")
        tap("finished.save")
        tap("books.get")
        expect("reader.menu", timeout: 50)
    }

    func testHideAndRestore() {
        finishedOnHome()
        tap("more.pride")
        tap("record.remove")
        snap(166, "hide-choice", "record.confirmHide")
        tap("record.confirmHide")
        XCTAssertTrue(element("continue.pride").waitForNonExistence(timeout: 5))
        position("shelf.Current Bestsellers", near: 0.27)
        XCTAssertFalse(element("current.pride").exists)
        snap(167, "hidden-from-shelves")
        app.terminate()
        start(clean: false)
        tap("books.account")
        reach("account.hidden").tap()
        tap("hidden-confirm")
        expect("hidden-confirming")
        tap("hidden-confirm")
        tap("unhide.pride")
        expect("hidden-empty")
        choose("Close")
        expect("continue.pride")
        XCTAssertTrue(tab("Library"))
        expect("library.pride")
    }
}
