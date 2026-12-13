import XCTest

extension OpenPhotosUITests {
    // An accessibility tree can include descendants and SF Symbols such as
    // photo.on.rectangle. Count distinct asset buttons from the fixture grid.
    private var privateAssetIDs: Set<String> {
        let query = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'photo.'"))
        return Set(query.allElementsBoundByIndex.map(\.identifier).filter { id in
            let raw = String(id.dropFirst("photo.".count))
            return raw.hasPrefix("IMG_") || UUID(uuidString: raw) != nil
        })
    }

    private func openHiddenExamples() {
        tab("Collections")
        require("pins.edit")
        let hidden = element("folder.Hidden")
        for _ in 0..<7 where !hidden.isHittable { app.swipeUp() }
        XCTAssertTrue(hidden.isHittable)
        hidden.tap()
        tap("private.open")
    }

    /// Exercise only the isolated sample library. The production album still uses LocalAuthentication.
    func testFrameFromHiddenVideoStaysHidden() {
        open(sampleUnlock: true)
        tap(movie)
        tap("viewer.more")
        tap("Hide")
        tap("Hide Video")
        tap("viewer.back")
        XCTAssertFalse(element(movie).exists)
        openHiddenExamples()
        require("Cancel")
        record("private-cancel")
        tap("Cancel")
        require("private.open")
        XCTAssertFalse(element(movie).exists)
        record("private-still-locked")
        tap("private.open")
        tap("Show Examples")
        require(movie)
        let before = privateAssetIDs
        record("private-source")
        XCTAssertEqual(before, Set([movie]))
        tap(movie)
        tap("movie.play")
        tap("viewer.more")
        let save = require("movie.frame")
        XCTAssertEqual(save.label, "Save Frame to Hidden")
        record("private-frame-menu")
        save.tap()
        require("movie.frame-saved")
        record("private-frame-saved", settle: 0.12)
        tap("viewer.back")
        require(movie)
        let after = privateAssetIDs
        record("private-source-and-copy")
        let created = after.subtracting(before)
        XCTAssertEqual(created.count, 1)
        guard let saved = created.first else { return }
        XCTAssertNotNil(UUID(uuidString: String(saved.dropFirst("photo.".count))))
        XCTAssertEqual(after, Set([movie, saved]))
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 6) || app.state == .runningBackgroundSuspended)
        app.activate()
        require("private.open")
        XCTAssertFalse(element(movie).exists)
        record("private-locked-again")
        open(reset: false, sampleUnlock: true)
        require(pier)
        XCTAssertFalse(element(movie).exists)
        XCTAssertFalse(element(saved).exists)
        record("private-library-after-relaunch")
        openHiddenExamples()
        tap("Show Examples")
        require(saved)
        XCTAssertEqual(privateAssetIDs, after)
        record("private-both-after-relaunch")
    }
}
