import XCTest

extension OpenAppleBooksUITests {
    func testClassicsJacketsInEditionSheets() {
        start(empty: true)
        let mountains = "A mountain landscape engraved in black and silver"
        let portrait = "Jane Austen’s portrait against green leaves"

        bestseller("frankenstein")
        XCTAssertEqual(expect("books.heroCover").label, mountains)
        capture("edition-alpine-jacket")
        reach("books.editionInfo").tap()
        XCTAssertEqual(expect("books.informationCover").label, mountains)
        capture("edition-alpine-information")
        guard choose("Close") else { return }
        XCTAssertTrue(element("books.informationCover").waitForNonExistence(timeout: 5))
        position("books.publisher", near: 0.36).tap()
        let firstCredit = visiblePublisherCredit()
        XCTAssertTrue(firstCredit.label.contains("Frankenstein"))
        XCTAssertTrue(firstCredit.label.contains(mountains), firstCredit.label)
        capture("edition-alpine-publisher")
        guard choose("Close") else { return }
        XCTAssertTrue(firstCredit.waitForNonExistence(timeout: 5))
        guard choose("Close") else { return }

        bestseller("pride")
        XCTAssertEqual(expect("books.heroCover").label, portrait)
        capture("edition-austen-jacket")
        reach("books.editionInfo").tap()
        XCTAssertEqual(expect("books.informationCover").label, portrait)
        capture("edition-austen-information")
        guard choose("Close") else { return }
        XCTAssertTrue(element("books.informationCover").waitForNonExistence(timeout: 5))
        position("books.publisher", near: 0.36).tap()
        let secondCredit = visiblePublisherCredit()
        XCTAssertTrue(secondCredit.label.contains("Pride and Prejudice"))
        XCTAssertTrue(secondCredit.label.contains(portrait), secondCredit.label)
        capture("edition-austen-publisher")
    }

    private func visiblePublisherCredit() -> XCUIElement {
        expect("books.publisherText")
        let credit = element("books.publisherCredit")
        // Austen's multi-paragraph description can push the credit beneath the sheet.
        for _ in 0..<4 {
            if credit.exists, visibleCenter(credit), credit.frame.maxY < app.frame.maxY - 12 { return credit }
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(credit.exists && visibleCenter(credit), "Publisher credit is still outside the sheet")
        return credit
    }

    func testImportedRecordingJacketAndResume() {
        // The fixture creates a temporary source, imports it, then deletes the source before launch completes.
        let title = "Dover Beach — An Evening Reading"
        let description = "Indigo waveform cover for \(title)"
        start(empty: true, localRecording: true)
        guard tab("Library") else { return }
        let imported = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@ AND label == %@", "library.", "\(title) — Imported")
        ).firstMatch
        XCTAssertTrue(imported.waitForExistence(timeout: 8))
        let identifier = imported.identifier
        XCTAssertEqual(expect("library.summary").label, "1 Item")
        capture("audio-imported-library")
        guard tap(identifier) else { return }
        let cover = expect("audio.cover")
        XCTAssertEqual(cover.label, description)
        XCTAssertEqual(cover.frame.width, cover.frame.height, accuracy: 1)
        let slider = expect("audio.position")
        let beginning = slider.value as? String
        XCTAssertEqual(beginning, "0:00")
        tap("audio.toggle")
        XCTAssertEqual(expect("audio.toggle").label, "Pause")
        let moved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value != %@", "0:00"), object: slider)
        XCTAssertEqual(XCTWaiter.wait(for: [moved], timeout: 10), .completed)
        tap("audio.toggle")
        XCTAssertEqual(expect("audio.toggle").label, "Play")
        let paused = slider.value as? String
        XCTAssertNotEqual(paused, beginning)
        tap("audio.forward")
        let saved = slider.value as? String
        XCTAssertNotNil(saved)
        XCTAssertNotEqual(saved, paused)
        capture("audio-imported-paused")
        tap("audio.minimize")
        XCTAssertEqual(expect("audio.miniToggle").label, "Play")
        capture("audio-imported-mini")

        app.terminate()
        start(clean: false)
        guard tab("Library") else { return }
        XCTAssertEqual(expect(identifier).label, "\(title) — Imported")
        guard tap(identifier) else { return }
        XCTAssertEqual(expect("audio.cover").label, description)
        XCTAssertEqual(expect("audio.position").value as? String, saved)
        XCTAssertEqual(expect("audio.toggle").label, "Play")
        capture("audio-imported-restored")
    }
}
