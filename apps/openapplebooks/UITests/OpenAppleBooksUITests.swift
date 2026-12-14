import XCTest

@MainActor
final class OpenAppleBooksUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
    }

    enum GoalState: String { case near = "-NearGoal", completed = "-CompletedGoal" }

    func start(clean: Bool = true, welcome: Bool = false, empty: Bool = false, goal: GoalState? = nil,
               slowNetwork: Bool = false, series: Bool = false, emptyLists: Bool = false,
               localRecording: Bool = false) {
        app.launchArguments = ["-BooksUITest", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        if clean { app.launchArguments.append("-FreshLibrary") }
        if slowNetwork { app.launchArguments.append("-SlowBookNetwork") }
        if series { app.launchArguments.append("-SeriesShelf") }
        if emptyLists { app.launchArguments.append("-UnfiledSeries") }
        if !welcome { app.launchArguments.append("-SkipWelcome") }
        if empty { app.launchArguments.append("-EmptyLibrary") }
        if localRecording { app.launchArguments.append("-LocalRecording") }
        if let goal { app.launchArguments.append(goal.rawValue) }
        app.launch()
    }

    func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    // XCTest can fail a test while querying isHittable on an offscreen carousel item.
    // Confirm that it has a usable center in the viewport before asking UIKit to hit-test.
    func visibleCenter(_ control: XCUIElement) -> Bool {
        let frame = control.frame
        guard !frame.isEmpty, !frame.isNull, !frame.isInfinite else { return false }
        return app.frame.contains(CGPoint(x: frame.midX, y: frame.midY))
    }

    @discardableResult
    func tap(_ id: String, timeout: TimeInterval = 8, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        let target = element(id)
        guard target.exists || target.waitForExistence(timeout: timeout) else {
            XCTFail("Missing control \(id)", file: file, line: line)
            return false
        }
        if !visibleCenter(target) || !target.isHittable {
            if target.frame.midY < app.frame.minY { app.swipeDown() }
            else if target.frame.midY > app.frame.maxY { app.swipeUp() }
            else if !target.wait(for: \.isHittable, toEqual: true, timeout: 1) {
                if target.frame.midY < app.frame.midY { app.swipeDown(velocity: .slow) }
                else { app.swipeUp(velocity: .slow) }
            }
        }
        guard visibleCenter(target), target.isHittable else {
            XCTFail("Control is off screen \(id)", file: file, line: line)
            return false
        }
        target.tap()
        return true
    }

    func enableSwitch(_ id: String, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        let toggle = app.switches[id].firstMatch
        for _ in 0..<3 {
            if (toggle.exists || toggle.waitForExistence(timeout: 2)) && toggle.isHittable {
                if (toggle.value as? String) != "1" {
                    toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
                }
                if (toggle.value as? String) == "1" { return true }
                XCTFail("Did not enable \(id)", file: file, line: line)
                return false
            }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.82)).press(forDuration: 0.08,
                thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.48)))
        }
        XCTFail("Missing switch \(id)", file: file, line: line)
        return false
    }

    func tab(_ name: String) -> Bool {
        let tab = app.tabBars.buttons[name].firstMatch
        if tab.exists || tab.waitForExistence(timeout: 4), tab.isHittable { tab.tap(); return true }
        let button = app.buttons[name].firstMatch
        if button.exists || button.waitForExistence(timeout: 2), button.isHittable { button.tap(); return true }
        XCTFail("Missing tab \(name)")
        return false
    }

    func checkReaderTarget(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = expect(id, file: file, line: line)
        XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 4), id, file: file, line: line)
        XCTAssertGreaterThanOrEqual(button.frame.width, 44, id, file: file, line: line)
        XCTAssertGreaterThanOrEqual(button.frame.height, 44, id, file: file, line: line)
    }

    func capture(_ name: String, settle: TimeInterval = 0.55) {
        // Settle sheets and cover art after an existence check.
        RunLoop.current.run(until: Date().addingTimeInterval(settle))
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = "\(name)--at-\(Int64(Date().timeIntervalSince1970 * 1000))"
        image.lifetime = .keepAlways
        add(image)
    }


    @discardableResult
    func expect(_ id: String, timeout: TimeInterval = 6, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let result = element(id)
        XCTAssertTrue(result.exists || result.waitForExistence(timeout: timeout), "Missing \(id)", file: file, line: line)
        return result
    }

    @discardableResult
    func reach(_ id: String, limit: Int = 7, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let control = element(id)
        for _ in 0..<limit {
            if control.exists, visibleCenter(control), control.isHittable { return control }
            if control.exists && control.frame.midY < app.frame.midY { app.swipeDown(velocity: .slow) }
            else { app.swipeUp(velocity: .slow) }
        }
        XCTAssertTrue(control.exists && visibleCenter(control) && control.isHittable, "Couldn’t reach \(id)", file: file, line: line)
        return control
    }

    func snap(_ number: Int, _ step: String, _ id: String? = nil, delay: TimeInterval = 0.45,
              file: StaticString = #filePath, line: UInt = #line) {
        if let id { expect(id, file: file, line: line) }
        capture(String(format: "books-%03d-", number) + step, settle: delay)
    }

    func bookBack() {
        let button = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(button.exists || button.waitForExistence(timeout: 4))
        button.tap()
    }

    func testCheckpoints() {
        start(welcome: true)
        XCTContext.runActivity(named: "Onboarding and Home") { _ in
            guard element("welcome.start").waitForExistence(timeout: 10) else { XCTFail("Welcome missing"); return }
            capture("books-001-welcome")
            guard tap("welcome.start") else { return }
            capture("books-002-notifications")
            guard tap("welcome.skip") else { return }
            XCTAssertTrue(element("continue.prideAudio").waitForExistence(timeout: 5))
            capture("books-007-home")
        }

        XCTContext.runActivity(named: "Audio playback and chapters") { _ in
            guard tap("continue.prideAudio") else { return }
            guard element("audio.toggle").waitForExistence(timeout: 6) else { XCTFail("Player did not load"); return }
            capture("books-133-player")
            guard tap("audio.toggle") else { return }
            capture("books-134-playing")
            XCTAssertEqual(element("audio.toggle").label, "Pause")
            guard tap("audio.forward"), tap("audio.toggle") else { return }
            capture("books-136-seek")
            guard tap("audio.tracks") else { return }
            capture("books-144-tracks")
            guard tap("audio.track.5") else { return }
            XCTAssertTrue(app.staticTexts["Track 5"].waitForExistence(timeout: 5))
            capture("books-143-track-five")
            guard tap("audio.minimize") else { return }
            XCTAssertTrue(element("audio.mini").waitForExistence(timeout: 4))
            capture("books-006-mini")
        }

        start()
        XCTContext.runActivity(named: "Library and Collections") { _ in
            guard tab("Library") else { return }
            capture("books-186-library")
            guard tap("books.collections") else { return }
            capture("books-189-collections")
            guard tap("books.newCollection") else { return }
            let name = element("books.collectionName")
            guard name.waitForExistence(timeout: 3) else { XCTFail("No collection name field"); return }
            name.tap()
            name.typeText("2026 Reads")
            capture("books-194-create")
            guard tap("books.collectionSave") else { return }
            XCTAssertTrue(element("custom.2026 Reads").waitForExistence(timeout: 4))
            capture("books-195-created")
        }

        start()
        XCTContext.runActivity(named: "Store, publisher and sample") { _ in
            guard tab("Book Store") else { return }
            capture("books-219-store")
            guard tap("feature.pride") else { return }
            XCTAssertTrue(element("books.sample").waitForExistence(timeout: 5))
            capture("books-035-detail")
            position("books.publisher", near: 0.37)
            guard tap("books.publisher") else { return }
            capture("books-146-publisher")
            let close = app.buttons["Close"].firstMatch
            if close.exists { close.tap() } else { app.swipeDown() }
            reach("books.sample").tap()
            guard tap("sample.jacket"), tap("reader.dismissTip", timeout: 30) else { return }
            guard element("reader.menu").waitForExistence(timeout: 30) else { XCTFail("Sample did not load"); return }
            capture("books-058-sample")
            guard tap("reader.get"), tap("reader.close") else { return }
            XCTAssertEqual(expect("books.get").label, "Read")
            position("books.publisher", near: 0.80)
            capture("books-068-acquired")
        }

        XCTContext.runActivity(named: "Full reader, contents, theme and bookmark") { _ in
            guard tap("books.get"), element("reader.menu").waitForExistence(timeout: 45) else { XCTFail("Book did not load"); return }
            capture("books-069-reader")
            guard tap("reader.menu") else { return }
            capture("books-075-menu")
            guard tap("reader.contents") else { return }
            capture("books-076-contents")
            guard tap("contents.chapter.1") else { return }
            XCTAssertTrue(element("reader.menu").waitForExistence(timeout: 4))
            guard tap("reader.menu"), tap("reader.bookmark"), tap("reader.menu") else { return }
            capture("books-130-bookmark")
            guard tap("reader.themes") else { return }
            capture("books-084-themes")
            guard tap("theme.Paper") else { return }
            capture("books-100-paper")
            guard tap("theme.customize") else { return }
            capture("books-102-customize")
            guard tap("theme.apply"), tap("theme.close"), tap("reader.menu"), tap("reader.search") else { return }
            capture("books-080-search-book")
            let field = app.searchFields.firstMatch
            guard field.waitForExistence(timeout: 4) else { XCTFail("No in-book search field"); return }
            field.tap()
            field.typeText("Pride")
            XCTAssertTrue(element("reader.firstResult").waitForExistence(timeout: 8))
            capture("books-081-book-results")
        }

        start(clean: false)
        XCTContext.runActivity(named: "Persistence, audiobook store and search") { _ in
            XCTAssertTrue(element("continue.pride").waitForExistence(timeout: 5), "A reopened book should be first on Home")
            guard tab("Audiobooks") else { return }
            capture("books-236-audiobooks")
            guard tab("Search") else { return }
            capture("books-245-search")
            let field = app.searchFields.firstMatch
            guard field.waitForExistence(timeout: 4) else { XCTFail("No catalog search field"); return }
            field.tap()
            field.typeText("Pride")
            XCTAssertTrue(element("row.pride").waitForExistence(timeout: 5))
            capture("books-247-suggestions")
            field.typeText("\n")
            capture("books-248-results")
        }

        start(clean: false)
        XCTContext.runActivity(named: "Profile") { _ in
            guard tap("books.account") else { return }
            capture("books-250-account")
            guard tap("Notifications") else { return }
            capture("books-254-alerts")
        }
    }

    @discardableResult
    func choose(_ label: String, timeout: TimeInterval = 4, file: StaticString = #filePath, line: UInt = #line) -> Bool {
        let candidates = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label))
        guard candidates.firstMatch.exists || candidates.firstMatch.waitForExistence(timeout: timeout) else {
            XCTFail("Missing choice \(label)", file: file, line: line)
            return false
        }
        // Native menus expose their actions before the presentation animation ends.
        // During that interval a previous menu can still have an offscreen match.
        let deadline = Date(timeIntervalSinceNow: timeout)
        repeat {
            if let item = candidates.allElementsBoundByIndex.first(where: { visibleCenter($0) && $0.isHittable }) {
                item.tap()
                return true
            }
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.15))
        } while Date() < deadline
        XCTFail("No visible choice \(label)", file: file, line: line)
        return false
    }

    @discardableResult
    func edition() -> Bool {
        guard tab("Book Store") else { return false }
        let featured = element("feature.pride")
        if !featured.waitForExistence(timeout: 3) {
            // On a fresh install the tab bar can accept the first event during
            // its entrance while Home remains selected. Confirm that state
            // before touching the tab again, so a loaded store is never reset.
            let home = app.tabBars.buttons["Home"].firstMatch
            let store = app.tabBars.buttons["Book Store"].firstMatch
            if home.exists && home.isSelected && store.exists && !store.isSelected && store.isHittable {
                store.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
        }
        return tap("feature.pride")
    }

    @discardableResult
    func acquireText() -> Bool {
        guard tap("books.get") else { return false }
        // Wait for the detent to settle. The moving sheet already exposes its button,
        // but a tap at that early position can land on the dimmed backdrop.
        let confirmation = expect("acquire.confirm")
        XCTAssertTrue(confirmation.wait(for: \.isHittable, toEqual: true, timeout: 4))
        let deadline = Date(timeIntervalSinceNow: 4)
        var frame = confirmation.frame
        repeat {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.25))
            let next = confirmation.frame
            if next == frame && !frame.isEmpty && visibleCenter(confirmation) { break }
            frame = next
        } while Date() < deadline
        guard tap("acquire.confirm"), tap("acquire.done", timeout: 25) else { return false }
        let action = element("books.get")
        let ready = action.wait(for: \.label, toEqual: "Read", timeout: 30)
        XCTAssertTrue(ready)
        return ready
    }

    @discardableResult
    func reading() -> Bool {
        guard edition(), acquireText(), tap("books.get") else { return false }
        if !element("reader.menu").waitForExistence(timeout: 45) {
            XCTFail("No reader menu after local acquisition")
            return false
        }
        return true
    }

    // This independent traversal isolates less common branches and menu states from the baseline trace.
    func testSupplementaryCheckpoints() {
        start()
        XCTContext.runActivity(named: "Edition information") { _ in
            guard edition() else { return }
            snap(35, "before-information", "books.editionInfo")
            guard tap("books.editionInfo") else { return }
            capture("books-053-information")
            XCTAssertEqual(expect("books.informationCover").label, "Jane Austen’s portrait on a peach background")
            guard tap("books.editionAccessibility") else { return }
            capture("books-054-accessibility")
        }
    }

    func testAuthor() {
        start()
        XCTContext.runActivity(named: "Works by the same author") { _ in
            bestseller("pride")
            snap(17, "before-author", "books.author")
            guard tap("books.author") else { return }
            capture("books-034-author")
        }
    }

    func testSeriesFilterAndSort() {
        start(slowNetwork: true)
        bestseller("pride")
        snap(17, "before-series", "books.series")
        tap("books.series")
        capture("books-025-series")
        position("row.pride", near: 0.26)
        capture("books-026-series-books")
        tap("filter.Audiobooks")
        app.swipeDown()
        XCTAssertTrue(expect("filter.Audiobooks").isSelected)
        capture("books-027-audio-series")
        app.swipeUp()
        expect("row.magi")
        capture("books-028-audio-list")
        app.swipeDown()
        tap("filter.Books")
        snap(29, "series-options", "row.pride")
        tap("series.options")
        capture("books-030-series-menu")
        choose("In Library")
        expect("row.gatsby")
        XCTAssertFalse(element("row.pride").exists)
        snap(31, "acquired-editions")
        tap("series.options")
        choose("All in Series")
        expect("row.pride")
        tap("series.options")
        snap(30, "before-title-sort")
        choose("Title")
        snap(32, "reordering-titles", "series.sorting", delay: 0.1)
        let first = expect("row.dracula")
        let second = expect("row.frankenstein")
        XCTAssertLessThan(first.frame.minY, second.frame.minY)
        capture("books-033-sorted")
    }

    func testReviews() {
        start()
        XCTContext.runActivity(named: "Ratings and private review history") { _ in
            guard tab("Search") else { return }
            let search = app.searchFields.firstMatch
            XCTAssertTrue(search.waitForExistence(timeout: 6))
            search.tap()
            search.typeText("Pride\n")
            expect("filter.Series")
            guard tap("row.pride") else { return }
            position("books.publisher", near: 0.82)
            snap(35, "before-reviews", "books.sample")
            guard acquireText() else { return }
            position("books.reviews", near: 0.54).tap()
            capture("books-037-rating")
            guard tap("reviews.write") else { return }
            capture("books-041-review")
            guard tap("review.star.5") else { return }
            capture("books-042-five-stars")
            guard tap("review.title") else { return }
            element("review.title").typeText("A good read")
            guard tap("review.body") else { return }
            element("review.body").typeText("Well written")
            capture("books-043-draft")
            guard tap("review.save") else { return }
            capture("books-047-reviewed")
            guard tap("reviews.write") else { return }
            capture("books-044-edit")
            guard tap("review.star.4") else { return }
            capture("books-049-four-stars")
            guard tap("review.save") else { return }
            capture("books-050-rating-updated")
            guard tap("reviews.sort") else { return }
            capture("books-039-review-menu")
            guard choose("Most Favorable") else { return }
            capture("books-040-review-order")
            guard tap("reviews.write") else { return }
            snap(44, "before-removal", "review.remove")
            guard tap("review.remove") else { return }
            capture("books-051-delete-review")
            let confirm = element("review.delete")
            if confirm.exists { confirm.tap() }
            else { choose("Remove Rating & Review") }
            expect("reviews.write")
            XCTAssertTrue(app.staticTexts["Tap to rate."].waitForExistence(timeout: 4))
            XCTAssertFalse(app.staticTexts["A good read"].exists)
            bookBack()
            position("books.publisher", near: 0.80)
            XCTAssertEqual(expect("books.get").label, "Read")
            snap(52, "rating-removed", "books.author")
            app.terminate()
            start(clean: false)
            XCTAssertTrue(edition())
            XCTAssertEqual(expect("books.get").label, "Read")
            position("books.reviews", near: 0.54).tap()
            expect("reviews.write")
            XCTAssertFalse(app.staticTexts["A good read"].exists)
        }
    }

    func testReadingLists() throws {
        start()
        XCTAssertTrue(edition())
        tap("books.want")
        XCTAssertEqual(expect("books.want").label, "Want to Read")
        snap(35, "before-reading-list", "books.want")
        tap("books.want")
        expect("reader.notice")
        capture("books-148-added", settle: 0.2)
        XCTAssertTrue(element("reader.notice").label.contains("Want to Read"))
        tap("reader.notice")
        XCTAssertEqual(expect("books.want").label, "Remove from Want to Read")
        capture("books-149-wanted")
        XCTAssertTrue(acquireText())
        XCTAssertEqual(expect("books.want").label, "Remove from Want to Read")
        tap("books.editionMenu")
        expect("record.finished")
        capture("books-150-actions")
        tap("record.finished")
        XCTAssertEqual(expect("books.want").label, "Want to Read")
        capture("books-151-finished")
        tap("books.editionMenu")
        expect("record.date")
        capture("books-152-finished-actions")
        tap("record.moreLike")
        snap(153, "suggest-more", "reader.notice", delay: 0.2)
        XCTAssertTrue(element("reader.notice").label.contains("Suggest More"))
        XCTAssertTrue(element("reader.notice").waitForNonExistence(timeout: 5))
        snap(154, "suggestion-applied", "books.editionMenu")

        tap("books.editionMenu")
        XCTAssertEqual(expect("record.moreLike").label, "Undo Suggest More")
        tap("record.date")
        expect("finished.save")
        capture("books-155-finished-date")
        let calendar = Calendar.current
        let today = Date()
        let part: Calendar.Component = calendar.component(.day, from: today) == 1 ? .year : .day
        let earlier = try XCTUnwrap(calendar.date(byAdding: part, value: -1, to: today))
        let newValue = earlier.formatted(date: .long, time: .omitted)
        let wheels = app.pickerWheels
        XCTAssertEqual(wheels.count, 3)
        wheels.element(boundBy: part == .year ? 2 : 1)
            .adjust(toPickerWheelValue: String(calendar.component(part, from: earlier)))
        XCTAssertEqual(expect("finished.save").value as? String, newValue)
        snap(156, "earlier-finish", "finished.save")
        tap("finished.save")
        expect("books.editionMenu")
        capture("books-157-date-saved")
        app.terminate()
        start(clean: false)
        XCTAssertTrue(edition())
        tap("books.editionMenu")
        XCTAssertEqual(expect("record.moreLike").label, "Undo Suggest More")
        tap("record.date")
        XCTAssertEqual(expect("finished.save").value as? String, newValue)
        snap(155, "date-restored", "finished.precision")
        tap("finished.precision")
        expect("Year Only")
        capture("books-158-precision")
        XCTAssertTrue(choose("Year Only"))
        expect("finished.save")
        capture("books-159-year")
        let year = String(calendar.component(.year, from: earlier))
        XCTAssertEqual(element("finished.save").value as? String, year)
        tap("finished.save")
        app.terminate()
        start(clean: false)
        XCTAssertTrue(edition())
        tap("books.editionMenu")
        tap("record.date")
        XCTAssertEqual(expect("finished.precision").value as? String, "Year Only")
        XCTAssertEqual(expect("finished.save").value as? String, year)
    }

    func testRecommendationChanges() {
        start()
        XCTAssertTrue(edition())
        tap("books.editionMenu")
        tap("record.lessLike")
        XCTAssertTrue(expect("reader.notice").label.contains("Suggest Less"))
        tap("reader.notice")
        app.terminate()
        start(clean: false)
        XCTAssertTrue(edition())
        tap("books.editionMenu")
        XCTAssertEqual(expect("record.lessLike").label, "Undo Suggest Less")
        XCTAssertEqual(expect("record.moreLike").label, "Suggest More")
        tap("record.lessLike")
        XCTAssertEqual(expect("reader.notice").label, "Preference removed")
        tap("reader.notice")
        tap("books.editionMenu")
        XCTAssertEqual(expect("record.lessLike").label, "Suggest Less")
    }

    func openSampleTheme() -> Bool {
        guard edition(), tap("books.sample"), tap("sample.jacket"),
              tap("reader.dismissTip", timeout: 30), tap("reader.menu"), tap("reader.themes") else { return false }
        return true
    }

    func waitForLayout(file: StaticString = #filePath, line: UInt = #line) {
        let button = expect("theme.customize", file: file, line: line)
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == 'Ready'"), object: button)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 45), .completed,
                       "The reader should finish repaginating.", file: file, line: line)
    }

    func testReadingAppearance() {
        start()
        guard edition(), tap("books.sample"), tap("sample.jacket"),
              tap("reader.dismissTip", timeout: 30), tap("reader.menu") else { return }
        snap(75, "before-text-settings", "reader.themes")
        tap("reader.themes")
        snap(84, "before-text-size", "theme.larger")
        let before = expect("theme.larger").value as? String
        tap("theme.larger")
        waitForLayout()
        XCTAssertNotEqual(expect("theme.larger").value as? String, before)
        capture("books-085-larger")
        tap("theme.turn")
        capture("books-086-turn-menu")
        guard choose("Scroll") else { return }
        capture("books-087-scroll-enabled")
        XCTAssertEqual(expect("theme.turn").value as? String, "Scroll")
        tap("theme.close")

        // Change from the sample to the full text with Scroll still selected.
        // The old pages stay on screen until the full book is laid out.
        let get = expect("reader.get")
        XCTAssertTrue(get.wait(for: \.isHittable, toEqual: true, timeout: 5))
        let page = expect("reader.position")
        let samplePosition = page.label
        get.tap()
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", samplePosition),
                                                object: page)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 45), .completed)
        func count(_ position: String) -> Int {
            position.split(separator: " ").last.flatMap { Int($0.filter(\.isNumber)) } ?? 0
        }
        XCTAssertGreaterThan(count(samplePosition), 0)
        XCTAssertGreaterThan(count(page.label), count(samplePosition))
        XCTAssertFalse(get.exists)
        tap("reader.title")
        XCTAssertTrue(expect("reader.title").label.contains("left in chapter"))
        screenPoint(0.42, 0.68).press(forDuration: 0.08, thenDragTo: screenPoint(0.42, 0.44),
                                      withVelocity: .slow, thenHoldForDuration: 0.15)
        capture("books-088-scroll-page")
        screenPoint(0.42, 0.42).press(forDuration: 0.08, thenDragTo: screenPoint(0.42, 0.75),
                                      withVelocity: .slow, thenHoldForDuration: 0.15)
        tap("reader.menu")
        let rail = expect("reader.rail")
        capture("books-089-scroll-menu")
        let initial = expect("reader.position").label
        rail.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.34)).tap()
        snap(90, "scrub-preview", "reader.railPreview")
        XCTAssertEqual(expect("reader.position").label, initial)
        tap("reader.railPreview")
        snap(91, "scrubbed-page", "reader.return")
        XCTAssertNotEqual(expect("reader.position").label, initial)
        XCTAssertFalse(element("reader.railPreview").exists)
        tap("reader.return")
        XCTAssertEqual(expect("reader.position").label, initial)
    }

    func testNightReading() {
        start()
        guard openSampleTheme() else { return }
        snap(84, "before-night-reading", "theme.mode")
        tap("theme.mode")
        capture("books-092-appearance")
        guard choose("Dark") else { return }
        capture("books-093-dark-themes")
        XCTAssertEqual(expect("theme.mode").value as? String, "Dark")
        tap("theme.close")
        capture("books-094-dark-reading")
        screenPoint(0.5, 0.46).tap()
        tap("reader.peek")
        snap(95, "dark-turn", "reader.fold")
        screenPoint(0.81, 0.50).tap()
        XCTAssertTrue(expect("reader.position").wait(for: \.label, toEqual: "2", timeout: 5))
        snap(96, "dark-second-page", delay: 1)
        screenPoint(0.5, 0.46).tap()
        tap("reader.menu")
        capture("books-097-dark-menu")
        tap("reader.themes")
        tap("theme.mode")
        choose("Light")
        XCTAssertEqual(expect("theme.mode").value as? String, "Light")
    }

    func testReadingLightAndPaper() {
        start()
        guard openSampleTheme() else { return }
        snap(84, "before-page-light", "theme.brightness")
        let brightness = expect("theme.brightness")
        brightness.adjust(toNormalizedSliderPosition: 0.25)
        capture("books-098-low-light")
        let low = brightness.value as? String
        brightness.adjust(toNormalizedSliderPosition: 0.51)
        capture("books-099-bright")
        XCTAssertNotEqual(brightness.value as? String, low)
        brightness.adjust(toNormalizedSliderPosition: 1)
        snap(84, "before-paper", "theme.Original")
        tap("theme.larger")
        tap("theme.larger")
        tap("theme.larger")
        tap("theme.Paper")
        waitForLayout()
        XCTAssertTrue(expect("theme.Paper").isSelected)
        snap(100, "paper-selected")
        tap("theme.close")
        tap("reader.title")
        snap(101, "reading-on-paper", "reader.menu")
    }

    func testLineGuide() {
        start()
        XCTContext.runActivity(named: "Reader orientation, line guide and bookmarks") { _ in
            guard reading(), tap("reader.title") else { return }
            let title = expect("reader.title")
            let heading = title.label
            tap("reader.menu")
            snap(75, "before-orientation-lock", "reader.rotation")
            tap("reader.rotation")
            capture("books-119-portrait")
            XCTAssertTrue(title.wait(for: \.label, toEqual: heading, timeout: 5))
            capture("books-120-portrait-rest")
            guard tap("reader.menu") else { return }
            XCTAssertTrue(expect("reader.rotation").isSelected)
            capture("books-121-locked-menu")
            tap("reader.rotation")
            XCTAssertTrue(title.wait(for: \.label, toEqual: heading, timeout: 5))
            tap("reader.menu")
            XCTAssertFalse(expect("reader.rotation").isSelected)
            snap(75, "before-line-guide", "reader.guide")
            guard tap("reader.guide") else { return }
            capture("books-122-guide-tip")
            guard tap("reader.guideHelp") else { return }
            snap(123, "guide-confirmed", "reader.dimming", delay: 0.08)
            XCTAssertTrue(title.wait(for: \.label, toEqual: heading, timeout: 5))
            capture("books-124-guide")
            let band = expect("reader.line")
            let originalY = band.frame.midY
            let origin = band.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            origin.press(forDuration: 0.12, thenDragTo: origin.withOffset(CGVector(dx: 0, dy: 35)),
                        withVelocity: .slow, thenHoldForDuration: 0.1)
            XCTAssertGreaterThan(band.frame.midY, originalY + 15)
            snap(125, "guide-moved")
            guard tap("reader.dimming") else { return }
            capture("books-126-dimming")
            guard choose("Low") else { return }
            capture("books-127-low-dimming")
            guard tap("reader.dimming"), choose("Turn Off Line Guide") else { return }
            capture("books-128-guide-off")
            tap("reader.menu")
            snap(75, "before-bookmark", "reader.bookmark")
            tap("reader.bookmark")
            capture("books-129-bookmarked")
            tap("reader.menu")
            XCTAssertEqual(expect("reader.bookmark").label, "Remove Bookmark")
            snap(130, "one-bookmark", "reader.notes")
            tap("reader.notes")
            expect("contents.bookmark.0")
            tap("contents.close")
            tap("reader.close")
            app.terminate()
            start(clean: false)
            tap("continue.pride")
            tap("reader.menu", timeout: 45)
            XCTAssertEqual(expect("reader.bookmark").label, "Remove Bookmark")
            tap("reader.bookmark")
            tap("reader.menu")
            XCTAssertEqual(expect("reader.bookmark").label, "Add Bookmark")
            XCTAssertFalse(element("reader.notes").exists)
        }
    }

    func testTextCustomization() throws {
        start()
        guard openSampleTheme() else { return }
        snap(84, "before-font-changes", "theme.customize")
        tap("theme.customize")
        snap(102, "theme-editor", "theme.font")
        tap("theme.font")
        XCTAssertTrue(expect("theme.font.Original").isSelected)
        snap(103, "inline-typefaces")
        reach("theme.font.Georgia").tap()
        XCTAssertTrue(expect("theme.font.Georgia").isSelected)
        snap(104, "georgia-selected")
        reach("theme.font").tap()
        XCTAssertEqual(expect("theme.font").value as? String, "Georgia")
        guard enableSwitch("theme.bold") else { return }
        capture("books-105-bold")
        guard enableSwitch("theme.advanced") else { return }
        capture("books-106-layout")

        scrollTheme()
        capture("books-107-spacing")
        adjustLayout("line", to: 0.29)
        snap(108, "increased-leading", "theme.line.value")
        // The first drag can land near 40% on an iOS 26 compact track.
        // Start beyond the thumb and verify the preview increased its leading.
        let firstLineHeight = try XCTUnwrap(Double(expect("theme.line.value").label))
        adjustLayout("line", to: 0.72)
        let savedLineHeight = expect("theme.line.value").label
        XCTAssertGreaterThan(try XCTUnwrap(Double(savedLineHeight)), firstLineHeight)
        adjustLayout("character", to: 0.36)
        adjustLayout("word", to: 0.27)
        snap(109, "open-spacing", "theme.word.value")
        // The neutral inset is already at 30% of the track. A direct 6% change
        // can finish inside the iOS 26 thumb. Narrow, then widen the live preview.
        adjustLayout("margins", to: 0.04)
        adjustLayout("margins", to: 0.36)
        let savedInset = expect("theme.margins.value").label
        guard let points = savedInset.split(separator: " ").first.flatMap({ Int($0) }) else {
            XCTFail("Couldn’t read the margin value")
            return
        }
        XCTAssertGreaterThan(points, 0)
        snap(110, "custom-margins", "theme.margins.value")
        scrollTheme()
        XCTAssertEqual(expect("theme.justify").value as? String, "0")
        snap(111, "natural-alignment")
        guard enableSwitch("theme.justify") else { return }
        capture("books-112-justified")
        let passage = expect("theme.preview")
        passage.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
            .press(forDuration: 0.1, thenDragTo: passage.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)),
                   withVelocity: .slow, thenHoldForDuration: 0.15)
        snap(113, "layout-preview", "theme.reset")
        tap("theme.apply")
        waitForLayout()
        XCTAssertEqual(expect("theme.Original").value as? String, "Customized")
        snap(114, "customized-swatch")
        tap("theme.close")
        tap("reader.title")
        snap(115, "customized-chapter", "reader.menu")

        tap("reader.close")
        app.terminate()
        start(clean: false)
        tap("continue.pride")
        tap("reader.menu", timeout: 30)
        tap("reader.themes")
        XCTAssertEqual(expect("theme.Original").value as? String, "Customized")
        tap("theme.customize")
        XCTAssertEqual(expect("theme.font").value as? String, "Georgia")
        XCTAssertEqual(expect("theme.bold").value as? String, "1")
        scrollTheme()
        XCTAssertEqual(expect("theme.line.value").label, savedLineHeight)
        scrollTheme()
        XCTAssertEqual(expect("theme.justify").value as? String, "1")
        XCTAssertEqual(expect("theme.margins.value").label, savedInset)
        snap(113, "before-reset", "theme.reset")
        tap("theme.reset")
        capture("books-116-reset")
        guard choose("Reset"), tap("theme.apply") else { return }
        waitForLayout()
        XCTAssertEqual(expect("theme.Original").value as? String, "Default")
        capture("books-117-reset-themes")
        tap("theme.close")
        screenPoint(0.5, 0.48).tap()
        XCTAssertTrue(element("reader.menu").waitForNonExistence(timeout: 5))
        capture("books-118-reset-reading")
    }

    private func scrollTheme() {
        screenPoint(0.08, 0.83).press(forDuration: 0.07, thenDragTo: screenPoint(0.08, 0.57),
                                     withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    private func adjustLayout(_ id: String, to value: CGFloat,
                              file: StaticString = #filePath, line: UInt = #line) {
        let slider = element("theme." + id)
        for _ in 0..<3 {
            if slider.exists && visibleCenter(slider) && slider.isHittable { break }
            scrollTheme()
        }
        XCTAssertTrue(slider.exists && slider.isHittable, "Missing \(id) adjustment", file: file, line: line)
        let readout = expect("theme." + id + ".value", file: file, line: line)
        let previous = readout.label
        slider.adjust(toNormalizedSliderPosition: value)
        let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", previous),
                                                object: readout)
        XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 4), .completed,
                       "The \(id) readout stayed at \(previous)", file: file, line: line)
        XCTAssertNotEqual(readout.label, previous, file: file, line: line)
    }

    func testAudioSleepTimer() {
        start()
        XCTContext.runActivity(named: "Audio speed and timer") { _ in
            guard tap("continue.prideAudio"), tap("audio.toggle") else { return }
            snap(134, "before-speed", "audio.toggle")
            XCTAssertEqual(element("audio.toggle").label, "Pause")
            guard tap("audio.speed") else { return }
            capture("books-137-speed")
            let speed = app.pickerWheels.firstMatch
            guard speed.waitForExistence(timeout: 4) else { XCTFail("Missing speed wheel"); return }
            speed.adjust(toPickerWheelValue: "1.5×")
            capture("books-138-speed-changed")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.22)).tap()
            XCTAssertEqual(expect("audio.speed").value as? String, "1.5 times")
            XCTAssertEqual(expect("audio.toggle").label, "Pause")
            capture("books-139-fast-playback")
            guard tap("audio.sleep") else { return }
            capture("books-140-timer")
            guard tap("audio.sleepCustom") else { return }
            capture("books-141-custom-timer")
            let wheels = app.pickerWheels
            guard wheels.count == 2 else { XCTFail("Expected hour and minute wheels"); return }
            wheels.element(boundBy: 0).adjust(toPickerWheelValue: "1 hr")
            wheels.element(boundBy: 1).adjust(toPickerWheelValue: "30 min")
            capture("books-142-timer-set")
            guard tap("audio.sleepDone") else { return }
            XCTAssertTrue((expect("audio.sleep").value as? String)?.hasPrefix("Stops at ") == true)
            tap("audio.tracks")
            snap(144, "while-timed", "audio.track.5")
            tap("audio.track.5")
            XCTAssertTrue(app.staticTexts["Track 5"].waitForExistence(timeout: 6))
            XCTAssertEqual(expect("audio.toggle").label, "Pause")
            XCTAssertTrue((expect("audio.sleep").value as? String)?.hasPrefix("Stops at ") == true)
            snap(143, "counting-down", "audio.sleep")
            tap("audio.toggle")
            tap("audio.forward")
            let saved = expect("audio.position").value as? String
            app.terminate()
            start(clean: false)
            tap("continue.prideAudio")
            XCTAssertTrue(app.staticTexts["Track 5"].waitForExistence(timeout: 6))
            XCTAssertEqual(expect("audio.speed").value as? String, "1.5 times")
            XCTAssertEqual(expect("audio.sleep").value as? String, "Off")
            XCTAssertEqual(expect("audio.position").value as? String, saved)
            capture("audio-restored-chapter")
        }
    }

    func testSelectBooks() {
        start(series: true)
        guard tab("Library") else { return }
        snap(186, "before-library-selection", "library.gatsby")
        tap("books.options")
        capture("books-209-library-menu")
        tap("library.select")
        XCTAssertFalse(expect("library.add").isEnabled)
        capture("books-210-select")
        tap("library.gatsby")
        XCTAssertTrue(expect("library.gatsby").isSelected)
        XCTAssertFalse(expect("library.garden").isSelected)
        capture("books-211-selected")
        tap("library.add")
        expect("choose.2024 Reads")
        capture("books-214-choose-collection")
        tap("choose.2024 Reads")
        snap(215, "added-to-collection", "reader.notice", delay: 0.2)
        XCTAssertTrue(expect("reader.notice").label.contains("2024 Reads"))
        expect("library.gatsby")
        app.terminate()
        start(clean: false)
        guard tab("Library") else { return }
        tap("books.collections")
        tap("custom.2024 Reads")
        expect("row.gatsby")
        expect("row.garden")
    }

    func testLibrarySort() {
        start(series: true)
        XCTContext.runActivity(named: "Library lists and categories") { _ in
            guard tab("Library"), tap("books.options") else { return }
            snap(209, "before-switching-layout", "library.select")
            guard choose("List") else { return }
            expect("row.classics")
            capture("books-216-library-list")
            guard tap("books.options"), choose("Grid"), tap("books.options") else { return }
            snap(209, "before-author-sort", "library.select")
            guard choose("Author") else { return }
            capture("books-217-by-author")
            app.swipeUp()
            expect("library.classics")
            capture("books-218-last-author")
            guard tap("books.collections"), tap("collection.Want to Read") else { return }
            capture("books-192-want")
        }
    }

    func testStoreCharts() {
        start()
        XCTContext.runActivity(named: "Store and charts") { _ in
            guard tab("Book Store"), tap("store.sections") else { return }
            capture("books-229-sections")
            guard choose("Top Charts") else { return }
            expect("charts.expand")
            capture("books-224-charts")
            tap("charts.expand")
            expect("row.pride")
            capture("books-228-chart-list")
            tap("row.pride")
            expect("books.get")
            choose("Close")
            expect("row.pride")
        }
    }

    func testSearchHistory() {
        // Build history explicitly. A fresh launch must retain both the text
        // query and the edition, even though Search itself starts unfocused.
        start()
        XCTAssertTrue(tab("Search"))
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        field.tap()
        field.typeText("Pride and Prejudice\n")
        expect("filter.Series")
        tap("row.prideAudio")
        expect("books.get")
        choose("Close")
        app.terminate()

        start(clean: false)
        snap(7, "home-before-search", "home.picks.0")
        XCTAssertTrue(tab("Search"))
        snap(245, "discover-books", "row.styles")
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        XCTAssertEqual(expect("history.0").label, "Pride and Prejudice")
        snap(246, "recent-queries", "row.prideAudio")
        field.typeText("Pride")
        let suggested = expect("suggestion.0")
        XCTAssertEqual(suggested.label, "pride and prejudice")
        snap(247, "completion", "row.pride")
        suggested.tap()
        expect("filter.Series")
        XCTAssertTrue(element("row.pride").exists && element("row.prideAudio").exists)
        snap(248, "all-editions")
        tap("filter.Series")
        XCTAssertTrue(expect("filter.Series").isSelected)
        expect("search.series")
        capture("books-249-series-search")
        tap("search.series")
        expect("series.heading")
        bookBack()
        expect("search.series")
        app.terminate()

        start(clean: false)
        XCTAssertTrue(tab("Search"))
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        XCTAssertEqual(expect("history.0").label, "pride and prejudice")
        XCTAssertFalse(element("history.1").exists)
        capture("books-246-search-history")
        tap("search.clear.Recently Searched")
        XCTAssertTrue(element("history.0").waitForNonExistence(timeout: 5))
        expect("row.prideAudio")
        tap("search.clear.Recently Viewed")
        XCTAssertTrue(element("row.prideAudio").waitForNonExistence(timeout: 5))
        expect("row.styles")
        app.terminate()
        start(clean: false)
        XCTAssertTrue(tab("Search"))
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        expect("row.styles")
        expect("trending.0")
        XCTAssertFalse(element("history.0").exists)
        XCTAssertFalse(element("search.clear.Recently Viewed").exists)
    }

    func testProfileFromEmptyHome() {
        start(empty: true)
        snap(4, "before-profile", "explore.fiction")
        tap("books.account")
        snap(250, "account-overview", "account.books")
        reach("account.leave")
        app.swipeUp(velocity: .slow)
        snap(251, "account-lower", "account.settings")
        choose("Close")
        expect("explore.nonfiction")
    }

    func testAccountLibrary() {
        start()
        XCTContext.runActivity(named: "Local account and titles") { _ in
            guard tap("books.account") else { return }
            snap(250, "profile-books", "account.books")
            guard tap("account.books") else { return }
            capture("books-252-library-account")
            guard tap("account.allTitles") else { return }
            capture("books-253-account-titles")
        }
    }

    func testHiddenLibrary() {
        start()
        XCTContext.runActivity(named: "Reversible hiding") { _ in
            guard tap("books.account") else { return }
            snap(250, "profile-hidden", "account.hidden")
            reach("account.hidden").tap()
            snap(259, "hidden-access", "hidden-confirm")
            tap("hidden-confirm")
            snap(260, "hidden-choice", "hidden-confirming")
            tap("hidden-confirm")
            snap(261, "hidden-opening", "hidden-opening", delay: 0.05)
            expect("hidden-empty")
            capture("books-262-hidden-empty")
        }
    }

    func testReachReadingGoal() {
        start(goal: .near)
        XCTAssertTrue(reading())
        snap(72, "before-goal", "reader.title")
        let heading = expect("reader.title")
        XCTAssertTrue(heading.wait(for: \.label, toEqual: "✓ Today’s reading goal achieved", timeout: 12))
        snap(73, "goal-confirmation", delay: 0.08)
        tap("reader.close")
        app.terminate()
        start(clean: false)
        tap("books.goals")
        snap(179, "earned-goal", "books.adjustGoal")
        XCTAssertEqual(expect("books.streak").value as? String, "2")
        tap("books.dailyGoal")
        snap(180, "daily-achievement", "Daily Goal Achieved")
        choose("ADJUST GOAL")
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 5))
    }

    func testGoalPicker() {
        start(goal: .completed)
        XCTContext.runActivity(named: "Reading goals") { _ in
            guard tap("books.goals") else { return }
            snap(179, "goal-overview", "books.adjustGoal")
            guard tap("books.adjustGoal") else { return }
            let goal = app.pickerWheels.firstMatch
            guard goal.waitForExistence(timeout: 5) else { XCTFail("No goal picker"); return }
            goal.adjust(toPickerWheelValue: "2 minutes")
            capture("books-181-two-minutes")
            goal.adjust(toPickerWheelValue: "1 minute")
            capture("books-182-minute")
            guard choose("Done") else { return }
            XCTAssertTrue(goal.waitForNonExistence(timeout: 5))
            XCTAssertEqual(expect("books.dailyGoal").value as? String, "5 of 1 minutes")
            snap(183, "updated-target")
            XCTAssertEqual(expect("books.streak").value as? String, "2")
            tap("books.streak")
            snap(184, "longest-streak", "Longest Reading Streak")
            app.terminate()
            start(clean: false)
            tap("books.goals")
            XCTAssertEqual(expect("books.dailyGoal").value as? String, "5 of 1 minutes")
        }
    }

}
