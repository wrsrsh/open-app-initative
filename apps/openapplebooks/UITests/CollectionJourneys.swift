import XCTest

extension OpenAppleBooksUITests {
    func addReadingList(_ name: String) {
        tap("books.newCollection")
        let field = expect("books.collectionName")
        field.tap()
        field.typeText(name)
        tap("books.collectionSave")
        expect("custom." + name)
    }

    func testCreateAndRemoveACollection() {
        start()
        guard tab("Library") else { return }
        tap("books.collections")
        snap(189, "before-new-collection", "books.newCollection")
        tap("books.newCollection")
        let field = expect("books.collectionName")
        field.tap()
        XCTAssertFalse(expect("books.collectionSave").isEnabled)
        snap(193, "empty-collection-field")
        field.typeText("2024 Reads")
        XCTAssertTrue(expect("books.collectionSave").isEnabled)
        snap(194, "named-collection")
        tap("books.collectionSave")
        expect("custom.2024 Reads")
        addReadingList("2025 Reads")
        snap(195, "reading-lists", "custom.2025 Reads")

        tap("collections.edit")
        snap(196, "editing-collections", "collections.remove.2024 Reads")
        tap("collections.remove.2024 Reads")
        snap(197, "exposed-deletion", "collections.delete.2024 Reads")
        tap("collections.delete.2024 Reads")
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.buttons["Delete"].waitForExistence(timeout: 5))
        snap(198, "collection-warning")
        alert.buttons["Cancel"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 6))
        tap("collections.remove.2024 Reads")
        tap("collections.delete.2024 Reads")
        XCTAssertTrue(alert.buttons["Delete"].waitForExistence(timeout: 5))
        alert.buttons["Delete"].tap()
        XCTAssertTrue(element("collections.remove.2024 Reads").waitForNonExistence(timeout: 5))
        snap(199, "remaining-collection", "collections.remove.2025 Reads")
        tap("collections.done")
        snap(200, "normal-collection-list", "custom.2025 Reads")

        tap("books.newCollection")
        field.tap()
        field.typeText("2025 reads")
        XCTAssertFalse(expect("books.collectionSave").isEnabled)
        tap("collections.cancel")
        tap("collections.edit")
        tap("hide.Books")
        reach("restore.Books").tap()
        tap("collections.done")
        expect("collection.Books")
        app.terminate()
        start(clean: false)
        guard tab("Library") else { return }
        expect("library.gatsby")
        tap("books.collections")
        expect("custom.2025 Reads")
        XCTAssertFalse(element("custom.2024 Reads").exists)
    }
}
