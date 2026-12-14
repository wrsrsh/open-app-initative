import XCTest

final class OpenProcreateUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(fresh: Bool = true) {
        app.launchArguments = ["-checkpoints","-AppleLanguages","(en)","-AppleLocale","en_US"]
        if fresh { app.launchArguments.append("-fresh") }
        app.launch()
        XCTAssertTrue(element("gallery-add").waitForExistence(timeout:25))
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching:.any)[name].firstMatch }

    @discardableResult
    private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let item = element(name)
        XCTAssertTrue(item.waitForExistence(timeout:8),"Missing \(name)",file:file,line:line)
        item.tap()
        return item
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval:0.48)
        let attachment = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        attachment.name = "procreate-\(name)--at-\(Int64(Date().timeIntervalSince1970 * 1000))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func verifyCanvas(_ value: String, file: StaticString = #filePath, line: UInt = #line) {
        let canvas = element("paint-canvas")
        XCTAssertTrue(canvas.waitForExistence(timeout:10),file:file,line:line)
        let predicate = NSPredicate(format:"value CONTAINS %@",value)
        let expectation = XCTNSPredicateExpectation(predicate:predicate,object:canvas)
        XCTAssertEqual(XCTWaiter.wait(for:[expectation],timeout:6),.completed,
                       "Canvas state was \(canvas.value ?? "missing")",file:file,line:line)
    }

    private func stroke(_ start: CGVector, _ end: CGVector) {
        let canvas = element("paint-canvas")
        let a = canvas.coordinate(withNormalizedOffset:start)
        let b = canvas.coordinate(withNormalizedOffset:end)
        a.press(forDuration:0.08,thenDragTo:b)
    }

    func testZoomTwistJoinAndTapHistory() {
        launch()
        tap("gallery-add")
        tap("preset-Square")
        let canvas = element("paint-canvas")
        verifyCanvas("100% zoom, 0° rotation")
        stroke(CGVector(dx:0.28,dy:0.58),CGVector(dx:0.5,dy:0.5))
        verifyCanvas("1 strokes, brush")
        shot("022-first-line")

        // The screen center is the common anchor for the following gestures.
        // Restart the stroke at this center after changing both scale and angle.
        canvas.pinch(withScale:1.66,velocity:1.25)
        verifyCanvas("1 strokes, brush")
        let magnified = canvas.value as? String ?? ""
        XCTAssertTrue(magnified.contains("% zoom") && !magnified.contains("100% zoom"),magnified)
        shot("023-pinch")
        canvas.rotate(.pi/4,withVelocity:1.4)
        verifyCanvas("1 strokes, brush")
        let rotated = canvas.value as? String ?? ""
        XCTAssertTrue(rotated.contains("° rotation") && !rotated.contains(", 0° rotation"),rotated)
        shot("024-twist")
        stroke(CGVector(dx:0.5,dy:0.5),CGVector(dx:0.72,dy:0.55))
        verifyCanvas("2 strokes, brush")

        tap("desk-actions")
        tap("actions-Canvas")
        tap("action-Fit to screen")
        verifyCanvas("2 strokes, brush, 100% zoom, 0° rotation")
        shot("025-fit-join")
        canvas.twoFingerTap()
        verifyCanvas("1 strokes, brush")
        canvas.tap(withNumberOfTaps:1,numberOfTouches:3)
        verifyCanvas("2 strokes, brush")
        shot("026-redo")
        canvas.twoFingerTap()
        verifyCanvas("1 strokes, brush")
        stroke(CGVector(dx:0.5,dy:0.5),CGVector(dx:0.64,dy:0.39))
        verifyCanvas("2 strokes, brush")
        XCTAssertFalse(element("rail-redo").isEnabled)
    }

    func testPencilOnlyKeepsFingerNavigationAvailable() {
        launch()
        tap("art-Golden hour")
        verifyCanvas("0 strokes, brush")
        tap("desk-actions")
        tap("actions-Prefs")
        let toggle = element("pencil-only")
        XCTAssertTrue(toggle.waitForExistence(timeout:5))
        let control = toggle.coordinate(withNormalizedOffset:CGVector(dx:0.9,dy:0.5))
        control.tap()
        shot("027-pencil-preference")
        tap("desk-actions")
        stroke(CGVector(dx:0.3,dy:0.48),CGVector(dx:0.69,dy:0.52))
        verifyCanvas("0 strokes, brush")
        let canvas = element("paint-canvas")
        canvas.pinch(withScale:1.55,velocity:1.1)
        verifyCanvas("0 strokes, brush")
        XCTAssertFalse((canvas.value as? String ?? "").contains("100% zoom"))
        shot("028-finger-navigation")
        tap("desk-actions")
        tap("actions-Prefs")
        XCTAssertTrue(toggle.waitForExistence(timeout:5))
        toggle.coordinate(withNormalizedOffset:CGVector(dx:0.9,dy:0.5)).tap()
        tap("desk-actions")
        stroke(CGVector(dx:0.3,dy:0.48),CGVector(dx:0.69,dy:0.52))
        verifyCanvas("1 strokes, brush")
    }

    func testHoldToFitEncloseAndSample() {
        launch()
        tap("gallery-add")
        tap("preset-Square")
        verifyCanvas("1 layers, 0 strokes")
        let page = element("paint-canvas")
        func at(_ x:Double,_ y:Double) -> XCUICoordinate {
            page.coordinate(withNormalizedOffset:CGVector(dx:x,dy:y))
        }
        // The overlap at all four corners keeps each boundary continuous
        // independently of resampling frequency and per-touch smoothing.
        at(0.26,0.425).press(forDuration:0.065,thenDragTo:at(0.74,0.425),withVelocity:.slow,
                             thenHoldForDuration:0.78)
        verifyCanvas("1 strokes, brush")
        stroke(CGVector(dx:0.27,dy:0.575),CGVector(dx:0.73,dy:0.575))
        stroke(CGVector(dx:0.31,dy:0.405),CGVector(dx:0.31,dy:0.595))
        stroke(CGVector(dx:0.69,dy:0.405),CGVector(dx:0.69,dy:0.595))
        verifyCanvas("4 strokes, brush")
        shot("029-boundary")
        tap("desk-colors")
        tap("swatch-008375")
        tap("color-Palettes")
        tap("save-swatch")
        let threshold = element("fill-threshold")
        let original = threshold.value as? String
        threshold.adjust(toNormalizedSliderPosition:0.16)
        XCTAssertNotEqual(threshold.value as? String,original)
        shot("030-saved-swatch")
        tap("color-drop")
        verifyCanvas("4 strokes, drop")
        at(0.5,0.5).tap()
        verifyCanvas("0 strokes, brush")
        shot("031-enclosed-color")

        at(0.8,0.5).press(forDuration:0.94)
        verifyCanvas("0 strokes, brush")
        verifyCanvas("FFFFFF")
        tap("rail-sample")
        verifyCanvas("sample")
        at(0.52,0.49).tap()
        verifyCanvas("0 strokes, brush")
        let color = (page.value as? String)?.split(separator:" ").last.map(String.init) ?? ""
        XCTAssertEqual(color.count,6)
        XCTAssertNotEqual(color,"FFFFFF")
        tap("desk-colors")
        tap("color-Value")
        let hex = element("color-hex")
        XCTAssertTrue(hex.waitForExistence(timeout:5))
        XCTAssertEqual(hex.label,"#"+color)
        shot("032-sampled-inside")
        tap("color-done")
        tap("rail-undo")
        verifyCanvas("4 strokes, brush")
        shot("033-restore-boundary")
    }

    func testSmudgeAndEraseWithSeparateTips() {
        launch()
        tap("gallery-add")
        tap("preset-Portrait")
        verifyCanvas("0 strokes, brush")
        tap("desk-layers")
        tap("layer-add")
        tap("desk-layers")
        verifyCanvas("2 layers")
        tap("desk-brush")
        tap("brush-group-Painting")
        let slider = element("stabilization")
        let initial = slider.value as? String
        slider.adjust(toNormalizedSliderPosition:0.67)
        XCTAssertNotEqual(slider.value as? String,initial)
        tap("brush-Dry gouache")
        let size = element("Size")
        let brushWidth = size.value as? String
        XCTAssertNotNil(brushWidth)
        stroke(CGVector(dx:0.28,dy:0.48),CGVector(dx:0.69,dy:0.47))
        tap("desk-colors")
        tap("swatch-FF4B3E")
        tap("color-done")
        stroke(CGVector(dx:0.28,dy:0.52),CGVector(dx:0.69,dy:0.51))
        verifyCanvas("2 layers, 2 strokes, brush")
        shot("034-neighboring-marks")
        tap("desk-smudge")
        verifyCanvas("2 strokes, smudge")
        stroke(CGVector(dx:0.42,dy:0.47),CGVector(dx:0.56,dy:0.53))
        verifyCanvas("2 layers, 0 strokes, smudge")
        shot("035-smudged-layer")
        tap("desk-eraser")
        verifyCanvas("0 strokes, eraser")
        let opacity = element("Opacity")
        let before = opacity.value as? String
        opacity.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.38)).tap()
        XCTAssertNotEqual(opacity.value as? String,before)
        let fade = opacity.value as? String
        stroke(CGVector(dx:0.58,dy:0.43),CGVector(dx:0.59,dy:0.56))
        verifyCanvas("1 strokes, eraser")
        shot("036-light-eraser")
        tap("desk-brush")
        verifyCanvas("1 strokes, brush")
        XCTAssertEqual(size.value as? String,brushWidth)
        tap("desk-gallery")
        XCTAssertTrue(element("art-Untitled Artwork").waitForExistence(timeout:8))
        app.terminate()
        launch(fresh:false)
        tap("art-Untitled Artwork")
        verifyCanvas("2 layers, 1 strokes, brush")
        XCTAssertEqual(size.value as? String,brushWidth)
        tap("desk-eraser")
        verifyCanvas("1 strokes, eraser")
        XCTAssertEqual(opacity.value as? String,fade)
        shot("037-recalled-eraser")
    }

    func testDirectDropAndUndo() {
        launch()
        tap("gallery-add")
        tap("preset-Square")
        verifyCanvas("0 strokes, brush")
        stroke(CGVector(dx:0.28,dy:0.53),CGVector(dx:0.72,dy:0.47))
        verifyCanvas("1 strokes, brush")
        tap("desk-colors")
        tap("swatch-FBD384")
        tap("color-done")
        let swatch = element("desk-colors").coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.5))
        let page = element("paint-canvas")
        let ratio = page.frame.width/page.frame.height
        // A drop in the work area outside the page is a cancellation.
        if ratio < 0.77 || ratio > 1.3 {
            let outside = ratio < 0.77 ? CGVector(dx:0.53,dy:0.06) : CGVector(dx:0.94,dy:0.43)
            swatch.press(forDuration:0.07,thenDragTo:page.coordinate(withNormalizedOffset:outside))
            verifyCanvas("1 strokes, brush")
        }
        let inside = page.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.56))
        swatch.press(forDuration:0.065,thenDragTo:inside,withVelocity:.default,thenHoldForDuration:0.77)
        verifyCanvas("0 strokes, brush")
        shot("038-direct-fill")
        tap("rail-undo")
        verifyCanvas("1 strokes, brush")
        shot("039-undo-drop")
    }

    func testTransformHandlesCancelAndApply() {
        launch()
        tap("gallery-add")
        tap("preset-Square")
        verifyCanvas("0 strokes, brush")
        stroke(CGVector(dx:0.31,dy:0.55),CGVector(dx:0.68,dy:0.45))
        verifyCanvas("1 strokes, brush")
        let canvas = element("paint-canvas")
        func start() {
            tap("desk-selection")
            verifyCanvas("1 strokes, select")
            stroke(CGVector(dx:0.25,dy:0.42),CGVector(dx:0.75,dy:0.58))
            tap("desk-transform")
            verifyCanvas("1 strokes, transform")
        }

        start()
        let rotation = element("studio-slider-Rotate")
        XCTAssertTrue(rotation.waitForExistence(timeout:4))
        let before = rotation.value as? String
        let stem = 33/canvas.frame.height
        stroke(CGVector(dx:0.5,dy:0.42-stem),CGVector(dx:0.69,dy:0.44))
        XCTAssertNotEqual(rotation.value as? String,before)
        shot("040-rotate-handle")
        tap("Cancel")
        verifyCanvas("1 strokes, brush")
        shot("041-cancel-turn")

        start()
        let size = element("studio-slider-Size")
        XCTAssertTrue(size.waitForExistence(timeout:4))
        let full = size.value as? String
        stroke(CGVector(dx:0.75,dy:0.58),CGVector(dx:0.61,dy:0.54))
        XCTAssertNotEqual(size.value as? String,full)
        tap("Flip H")
        shot("042-corner-scale")
        tap("Apply")
        verifyCanvas("0 strokes, brush")
        tap("rail-undo")
        verifyCanvas("1 strokes, brush")
        tap("rail-redo")
        verifyCanvas("0 strokes, brush")
        shot("043-commit-resize")
    }

    func testGalleryPaintAndLayers() {
        launch()
        XCTAssertTrue(element("art-Golden hour").waitForExistence(timeout:10))
        shot("001-gallery")
        tap("art-Golden hour")
        verifyCanvas("3 layers, 0 strokes")
        shot("002-artwork")
        tap("desk-colors")
        tap("swatch-FF4B3E")
        shot("003-disc")
        tap("color-Palettes")
        shot("004-palettes")
        tap("color-done")
        tap("desk-brush")
        tap("brush-group-Painting")
        shot("005-library")
        tap("brush-Dry gouache")
        tap("desk-layers")
        tap("layer-add")
        XCTAssertTrue(element("layer-Layer 4").waitForExistence(timeout:6))
        shot("006-layer")
        tap("desk-layers")
        stroke(CGVector(dx:0.25,dy:0.48),CGVector(dx:0.68,dy:0.53))
        verifyCanvas("4 layers, 1 strokes")
        shot("007-paint")
        tap("desk-layers")
        tap("visibility-Layer 4")
        tap("options-Layer 4")
        shot("008-options")
        tap("visibility-Layer 4")
        tap("desk-layers")
        tap("desk-adjustments")
        tap("adjust-Vibrance")
        shot("009-adjustment")
        tap("tone-apply")
        verifyCanvas("4 layers, 0 strokes")
        tap("rail-undo")
        verifyCanvas("4 layers, 1 strokes")
        tap("desk-gallery")
        app.terminate()
        launch(fresh:false)
        tap("art-Golden hour")
        verifyCanvas("4 layers, 1 strokes")
        shot("010-relaunch")
    }

    func testCanvasUndoExportAndPersistence() {
        launch()
        tap("gallery-add")
        XCTAssertTrue(element("preset-Square").waitForExistence(timeout:7))
        shot("011-templates")
        tap("preset-Square")
        verifyCanvas("1 layers, 0 strokes")
        shot("012-blank")
        stroke(CGVector(dx:0.27,dy:0.42),CGVector(dx:0.71,dy:0.58))
        verifyCanvas("1 layers, 1 strokes")
        tap("desk-eraser")
        stroke(CGVector(dx:0.48,dy:0.4),CGVector(dx:0.48,dy:0.6))
        verifyCanvas("2 strokes, eraser")
        shot("013-erase")
        tap("rail-undo")
        verifyCanvas("1 layers, 1 strokes")
        tap("rail-redo")
        verifyCanvas("1 layers, 2 strokes")
        tap("desk-actions")
        tap("actions-Share")
        shot("014-share")
        tap("action-Share artwork")
        XCTAssertTrue(element("export-files").waitForExistence(timeout:8))
        shot("015-preview")
        tap("PDF")
        XCTAssertTrue(element("export-files").label.contains("PDF"))
        tap("export-done")
        tap("desk-gallery")
        XCTAssertTrue(element("art-Untitled Artwork").waitForExistence(timeout:7))
        tap("gallery-select")
        tap("art-Untitled Artwork")
        tap("gallery-duplicate")
        XCTAssertTrue(element("art-Untitled Artwork copy").waitForExistence(timeout:7))
        shot("016-duplicate")
        app.terminate()
        launch(fresh:false)
        tap("art-Untitled Artwork copy")
        verifyCanvas("1 layers, 2 strokes")
        shot("017-persisted-copy")
    }

    func testSelectionAndColorDrop() {
        launch()
        tap("gallery-add")
        tap("preset-Portrait")
        verifyCanvas("0 strokes")
        tap("desk-colors")
        tap("swatch-008375")
        tap("color-drop")
        verifyCanvas("drop")
        element("paint-canvas").coordinate(withNormalizedOffset:CGVector(dx:0.51,dy:0.5)).tap()
        verifyCanvas("brush")
        shot("018-fill")
        tap("desk-selection")
        stroke(CGVector(dx:0.29,dy:0.41),CGVector(dx:0.65,dy:0.55))
        shot("019-selection")
        tap("Copy")
        verifyCanvas("2 layers")
        tap("desk-transform")
        stroke(CGVector(dx:0.38,dy:0.42),CGVector(dx:0.57,dy:0.49))
        shot("020-transform")
        tap("Apply")
        tap("desk-layers")
        XCTAssertTrue(element("layer-From selection").waitForExistence(timeout:5))
        shot("021-copied-selection")
    }
}
