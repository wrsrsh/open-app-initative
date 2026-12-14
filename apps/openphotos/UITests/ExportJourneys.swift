import XCTest

extension OpenPhotosUITests {
    private func openSlideshowExport(file: StaticString = #filePath, line: UInt = #line) {
        tap("slideshow.more", file: file, line: line)
        // The viewer also has a Share action under this presentation. Wait
        // until the slideshow's menu action is fully presented and settled.
        let action = require("slideshow.share", file: file, line: line)
        XCTAssertTrue(action.wait(for: \.isHittable, toEqual: true, timeout: 5), file: file, line: line)
        var last = action.frame
        // Each frame query waits for an accessibility snapshot. Count samples
        // so a busy simulator cannot consume the whole budget in one query.
        var steady = 0
        for _ in 0..<12 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
            let next = action.frame
            steady = action.isHittable && !next.isEmpty && next == last ? steady + 1 : 0
            last = next
            if steady == 2 { break }
        }
        XCTAssertEqual(steady, 2, "The slideshow Share action did not settle", file: file, line: line)
        action.tap()
        XCTAssertTrue(action.waitForNonExistence(timeout: 6), file: file, line: line)
        let prepare = require("memory-share.prepare", file: file, line: line)
        XCTAssertTrue(prepare.wait(for: \.isHittable, toEqual: true, timeout: 6), file: file, line: line)
    }

    private var savedFilm: XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@",
                                         "photo.", "Slideshow, ")).firstMatch
    }

    private func verifyRender(_ summary: String, file: StaticString = #filePath, line: UInt = #line) {
        let report = element("memory-share.report")
        let problem = app.alerts.firstMatch
        let deadline = Date().addingTimeInterval(115)
        while !report.exists && !problem.exists && Date() < deadline {
            if report.waitForExistence(timeout: 2) { break }
        }
        if problem.exists {
            let messages = problem.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: " ")
            XCTFail(messages, file: file, line: line)
            return
        }
        guard report.exists else {
            XCTFail("The video was still being prepared after 115 seconds", file: file, line: line)
            return
        }
        XCTAssertEqual(report.label, summary, file: file, line: line)
        XCTAssertTrue(require("memory-share.send").isEnabled, file: file, line: line)
    }

    func testReviewOriginalsAndKeepRenderedMovie() {
        beginFilmExample()
        tap("slideshow.music")
        tap("mix.page.2")
        tap("mix.tracks")
        tap("music.add-example")
        require("music.in-use.Morning Walk")
        tap("music.save")
        tap("mix.save")
        XCTAssertEqual(require("slideshow.mute").label, "Mute")
        openSlideshowExport()
        tap("memory-share.originals")
        tap("memory-share.prepare")
        XCTAssertEqual(require("memory-share.file.IMG_6376").label, "OrbitExample.mp4")
        XCTAssertEqual(require("memory-share.file.IMG_6384").label, "IMG_6384.jpg")
        XCTAssertEqual(require("memory-share.file.IMG_6385").label, "IMG_6385.jpg")
        XCTAssertTrue(require("memory-share.send").isEnabled)
        tap("memory-share.change")
        tap("memory-share.edited")
        tap("memory-share.prepare")
        XCTAssertTrue(require("memory-share.file.IMG_6384").label.hasPrefix("OpenPhotos-"))
        XCTAssertTrue(require("memory-share.file.IMG_6385").label.hasSuffix(".jpg"))
        tap("memory-share.change")
        tap("memory-share.movie")
        tap("memory-share.prepare")
        verifyRender("720 × 1280 · 0:20 · With Audio")
        let playback = require("memory-review.play")
        playback.tap()
        XCTAssertTrue(playback.wait(for: \.label, toEqual: "Pause", timeout: 6))
        tap("memory-review.mute")
        XCTAssertEqual(require("memory-review.mute").label, "Unmute")
        tap("memory-share.save")
        XCTAssertTrue(require("memory-share.save").wait(for: \.label, toEqual: "Saved to Library", timeout: 12))
        XCTAssertFalse(require("memory-share.save").isEnabled)
        tap("memory-share.close")
        tap("slideshow.close")
        require("viewer.back")
        app.terminate()

        open(reset: false, audible: true, film: true)
        XCTAssertTrue(savedFilm.waitForExistence(timeout: 8))
        savedFilm.tap()
        require("movie.play")
        let value = require("movie.seek").value as? String
        XCTAssertTrue(value?.hasSuffix(" / 0:20") == true)
        tap("viewer.back")
        require(pier)
        require(movie)
    }

    func testSilentMoviePreviewDoesNotSaveOnClose() {
        open(audible: true, film: true)
        tap(pier)
        tap("viewer.more")
        tap("Start Slideshow")
        setMemoryPlaying(false)
        XCTAssertEqual(require("slideshow.mute").label, "Unmute")
        openSlideshowExport()
        tap("memory-share.prepare")
        verifyRender("720 × 1280 · 0:04 · Silent")
        tap("memory-share.close")
        tap("slideshow.close")
        tap("viewer.back")
        require(pier)
        XCTAssertFalse(savedFilm.exists)
    }
}
