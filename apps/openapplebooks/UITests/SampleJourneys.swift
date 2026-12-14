import XCTest

extension OpenAppleBooksUITests {
    func testSampleJacketAndPassage() {
        start(slowNetwork: true)
        guard edition() else { return }
        snap(35, "before-reading-sample", "books.sample")
        tap("books.sample")
        snap(55, "sample-jacket", "sample.jacket", delay: 0.2)
        snap(56, "jacket-tip", "reader.dismissTip")
        tap("sample.jacket")
        expect("reader.menu", timeout: 30)
        snap(57, "opening-chapter-tip", "reader.dismissTip")
        tap("reader.dismissTip")
        snap(58, "sample-get-card", "reader.get")
        checkReaderTarget("reader.get")
        let initial = expect("reader.position").label
        screenPoint(0.51, 0.50).tap()
        snap(59, "sample-quiet", "reader.peek")
        XCTAssertFalse(element("reader.get").exists)
        screenPoint(0.83, 0.47).tap()
        XCTAssertTrue(expect("reader.position").wait(for: \.label, toEqual: "2", timeout: 5))
        snap(60, "second-sample-page", delay: 1)
        tap("reader.peek")
        snap(61, "paper-preview", "reader.fold")
        screenPoint(0.16, 0.5).tap()
        XCTAssertTrue(element("reader.fold").waitForNonExistence(timeout: 4))
        XCTAssertEqual(expect("reader.position").label, "2")
        snap(62, "kept-place")
        tap("reader.position")
        tap("reader.last")
        expect("reader.return")
        let end = expect("reader.position").label
        XCTAssertNotEqual(initial, end)
        snap(63, "sample-end", "reader.get")
        let lastSamplePage = end.components(separatedBy: " ").first
        checkReaderTarget("reader.get")
        tap("reader.get")
        XCTAssertTrue(element("reader.get").waitForNonExistence(timeout: 4))
        let footer = expect("reader.position")
        let updated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", end), object: footer)
        XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 45), .completed)
        XCTAssertEqual(footer.label.components(separatedBy: " ").first, lastSamplePage)
        tap("reader.close")
        app.terminate()
        start(clean: false)
        tap("continue.pride")
        expect("reader.menu", timeout: 45)
        XCTAssertEqual(expect("reader.position").label.components(separatedBy: " ").first, lastSamplePage)
        XCTAssertFalse(element("sample.jacket").exists)
        XCTAssertFalse(element("reader.get").exists)
    }

    func testReadAndReturnToPlace() {
        start(empty: true)
        bestseller("pride")
        guard acquireText() else { return }
        snap(18, "open-classics-edition", "books.get")
        tap("books.get")
        expect("reader.menu", timeout: 45)
        snap(69, "first-chapter")
        screenPoint(0.51, 0.50).tap()
        tap("reader.peek")
        snap(70, "turning-first-page", "reader.fold")
        screenPoint(0.81, 0.50).tap()
        let footer = expect("reader.position")
        XCTAssertTrue(footer.wait(for: \.label, toEqual: "2", timeout: 5))
        tap("reader.return")
        XCTAssertTrue(footer.wait(for: \.label, toEqual: "1", timeout: 5))
        snap(71, "return-anchor", "reader.return", delay: 1)
    }
}
