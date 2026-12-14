import XCTest

extension OpenAppleBooksUITests {
    func testStillReadingInLibrary() {
        start(series: true)
        guard tab("Library") else { return }
        snap(186, "finished-sample", "library.gatsby")
        tap("more.gatsby")
        XCTAssertEqual(expect("record.finished").label, "Mark as Still Reading")
        snap(187, "still-reading-option", "record.date")
        tap("record.finished")
        snap(188, "continue-sample", "library.get.gatsby")
        app.terminate()
        start(clean: false)
        guard tab("Library") else { return }
        tap("more.gatsby")
        XCTAssertEqual(expect("record.finished").label, "Mark as Finished")
        XCTAssertFalse(element("record.date").exists)
    }

    func testRemoveSelectedFromDevice() {
        start(series: true)
        guard tab("Library") else { return }
        tap("books.options")
        tap("library.select")
        tap("library.gatsby")
        snap(211, "selection-before-delete", "library.delete")
        tap("library.delete")
        snap(212, "delete-this-device", "library.confirmDelete")
        tap("library.confirmDelete")
        XCTAssertTrue(element("library.gatsby").waitForNonExistence(timeout: 4))
        expect("library.garden")
        snap(213, "remaining-titles", "library.classics")
        XCTAssertEqual(expect("library.summary").label, "1 book, 1 series")
        app.terminate()
        start(clean: false)
        guard tab("Library") else { return }
        expect("library.garden")
        XCTAssertFalse(element("library.gatsby").exists)
        tap("library.classics")
        expect("row.pride")
    }

    func testAutomaticReadingCopyCleanup() {
        start()
        guard edition(), acquireText(), tab("Library") else { return }
        tap("books.options")
        tap("library.cleanup")
        choose("Automatically When Finished")
        tap("more.pride")
        tap("record.finished")
        XCTAssertTrue(expect("reader.notice").label.contains("Removed Reading Copy"))
        app.terminate()
        start(clean: false)
        guard edition() else { return }
        XCTAssertEqual(expect("books.get").label, "Restore")
        tap("books.editionMenu")
        expect("record.date")
    }
}
