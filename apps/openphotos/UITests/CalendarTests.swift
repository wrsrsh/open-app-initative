import XCTest

extension OpenPhotosUITests {
    private func revealYears(reset: Bool) {
        open(reset: reset)
        require(pier)
        point(0.5, 0.28).press(forDuration: 0.04, thenDragTo: point(0.5, 0.77),
                               withVelocity: .slow, thenHoldForDuration: 0.12)
        tap("Years")
        require("period.year.1.2025")
    }

    func testCalendarCoverAndRestoration() {
        let year = "period.year.1.2025"
        revealYears(reset: true)
        XCTAssertEqual(require(year).value as? String, "On the road")
        record("calendar-automatic")
        require(year).press(forDuration: 0.8)
        tap("Choose Cover Photo")
        require("cover.choose.IMG_6366")
        record("calendar-picker")
        tap("cover.choose.IMG_6366")
        XCTAssertTrue(element("cover.cancel").waitForNonExistence(timeout: 5))
        XCTAssertEqual(require(year).value as? String, "Beside the river")
        record("calendar-custom")
        revealYears(reset: false)
        XCTAssertEqual(require(year).value as? String, "Beside the river")
        tap(year)
        let month = require("period.month.1.2025.2")
        if !month.wait(for: \.isHittable, toEqual: true, timeout: 5) {
            record("calendar-missed-month")
            XCTFail("Expected February in the viewport. Month \(month.frame), screen \(app.frame)")
            return
        }
        XCTAssertEqual(month.value as? String, "Beside the river")
        record("calendar-open-month")
        month.tap()
        let picked = require("photo.IMG_6366")
        XCTAssertTrue(picked.wait(for: \.isHittable, toEqual: true, timeout: 5))
        record("calendar-return-grid")
        tap("Years")
        require(year).press(forDuration: 0.8)
        tap("Choose Cover Photo")
        let automatic = require("cover.automatic")
        XCTAssertTrue(automatic.isHittable)
        record("calendar-reset-picker")
        automatic.tap()
        XCTAssertTrue(element("cover.cancel").waitForNonExistence(timeout: 5))
        XCTAssertEqual(require(year).value as? String, "On the road")
        record("calendar-reset")
        revealYears(reset: false)
        XCTAssertEqual(require(year).value as? String, "On the road")
        record("calendar-reset-after-relaunch")
    }
}
