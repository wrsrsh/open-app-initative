import XCTest

final class OpenChantlingsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(fresh: Bool = true, intro: Bool = false, denied: Bool = false) {
        app.launchArguments = ["-checkpoints","-AppleLanguages","(en)","-AppleLocale","en_US"]
        if fresh { app.launchArguments.append("-fresh") }
        if denied { app.launchArguments.append("-denied") }
        app.launch()
        XCTAssertTrue(element("enter-stage").waitForExistence(timeout:20))
        if intro { shot("001-clearing") }
        tap("enter-stage")
        XCTAssertTrue(element("stage-Ensemble").waitForExistence(timeout:8))
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching:.any)[name].firstMatch }

    @discardableResult
    private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let item = element(name)
        XCTAssertTrue(item.waitForExistence(timeout:8),"Missing \(name)",file:file,line:line)
        item.tap()
        return item
    }

    private func shot(_ name: String, delay: Double = 0.42) {
        Thread.sleep(forTimeInterval:delay)
        let attachment = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        attachment.name = "chantlings-\(name)--at-\(Int64(Date().timeIntervalSince1970*1000))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func check(_ id: String, value: String) {
        let expectation = XCTNSPredicateExpectation(predicate:NSPredicate(format:"value == %@",value),object:element(id))
        XCTAssertEqual(XCTWaiter.wait(for:[expectation],timeout:5),.completed,"Missing state \(value) on \(id)")
    }

    func testStageAndHarmony() {
        launch(intro:true)
        tap("stage-Hold")
        for name in ["Sola","Mallow","Rill","Sprig"] {
            tap("sing-"+name)
            check("sing-"+name,value:"Singing")
        }
        tap("stage-Hide controls")
        XCTAssertTrue(element("stage-Show controls").waitForExistence(timeout:5))
        shot("002-ensemble")
        tap("sing-Pip")
        shot("003-phrase",delay:0.05)
        tap("stage-Show controls")
        tap("stage-Ensemble")
        tap("lead-Mallow")
        tap("toggle-Sprig")
        tap("Dusk")
        shot("004-harmony")
        tap("ensemble-done")
        check("sing-Sprig",value:"Muted")
        check("sing-Mallow",value:"Singing")
        shot("005-muted-voice")
        tap("stage-Hold")
        check("sing-Mallow",value:"Ready")
        tap("stage-Keyboard")
        tap("stage-Hold")
        tap("key-60")
        shot("006-keyboard")
        tap("key-64")
        tap("stage-Ensemble")
        if !element("motion-reduce").isHittable { app.swipeUp() }
        tap("motion-reduce")
        tap("sound-mute")
        shot("007-reduced-motion")
        tap("ensemble-done")
        shot("008-visual-cue")
        tap("release-keys")
        check("sing-Sola",value:"Ready")
    }

    func testPitchCheckAndPermissionFallback() {
        launch(denied:true)
        tap("stage-Sing")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout:6))
        shot("009-mic-off")
        tap("OK")
        tap("stage-Ensemble")
        tap("pitch-lab")
        tap("A3")
        let readout = element("pitch-reading")
        XCTAssertTrue(readout.waitForExistence(timeout:5))
        XCTAssertTrue(readout.label.contains("A3"))
        shot("010-low-a",delay:0.2)
        tap("A4")
        XCTAssertTrue(readout.label.contains("A4"))
        shot("011-high-a",delay:0.2)
        tap("Silence")
        XCTAssertTrue(element("pitch-quiet").waitForExistence(timeout:5))
        shot("012-silence")
        tap("pitch-done")
        tap("stage-Hold")
        tap("sing-Sola")
        check("sing-Sola",value:"Singing")
        shot("013-touch-after-denial")
    }

    func testKeyboardProjectionAndLatchedOctave() {
        launch()
        let pip = element("sing-Pip")
        XCTAssertTrue(pip.waitForExistence(timeout:6))
        let baseline = pip.frame
        tap("stage-Keyboard")
        tap("stage-Hold")
        let release = element("release-keys")
        XCTAssertTrue(release.waitForExistence(timeout:6))
        var pads = [CGRect]()
        for name in ["Sola","Mallow","Sprig","Rill","Pip"] {
            let voice = element("sing-"+name)
            XCTAssertTrue(voice.wait(for:\.isHittable,toEqual:true,timeout:5))
            let frame = voice.frame
            XCTAssertGreaterThanOrEqual(frame.width,43.8)
            XCTAssertLessThan(frame.maxY,release.frame.minY)
            XCTAssertFalse(pads.contains(where: { $0.insetBy(dx:0.5,dy:0.5).intersects(frame) }))
            pads.append(frame)
        }
        XCTAssertLessThan(pip.frame.midY,baseline.midY-35)
        tap("sing-Rill")
        tap("sing-Pip")
        check("sing-Rill",value:"Singing")
        shot("025-drum-above-keys")
        tap("release-keys")
        check("sing-Rill",value:"Ready")
        tap("key-60")
        check("key-60",value:"Held")
        tap("octave-up")
        check("key-72",value:"Held")
        check("sing-Sola",value:"Singing")
        shot("026-transposed-hold")
        tap("octave-down")
        check("key-60",value:"Held")
        tap("octave-up")
        tap("octave-up")
        check("key-84",value:"Held")
        XCTAssertFalse(element("octave-up").isEnabled)
        tap("release-keys")
        check("key-84",value:"Released")
        check("sing-Sola",value:"Ready")
        tap("stage-Keyboard")
        XCTAssertTrue(release.waitForNonExistence(timeout:4))
        XCTAssertEqual(pip.frame.midY,baseline.midY,accuracy:3)
        app.terminate()
        launch(fresh:false)
        tap("stage-Keyboard")
        check("key-84",value:"Released")
        XCTAssertFalse(element("octave-up").isEnabled)
        shot("027-restored-keyboard")
    }

    private func recordForMovie() {
        launch()
        tap("stage-Hold")
        tap("stage-Record")
        tap("sing-Sola")
        tap("sing-Mallow")
        tap("sing-Pip")
        tap("sing-Rill")
        check("sing-Rill",value:"Singing")
        Thread.sleep(forTimeInterval:1.6)
        tap("stage-Stop")
        tap("take-keep")
        XCTAssertTrue(element("take-wave").waitForExistence(timeout:18))
        tap("take-movie")
        XCTAssertTrue(element("movie-render").waitForExistence(timeout:6))
    }

    private func renderMovie(audible: Bool) {
        tap("movie-render")
        let report = element("movie-report")
        XCTAssertTrue(report.waitForExistence(timeout:140),"Movie failed to render: \(app.alerts.debugDescription)")
        XCTAssertEqual(report.label,audible ? "MP4 · 720 × 1280 · With audio" : "MP4 · 720 × 1280 · Silent")
        XCTAssertTrue(element("movie-share").isHittable)
        XCTAssertEqual(element("movie-play").label,"Play")
    }

    func testPlayEncodedMovieAndRestorePerformance() {
        recordForMovie()
        XCTAssertEqual(element("movie-audio").label,"With audio")
        XCTAssertEqual(element("movie-zoom").label,"Full stage")
        shot("028-movie-options")
        renderMovie(audible:true)
        shot("029-encoded-movie")
        let start = element("movie-time").label
        let transport = tap("movie-play")
        XCTAssertTrue(transport.wait(for:\.label,toEqual:"Pause",timeout:8))
        let moved = XCTNSPredicateExpectation(predicate:NSPredicate(format:"label != %@",start),
                                              object:element("movie-time"))
        XCTAssertEqual(XCTWaiter.wait(for:[moved],timeout:5),.completed)
        shot("030-movie-in-motion",delay:0.21)
        transport.tap()
        XCTAssertTrue(transport.wait(for:\.label,toEqual:"Play",timeout:5))
        element("movie-position").adjust(toNormalizedSliderPosition:0.58)
        Thread.sleep(forTimeInterval:0.35)
        XCTAssertNotEqual(element("movie-time").label,start)
        tap("movie-close")
        XCTAssertTrue(element("movie-share").waitForNonExistence(timeout:5))
        XCTAssertEqual(element("replay-toggle").label,"Play")
        tap("take-done")
        app.terminate()
        launch(fresh:false)
        tap("stage-Takes")
        tap("take-Clearing 1")
        XCTAssertTrue(element("take-wave").waitForExistence(timeout:18))
        XCTAssertTrue(element("take-movie").isHittable)
        shot("031-original-take-retained")
    }

    func testSilentMovieCloseUpAndCancel() {
        recordForMovie()
        tap("movie-render")
        // Closing cancels the job and discards any output that just finished.
        tap("movie-close")
        XCTAssertTrue(element("movie-close").waitForNonExistence(timeout:6))
        XCTAssertTrue(element("take-wave").isHittable)
        tap("take-movie")
        tap("movie-zoom")
        tap("movie-audio")
        XCTAssertEqual(element("movie-audio").label,"Silent")
        XCTAssertEqual(element("movie-zoom").label,"Close-up")
        shot("032-silent-close-up")
        renderMovie(audible:false)
        shot("033-silent-preview")
        tap("movie-options")
        XCTAssertTrue(element("movie-render").waitForExistence(timeout:6))
        XCTAssertFalse(element("movie-report").exists)
        XCTAssertEqual(element("movie-audio").label,"Silent")
        XCTAssertEqual(element("movie-zoom").label,"Close-up")
        tap("movie-close")
        XCTAssertTrue(element("movie-close").waitForNonExistence(timeout:6))
        tap("take-delete")
        confirm("Delete take permanently")
        tap("stage-Takes")
        XCTAssertTrue(app.staticTexts["No performances"].waitForExistence(timeout:6))
    }

    private func confirm(_ action:String) {
        let destructive = app.buttons[action].firstMatch
        XCTAssertTrue(destructive.waitForExistence(timeout:7))
        destructive.tap()
        XCTAssertTrue(element("replay-toggle").waitForNonExistence(timeout:6))
    }

    func testKeepReplayAndRemove() {
        launch()
        tap("stage-Hold")
        tap("stage-Record")
        tap("sing-Rill")
        tap("sing-Sola")
        shot("014-recording")
        tap("stage-Stop")
        XCTAssertTrue(element("take-discard").waitForExistence(timeout:5))
        tap("take-discard")
        confirm("Discard take")
        tap("stage-Takes")
        XCTAssertTrue(app.staticTexts["No performances"].waitForExistence(timeout:5))
        shot("015-discarded")
        tap("takes-close")
        tap("stage-Record")
        tap("sing-Mallow")
        tap("sing-Sprig")
        Thread.sleep(forTimeInterval:1.0)
        tap("sing-Sola")
        tap("sing-Rill")
        check("sing-Rill",value:"Singing")
        // Sustain the full quartet for a replayable passage.
        Thread.sleep(forTimeInterval:4.5)
        shot("016-second-take")
        tap("stage-Stop")
        tap("replay-toggle")
        shot("017-playing")
        tap("replay-toggle")
        element("replay-position").adjust(toNormalizedSliderPosition:0.32)
        shot("018-seek")
        element("replay-position").adjust(toNormalizedSliderPosition:0.61)
        tap("stage-Full screen")
        let transport = element("replay-full-toggle")
        XCTAssertTrue(transport.waitForExistence(timeout:6))
        XCTAssertEqual(transport.label,"Play")
        transport.tap()
        XCTAssertTrue(transport.wait(for:\.label,toEqual:"Pause",timeout:4))
        shot("024-full-performance",delay:0.18)
        transport.tap()
        XCTAssertTrue(transport.wait(for:\.label,toEqual:"Play",timeout:4))
        tap("replay-exit")
        XCTAssertTrue(element("replay-position").waitForExistence(timeout:5))
        tap("take-keep")
        XCTAssertTrue(element("take-wave").waitForExistence(timeout:15))
        shot("019-wave-ready")
        tap("take-done")
        app.terminate()
        launch(fresh:false)
        tap("stage-Takes")
        XCTAssertTrue(element("take-Clearing 1").waitForExistence(timeout:6))
        shot("020-saved")
        tap("take-Clearing 1")
        tap("replay-toggle")
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(element("replay-toggle").waitForExistence(timeout:7))
        XCTAssertEqual(element("replay-toggle").label,"Play")
        shot("021-interrupted")
        tap("replay-toggle")
        shot("022-resumed",delay:0.2)
        tap("take-delete")
        confirm("Delete take permanently")
        tap("stage-Takes")
        XCTAssertTrue(app.staticTexts["No performances"].waitForExistence(timeout:6))
        shot("023-deleted")
    }
}
