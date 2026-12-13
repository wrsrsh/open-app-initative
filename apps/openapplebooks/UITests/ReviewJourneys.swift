import XCTest

extension OpenAppleBooksUITests {
    func testReviewHistory() {
        start()
        XCTAssertTrue(edition())
        snap(35, "before-history", "books.sample")
        position("books.reviews", near: 0.50).tap()
        snap(36, "rating-overview", "reviews.sort")
        tap("stars.pride.3")
        XCTAssertTrue(expect("stars.pride.3").isSelected)
        snap(37, "rating-controls")
        for score in [4, 5, 3, 2, 4, 5] { tap("stars.pride." + String(score)) }
        position("reviews.privacy", near: 0.78)
        snap(38, "private-versions")
        app.swipeDown()
        reach("reviews.sort").tap()
        choose("Most Critical")
        let critical = app.staticTexts["2 stars"].firstMatch
        XCTAssertTrue(critical.exists || critical.waitForExistence(timeout: 3))
    }

    func testReviewSignature() {
        start()
        XCTAssertTrue(edition())
        position("books.reviews", near: 0.50).tap()
        snap(37, "before-nickname", "reviews.write")
        tap("reviews.write")
        snap(41, "compose-review", "review.title")
        tap("review.star.5")
        snap(42, "top-rating")
        tap("review.title")
        element("review.title").typeText("A good read")
        tap("review.body")
        element("review.body").typeText("The letters change everything.")
        snap(43, "private-draft")
        tap("review.star.5")
        snap(44, "draft-complete", "review.nickname")
        tap("review.nickname")
        let prompt = app.alerts.firstMatch
        let field = prompt.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        snap(45, "new-nickname")
        field.tap()
        field.typeText("Bluebird")
        snap(46, "entered-nickname")
        prompt.buttons["OK"].tap()
        tap("review.save")
        XCTAssertTrue(app.staticTexts["Bluebird"].firstMatch.waitForExistence(timeout: 5))
        snap(47, "signed-review", "reviews.sort")
        app.terminate()
        start(clean: false)
        XCTAssertTrue(edition())
        position("books.reviews", near: 0.50).tap()
        XCTAssertTrue(app.staticTexts["Bluebird"].firstMatch.waitForExistence(timeout: 4))
        tap("reviews.write")
        tap("review.nickname")
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        prompt.buttons["Remove"].tap()
        tap("review.save")
        tap("reviews.write")
        tap("review.nickname")
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        XCTAssertFalse(prompt.buttons["Remove"].exists)
        prompt.buttons["Cancel"].tap()
    }
}
