import XCTest

extension OpenAppleBooksUITests {
    func screenPoint(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
    }

    // Position the selected row without flinging through a lazily loaded shelf.
    @discardableResult
    func position(_ id: String, near y: CGFloat = 0.18, limit: Int = 10,
                  file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let control = element(id)
        var previousY: CGFloat?
        for _ in 0..<limit {
            let located = control.exists && !control.frame.isEmpty
            let current = located ? control.frame.midY / app.frame.height : nil
            if let current, visibleCenter(control), control.isHittable,
               abs(current - y) < 0.065 || abs((previousY ?? -1) - current) < 0.008 { return control }
            previousY = current
            let distance = min(0.56, max(-0.56, (current ?? (y + 0.56)) - y))
            let from: CGFloat = distance > 0 ? 0.8 : 0.25
            screenPoint(0.53, from).press(forDuration: 0.04, thenDragTo: screenPoint(0.53, from - distance),
                                         withVelocity: .slow, thenHoldForDuration: 0.14)
        }
        XCTAssertTrue(control.exists && visibleCenter(control) && control.isHittable, "Couldn’t position \(id)", file: file, line: line)
        return control
    }

    @discardableResult
    func showPick(_ label: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let card = element("feature." + label)
        let strip = expect("home.features")
        let y = strip.frame.midY / app.frame.height
        for _ in 0..<6 {
            if card.exists && visibleCenter(card) && card.isHittable {
                return card
            }
            screenPoint(0.84, y).press(forDuration: 0.05, thenDragTo: screenPoint(0.25, y),
                                      withVelocity: .slow, thenHoldForDuration: 0.15)
        }
        XCTFail("Missing pick \(label)", file: file, line: line)
        return card
    }

    func addFirstBooks(goal: GoalState? = nil) {
        start(empty: true, goal: goal)
        XCTAssertTrue(tab("Library"))
        tap("library.starters")
        expect("library.gatsby")
        XCTAssertTrue(tab("Home"))
        expect("shelf.Current Bestsellers")
    }

    func testBestsellerShelves() {
        addFirstBooks()
        snap(5, "home-bestsellers")
        tap("shelf.Current Bestsellers")
        snap(14, "charting-books", "charts.books")
        XCTAssertEqual(expect("chart.add.frankenstein").label, "Get Frankenstein")
        tap("chart.add.frankenstein")
        XCTAssertTrue(expect("chart.add.frankenstein").wait(for: \.label, toEqual: "Read Frankenstein", timeout: 4))
        position("charts.audio", near: 0.60)
        snap(15, "charting-audio", "chart.edition.prideAudio")
        XCTAssertTrue(tab("Library"))
        expect("library.frankenstein")
    }

    func testHomeDiscovery() {
        addFirstBooks(goal: .near)
        snap(5, "bestsellers-before-listen", "current.frankenstein")
        XCTAssertTrue(tab("Audiobooks"))
        position("store.charts")
        let first = expect("action.prideAudio")
        XCTAssertEqual(first.label, "Get Pride and Prejudice")
        first.tap()
        XCTAssertTrue(first.wait(for: \.label, toEqual: "Listen Pride and Prejudice", timeout: 5))
        first.tap()
        expect("audio.toggle")
        tap("audio.minimize")
        XCTAssertTrue(tab("Home"))
        expect("continue.prideAudio")
        XCTAssertFalse(element("home.picks.0").exists)
        snap(6, "first-listen", "audio.mini")
        tap("current.frankenstein")
        tap("books.want")
        tap("reader.notice")
        choose("Close")
        snap(7, "top-picks", "home.picks.0")
        showPick("New This Month")
        snap(8, "month-and-staff")
        showPick("The Classics Club")
        snap(9, "club")
        tap("audio.mini")
        tap("audio.more")
        guard choose("Close Audiobook") else { return }
        XCTAssertTrue(element("audio.mini").waitForNonExistence(timeout: 5))
        position("shelf.The Free Audio Collection", near: 0.13)
        expect("shelf.Start Reading for Free")
        snap(10, "audio-and-free")
        position("shelf.Free in Mysteries & Thrillers", near: 0.13)
        expect("shelf.Readers’ Favorites")
        snap(11, "genres")
        position("books.dailyGoal", near: 0.55)
        capture("books-012-reading-goal")
        tap("home.terms")
        expect("Standard Ebooks")
        choose("Close")
        // Keep the same reader and library while the last seven seconds accrue.
        XCTAssertTrue(tab("Library"))
        reach("library.gatsby").tap()
        let heading = expect("reader.title", timeout: 35)
        XCTAssertTrue(heading.wait(for: \.label, toEqual: "✓ Today’s reading goal achieved", timeout: 14))
        tap("reader.close")
        XCTAssertTrue(tab("Home"))
        position("books.dailyGoal", near: 0.55)
        snap(13, "home-goal-earned", "books.adjustGoal")
        tap("home.allGoals")
        expect("books.streak")
    }
}
