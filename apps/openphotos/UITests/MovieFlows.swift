import XCTest

extension OpenPhotosUITests {
    private func playbackValue() -> String {
        require("movie.seek").value as? String ?? ""
    }

    private func pauseNearMiddle() {
        let play = require("movie.play")
        XCTAssertTrue(play.wait(for: \.label, toEqual: "Pause", timeout: 5))
        play.tap()
        XCTAssertTrue(play.wait(for: \.label, toEqual: "Play", timeout: 5))
        let seek = require("movie.seek")
        seek.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.5)).tap()
        let value = playbackValue()
        XCTAssertTrue(value.hasPrefix("0:06 / 0:12"), "Unexpected playback position \(value)")
    }

    private func setTrimmedRange() -> [String] {
        let start = require("trim.start")
        let end = require("trim.end")
        XCTAssertFalse(require("trim.save").isEnabled)
        start.adjust(toNormalizedSliderPosition: 0.20)
        end.adjust(toNormalizedSliderPosition: 0.80)
        XCTAssertTrue(require("trim.save").isEnabled)
        let readings = [start, end, require("trim.duration")].map { $0.value as? String ?? "" }
        XCTAssertTrue(readings.allSatisfy { !$0.isEmpty })
        return readings
    }

    private func saveTrim() {
        let save = require("trim.save")
        save.tap()
        XCTAssertTrue(save.waitForNonExistence(timeout: 30))
        require("viewer.back")
        let value = playbackValue()
        XCTAssertTrue(value.hasSuffix("/ 0:07") || value.hasSuffix("/ 0:06") || value.hasSuffix("/ 0:08"),
                      "Unexpected duration after trimming \(value)")
    }

    func testMovieExtractTrimAndRevert() {
        open()
        tap(movie)
        require("movie.play")
        record("movie-playing")
        pauseNearMiddle()
        record("movie-middle")
        tap("viewer.more")
        let frame = require("movie.frame")
        XCTAssertEqual(frame.label, "Save Frame")
        frame.tap()
        require("movie.frame-saved")
        record("movie-saved-frame", settle: 0.10)
        tap("viewer.edit")
        require("trim.start")
        record("movie-original-strip", settle: 0.9)
        _ = setTrimmedRange()
        tap("trim.reset")
        XCTAssertFalse(require("trim.save").isEnabled)
        let selected = setTrimmedRange()
        record("movie-selected-range")
        tap("trim.preview")
        XCTAssertTrue(require("movie.play").wait(for: \.label, toEqual: "Pause", timeout: 4))
        record("movie-preview")
        XCTAssertTrue(require("movie.play").wait(for: \.label, toEqual: "Play", timeout: 11))
        record("movie-preview-ended")
        saveTrim()
        record("movie-saved-trim")
        open(reset: false)
        tap(movie)
        require("movie.play")
        XCTAssertFalse(playbackValue().hasSuffix("/ 0:12"))
        tap("viewer.edit")
        require("trim.revert")
        let restored = ["trim.start", "trim.end", "trim.duration"].map { require($0).value as? String ?? "" }
        XCTAssertEqual(restored, selected)
        XCTAssertFalse(require("trim.save").isEnabled)
        record("movie-reopened-trim")
        tap("trim.revert")
        require("Revert to Original")
        record("movie-revert-confirm")
        tap("Revert to Original")
        XCTAssertTrue(element("trim.revert").waitForNonExistence(timeout: 8))
        require("viewer.back")
        XCTAssertTrue(playbackValue().hasSuffix("/ 0:12"))
        record("movie-restored")
        open(reset: false)
        tap(movie)
        XCTAssertTrue(playbackValue().hasSuffix("/ 0:12"))
        tap("viewer.edit")
        require("trim.start")
        XCTAssertFalse(element("trim.revert").exists)
        tap("trim.cancel")
    }

    func testMovieAudibleExport() {
        open(audible: true)
        tap(movie)
        let mute = require("movie.mute")
        XCTAssertEqual(mute.label, "Unmute")
        mute.tap()
        XCTAssertTrue(mute.wait(for: \.label, toEqual: "Mute", timeout: 4))
        record("movie-sound-on")
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5) || app.state == .runningBackgroundSuspended)
        app.activate()
        let play = require("movie.play")
        XCTAssertTrue(play.wait(for: \.label, toEqual: "Play", timeout: 5))
        record("movie-paused-on-return")
        mute.tap()
        XCTAssertTrue(mute.wait(for: \.label, toEqual: "Unmute", timeout: 4))
        play.tap()
        pauseNearMiddle()
        tap("viewer.edit")
        require("trim.start")
        _ = setTrimmedRange()
        tap("movie.mute")
        tap("trim.preview")
        record("movie-audible-preview")
        saveTrim()
        record("movie-audible-export")
        open(reset: false, audible: true)
        tap(movie)
        require("movie.play")
        XCTAssertFalse(playbackValue().hasSuffix("/ 0:12"))
        tap("movie.mute")
        record("movie-audible-reopened")
    }
}
