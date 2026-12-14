import XCTest

extension OpenPhotosUITests {
    func testWallpaperCopyAndPrivacy() {
        open(portrait: true, small: true)
        tap("photo.IMG_6385")
        tap("viewer.more")
        tap("Feature Less")
        tap("viewer.back")
        tap(pier)
        tap("viewer.more")
        tap("Hide")
        tap("Hide Photo")
        tap("viewer.back")
        XCTAssertFalse(element(pier).exists)

        tab("Collections")
        scrollTo("collection.Wallpapers").tap()
        let portrait = require("wallpaper.source.Portrait")
        XCTAssertFalse(element("wallpaper.source.IMG_6384").exists)
        XCTAssertFalse(element("wallpaper.source.IMG_6385").exists)
        record("wallpaper-suggestions")
        portrait.tap()
        let frame = require("wallpaper.preview")
        let first = frame.value as? String
        XCTAssertEqual(first, "100% zoom, centered at 50% across, 50% down")
        XCTAssertFalse(require("wallpaper.reset").isEnabled)
        record("wallpaper-preview")

        let zoom = require("wallpaper.zoom")
        zoom.adjust(toNormalizedSliderPosition: 0.35)
        let enlarged = frame.value as? String
        XCTAssertNotEqual(enlarged, first)
        let center = frame.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let offset = frame.coordinate(withNormalizedOffset: CGVector(dx: 0.77, dy: 0.58))
        center.press(forDuration: 0.08, thenDragTo: offset, withVelocity: .slow, thenHoldForDuration: 0.15)
        XCTAssertNotEqual(frame.value as? String, enlarged)
        require("wallpaper.dim").adjust(toNormalizedSliderPosition: 0.47)
        record("wallpaper-crop")
        tap("wallpaper.reset")
        XCTAssertEqual(frame.value as? String, first)
        XCTAssertFalse(require("wallpaper.reset").isEnabled)
        zoom.adjust(toNormalizedSliderPosition: 0.28)
        tap("wallpaper.save")
        let saved = app.alerts["Saved to OpenPhotos"]
        XCTAssertTrue(saved.waitForExistence(timeout: 6))
        record("wallpaper-copy")
        saved.buttons["Done"].tap()
        XCTAssertTrue(frame.waitForNonExistence(timeout: 5))
        let sources = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'wallpaper.source.'"))
        XCTAssertEqual(sources.count, 1)

        app.terminate()
        open(reset: false)
        require("photo.Portrait")
        XCTAssertFalse(element(pier).exists)
        let copy = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@",
                                                    "photo.", "Wallpaper, ")).firstMatch
        XCTAssertTrue(copy.waitForExistence(timeout: 6))
        copy.tap()
        tap("viewer.info")
        let dimensions = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "1170 × 2535")).firstMatch
        XCTAssertTrue(dimensions.waitForExistence(timeout: 6))
        XCTAssertEqual(require("info.caption").value as? String, "Wallpaper")
        record("wallpaper-reopened")

        open(reset: false)
        tab("Collections")
        scrollTo("collection.Wallpapers").tap()
        require("wallpaper.source.Portrait").tap()
        require("wallpaper.preview")
        tap("wallpaper.share")
        record("wallpaper-share-options", settle: 1.4)
        // Leave the system share sheet without sending the image to anyone.
        app.terminate()
    }
}
