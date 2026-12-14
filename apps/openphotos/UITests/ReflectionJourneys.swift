import XCTest

extension OpenPhotosUITests {
    func testRedEyeRepairsOnlyFlashAndPersists() {
        open(flash: true)
        tap("photo.Owl")
        tap("viewer.edit")
        tap("edit.more")
        tap("Red-Eye")
        let image = require("eye.photo")
        func touch(_ x: Double, _ y: Double) {
            image.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).tap()
        }

        touch(0.50, 0.74)
        XCTAssertEqual(require("eye.note").label, "Did not find a red-eye to correct")
        XCTAssertFalse(require("eye.save").isEnabled)
        touch(0.35, 0.415)
        XCTAssertEqual(require("eye.note").label, "Red-eye corrected")
        XCTAssertTrue(require("eye.save").isEnabled)
        tap("eye.undo")
        XCTAssertFalse(require("eye.save").isEnabled)
        touch(0.35, 0.415)
        touch(0.65, 0.415)
        XCTAssertEqual(image.value as? String, "2 repairs")
        tap("eye.save")
        tap("edit.rotate")
        tap("edit.done")
        require("viewer.info")
        app.terminate()

        open(reset: false, flash: true)
        tap("photo.Owl")
        tap("viewer.edit")
        tap("edit.more")
        tap("Red-Eye")
        XCTAssertTrue(require("eye.undo").wait(for: \.isEnabled, toEqual: true, timeout: 5))
        XCTAssertEqual(require("eye.photo").value as? String, "2 repairs")
        tap("eye.undo")
        XCTAssertTrue((require("eye.photo").value as? String)?.hasPrefix("1 ") == true)
        tap("eye.cancel")
        tap("edit.more")
        tap("Red-Eye")
        XCTAssertEqual(require("eye.photo").value as? String, "2 repairs")
        XCTAssertFalse(require("eye.save").isEnabled)
    }
}
