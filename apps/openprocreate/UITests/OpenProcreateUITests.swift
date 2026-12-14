import XCTest
import UIKit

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

    func testDiscHarmonyAndSavedSwatches() {
        launch()
        tap("art-Golden hour")
        verifyCanvas("3 layers, 0 strokes")
        tap("desk-colors")
        tap("swatch-FF4B3E")
        let disc = element("disc-picker")
        XCTAssertTrue(disc.waitForExistence(timeout: 5))
        XCTAssertEqual(disc.value as? String, "#FF4B3E")
        tap("disc-zoom")
        XCTAssertEqual(disc.label, "Saturation disc")
        disc.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: 0.16)).doubleTap()
        XCTAssertEqual(disc.value as? String, "#FFFFFF")
        shot("097-expanded-white")
        disc.coordinate(withNormalizedOffset: CGVector(dx: 0.84, dy: 0.16)).doubleTap()
        let bright = disc.value as? String ?? ""
        XCTAssertTrue(bright.hasPrefix("#FF") && bright.hasSuffix("00"), bright)
        tap("disc-zoom")
        XCTAssertEqual(disc.label, "Color disc")
        tap("swatch-FF4B3E")
        tap("color-Harmony")
        let mode = element("harmony-mode")
        XCTAssertTrue(mode.waitForExistence(timeout: 6))

        func choice(_ index: Int) -> XCUIElement { element("harmony-choice-" + String(index)) }
        func expect(_ kind: String, _ count: Int, line: UInt = #line) {
            XCTAssertEqual(mode.label, kind, line: line)
            XCTAssertTrue(choice(count - 1).waitForExistence(timeout: 5), line: line)
            XCTAssertFalse(choice(count).exists, line: line)
        }
        expect("Complementary", 2)
        XCTAssertEqual(choice(0).label, "#FF4B3E")
        XCTAssertEqual(choice(1).label, "#3EF2FF")
        shot("098-complementary")
        mode.tap()
        tap("Triadic")
        expect("Triadic", 3)
        let family = ["FF4B3E", "3EFF4B", "4B3EFF"]
        for i in family.indices { XCTAssertEqual(choice(i).label, "#" + family[i]) }
        let save = tap("harmony-save")
        XCTAssertFalse(save.isEnabled)
        shot("099-triadic-group")
        tap("color-Palettes")
        func checkPalette() {
            for code in family {
                let id = "custom-swatch-" + code
                XCTAssertTrue(element(id).waitForExistence(timeout: 5))
                XCTAssertEqual(app.descendants(matching: .any).matching(identifier: id).count, 1)
            }
        }
        checkPalette()
        tap("custom-swatch-3EFF4B")
        tap("save-swatch")
        checkPalette()
        shot("100-custom-triplet")
        tap("color-Value")
        XCTAssertEqual(element("color-hex").label, "#3EFF4B")
        tap("color-Harmony")
        expect("Triadic", 3)
        XCTAssertFalse(save.isEnabled)
        tap("harmony-choice-1")
        XCTAssertEqual(choice(0).label, "#4B3EFF")
        tap("color-done")
        verifyCanvas("4B3EFF")
        stroke(CGVector(dx: 0.44, dy: 0.605), CGVector(dx: 0.60, dy: 0.585))
        verifyCanvas("3 layers, 1 strokes, brush")
        tap("desk-gallery")
        XCTAssertTrue(element("art-Golden hour").waitForExistence(timeout: 7))
        app.terminate()

        launch(fresh: false)
        tap("art-Golden hour")
        verifyCanvas("3 layers, 1 strokes, brush")
        verifyCanvas("4B3EFF")
        tap("desk-colors")
        XCTAssertTrue(mode.waitForExistence(timeout: 6))
        expect("Triadic", 3)
        XCTAssertEqual(choice(0).label, "#4B3EFF")
        XCTAssertFalse(save.isEnabled)
        shot("101-reopened-harmony")
        for name in ["Split Complementary", "Analogous", "Tetradic"] {
            mode.tap()
            tap(name)
            expect(name, name == "Tetradic" ? 4 : 3)
        }
        let wheel = element("harmony-picker")
        let first = wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.30))
        let last = wheel.coordinate(withNormalizedOffset: CGVector(dx: 0.81, dy: 0.62))
        first.press(forDuration: 0.09, thenDragTo: last)
        let changed = choice(0).label
        XCTAssertNotEqual(changed, "#4B3EFF")
        element("harmony-value").adjust(toNormalizedSliderPosition: 0.36)
        XCTAssertNotEqual(choice(0).label, changed)
        XCTAssertTrue(save.isEnabled)
        shot("102-tetradic-wheel")
        tap("color-Palettes")
        checkPalette()
        tap("custom-swatch-FF4B3E")
        tap("color-done")
        verifyCanvas("FF4B3E")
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

    func testBrushStudioTouchPracticeAndPerTipRecall() {
        launch()
        tap("gallery-add")
        tap("preset-Square")
        verifyCanvas("1 layers, 0 strokes")
        tap("desk-brush")
        tap("brush-group-Inking")
        tap("brush-Brush script")
        tap("desk-brush")
        tap("brush-open-studio")

        func expectPad(_ count: Int, on requested: XCUIElement? = nil,
                       file: StaticString = #filePath, line: UInt = #line) {
            let canvas = requested ?? element("brush-practice")
            XCTAssertTrue(canvas.waitForExistence(timeout: 6), file: file, line: line)
            let expected = NSPredicate(format: "value CONTAINS %@", "\(count) strokes")
            let state = XCTNSPredicateExpectation(predicate: expected, object: canvas)
            XCTAssertEqual(XCTWaiter.wait(for: [state], timeout: 5), .completed,
                           "Expected \(count) strokes on \(canvas.identifier), saw \(canvas.value ?? "missing") in \(canvas.frame)",
                           file: file, line: line)
        }

        func adjust(_ id: String, to value: CGFloat) -> String {
            let slider = element(id)
            XCTAssertTrue(slider.waitForExistence(timeout: 5))
            let readout = element(id + "-readout")
            let before = readout.label
            slider.adjust(toNormalizedSliderPosition: value)
            XCTAssertNotEqual(readout.label, before)
            return readout.label
        }

        let practice = element("brush-practice")
        expectPad(0)
        XCTAssertEqual(element("brush-name").label, "Brush script")
        // The simulator changes the control and verifies its persistence.
        // Physical pressure sensitivity can only be assessed with a Pencil.
        let pressure = adjust("brush-firmness", to: 0.22)
        let taper = adjust("brush-taper", to: 0.88)
        shot("065-response-controls")
        tap("Stroke")
        let width = adjust("brush-size", to: 0.71)
        let alpha = adjust("brush-flow", to: 0.62)
        let smoothing = adjust("brush-smoothing", to: 0.56)

        func compare(_ canvas: XCUIElement, x: Double, span: Double) {
            func at(_ dx: Double, _ dy: Double) -> XCUICoordinate {
                canvas.coordinate(withNormalizedOffset: CGVector(dx: dx, dy: dy))
            }
            XCTAssertTrue(canvas.isHittable)
            at(x, 0.50).tap()
            expectPad(1, on: canvas)
            at(x + 0.12, 0.5 - span).press(forDuration: 0.09, thenDragTo: at(0.80, 0.48),
                                           withVelocity: .fast, thenHoldForDuration: 0.04)
            expectPad(2, on: canvas)
            at(x + 0.12, 0.5 + span).press(forDuration: 0.09, thenDragTo: at(0.80, 0.54),
                                           withVelocity: .slow, thenHoldForDuration: 0.04)
            expectPad(3, on: canvas)
        }
        compare(practice, x: 0.17, span: 0.26)
        shot("066-practice-strokes")
        tap("pad-undo")
        expectPad(2)
        tap("pad-redo")
        expectPad(3)
        tap("pad-clear")
        expectPad(0)
        tap("brush-save")
        XCTAssertTrue(element("brush-save").waitForNonExistence(timeout: 6))
        XCTAssertTrue(element("brush-open-studio").waitForNonExistence(timeout: 6))
        verifyCanvas("1 layers, 0 strokes")
        compare(element("paint-canvas"), x: 0.22, span: 0.135)
        verifyCanvas("1 layers, 3 strokes, brush")
        tap("desk-brush")
        tap("brush-group-Sketching")
        tap("brush-Graphite")
        stroke(CGVector(dx: 0.30, dy: 0.67), CGVector(dx: 0.70, dy: 0.63))
        verifyCanvas("1 layers, 4 strokes, brush")
        shot("067-script-and-graphite")
        tap("desk-gallery")
        XCTAssertTrue(element("art-Untitled Artwork").waitForExistence(timeout: 8))
        app.terminate()
        launch(fresh: false)
        tap("art-Untitled Artwork")
        verifyCanvas("1 layers, 4 strokes, brush")
        tap("desk-brush")
        tap("brush-group-Inking")
        tap("brush-Brush script")
        tap("desk-brush")
        tap("brush-open-studio")
        expectPad(0)
        XCTAssertEqual(element("brush-firmness-readout").label, pressure)
        XCTAssertEqual(element("brush-taper-readout").label, taper)
        tap("brush-reset")
        XCTAssertNotEqual(element("brush-taper-readout").label, taper)
        tap("brush-cancel")
        tap("brush-open-studio")
        expectPad(0)
        XCTAssertEqual(element("brush-taper-readout").label, taper)
        tap("Stroke")
        XCTAssertEqual(element("brush-size-readout").label, width)
        XCTAssertEqual(element("brush-flow-readout").label, alpha)
        XCTAssertEqual(element("brush-smoothing-readout").label, smoothing)
        shot("068-reopened-brush")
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
        // On a compact panel a short slider drag can end inside its
        // thumb. Select precise tolerances from the same menu artists use.
        let threshold = element("fill-threshold")
        let levels = element("fill-threshold-presets")
        func chooseTolerance(from prior: Int, to next: Int, line: UInt = #line) {
            XCTAssertTrue(threshold.waitForExistence(timeout: 5), line: line)
            XCTAssertTrue(levels.wait(for: \.label, toEqual: "Fill threshold \(prior)%", timeout: 5), line: line)
            let earlier = threshold.value as? String
            XCTAssertNotNil(earlier, line: line)
            levels.tap()
            tap("\(next)%", line: line)
            XCTAssertTrue(levels.wait(for: \.label, toEqual: "Fill threshold \(next)%", timeout: 5), line: line)
            let current = threshold.value as? String
            XCTAssertNotNil(current, line: line)
            XCTAssertNotEqual(current, earlier, line: line)
        }
        chooseTolerance(from: 5, to: 10)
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

        // Restore the original fill, change it by a smaller amount than
        // the tolerance, then sample both sides of the same boundary.
        tap("rail-redo")
        verifyCanvas("0 strokes, brush")
        let originalRGB = Int(color, radix: 16) ?? 0
        let originalBlue = originalRGB & 255
        let changedBlue = originalBlue <= 239 ? originalBlue + 12 : originalBlue - 12
        let replacement = String(format: "%06X", (originalRGB & 0xFFFF00) | changedBlue)
        tap("desk-colors")
        tap("color-Value")
        tap("hex-edit")
        let field = tap("hex-entry")
        field.typeText("GQ")
        XCTAssertFalse(element("hex-apply").isEnabled)
        shot("069-invalid-color")
        tap("hex-clear")
        field.tap()
        field.typeText(replacement)
        XCTAssertTrue(element("hex-apply").isEnabled)
        XCTAssertEqual(element("hex-preview").label, "#" + replacement)
        shot("070-near-replacement")
        tap("hex-apply")
        XCTAssertTrue(hex.waitForExistence(timeout: 5))
        XCTAssertEqual(hex.label, "#" + replacement)
        // Reopening the panel after undo and redo must retain the setting.
        chooseTolerance(from: 10, to: 20)
        tap("color-drop")
        verifyCanvas("0 strokes, drop")
        at(0.52,0.49).tap()
        verifyCanvas("0 strokes, brush")

        func insideBlue() -> Int {
            tap("rail-sample")
            verifyCanvas("0 strokes, sample")
            at(0.52,0.49).tap()
            verifyCanvas("0 strokes, brush")
            let sampled = (page.value as? String)?.split(separator: " ").last.map(String.init) ?? ""
            XCTAssertEqual(sampled.count, 6)
            return (Int(sampled, radix: 16) ?? 0) & 255
        }
        XCTAssertLessThanOrEqual(abs(insideBlue() - changedBlue), 3)
        tap("desk-colors")
        tap("color-Value")
        shot("071-sampled-replacement")
        tap("color-done")
        tap("rail-sample")
        verifyCanvas("sample")
        at(0.80,0.5).tap()
        verifyCanvas("0 strokes, brush")
        verifyCanvas("FFFFFF")
        tap("rail-undo")
        XCTAssertLessThanOrEqual(abs(insideBlue() - originalBlue), 1)
        tap("desk-colors")
        tap("color-Value")
        shot("072-original-pixels")
        tap("color-done")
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

    private func layerValue(_ name: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        let item = element("layer-"+name)
        XCTAssertTrue(item.waitForExistence(timeout:6),file:file,line:line)
        return item.value as? String ?? ""
    }

    func testLayerOpacityLockOrderAndPersistence() {
        launch()
        tap("art-Golden hour")
        verifyCanvas("3 layers, 0 strokes")
        tap("desk-layers")
        tap("options-Details")
        let opacity = element("layer-opacity")
        XCTAssertTrue(opacity.waitForExistence(timeout:5))
        let original = layerValue("Details")
        opacity.adjust(toNormalizedSliderPosition:0.56)
        XCTAssertNotEqual(layerValue("Details"),original)
        tap("layer-blend")
        tap("Multiply")
        XCTAssertTrue(layerValue("Details").contains("Multiply"))
        shot("044-layer-opacity")
        tap("Lock")
        XCTAssertTrue(layerValue("Details").contains("Locked"))
        XCTAssertFalse(opacity.isEnabled)
        XCTAssertFalse(element("Move down").isEnabled)
        shot("045-locked-layer")
        tap("desk-layers")
        stroke(CGVector(dx:0.29,dy:0.47),CGVector(dx:0.69,dy:0.52))
        verifyCanvas("3 layers, 0 strokes")
        tap("desk-layers")
        tap("visibility-Details")
        XCTAssertTrue(layerValue("Details").contains("Hidden"))
        tap("options-Golden hour")
        tap("Duplicate")
        XCTAssertTrue(layerValue("Golden hour copy").hasPrefix("3 of 4"))
        tap("options-Golden hour copy")
        tap("Move up")
        let protected = layerValue("Details")
        XCTAssertTrue(layerValue("Golden hour copy").hasPrefix("4 of 4"))
        XCTAssertTrue(protected.hasPrefix("3 of 4, Multiply"))
        XCTAssertTrue(protected.contains("Hidden, Locked"))
        shot("046-reordered-stack")
        tap("desk-layers")
        stroke(CGVector(dx:0.29,dy:0.51),CGVector(dx:0.71,dy:0.46))
        verifyCanvas("4 layers, 1 strokes")
        tap("desk-gallery")
        XCTAssertTrue(element("art-Golden hour").waitForExistence(timeout:7))
        app.terminate()
        launch(fresh:false)
        tap("art-Golden hour")
        verifyCanvas("4 layers, 1 strokes")
        tap("desk-layers")
        XCTAssertEqual(layerValue("Details"),protected)
        XCTAssertTrue(layerValue("Golden hour copy").hasPrefix("4 of 4"))
        tap("options-Details")
        XCTAssertFalse(element("layer-opacity").isEnabled)
        shot("047-restored-stack")
        tap("Unlock")
        tap("visibility-Details")
        XCTAssertTrue(element("layer-opacity").isEnabled)
        tap("desk-layers")
        stroke(CGVector(dx:0.34,dy:0.46),CGVector(dx:0.65,dy:0.56))
        verifyCanvas("4 layers, 2 strokes")
        tap("rail-undo")
        verifyCanvas("4 layers, 1 strokes")
    }

    private func verifyExport(_ expected: String, file: StaticString = #filePath, line: UInt = #line) {
        let item = element("export-properties")
        let matching = NSPredicate(format:"exists == YES AND label == %@",expected)
        let ready = XCTNSPredicateExpectation(predicate:matching,object:item)
        XCTAssertEqual(XCTWaiter.wait(for:[ready],timeout:12),.completed,
                       "Expected encoded file \(expected)",file:file,line:line)
        XCTAssertTrue(element("export-files").isEnabled,file:file,line:line)
    }

    func testTransparentExportAndCancel() {
        launch()
        tap("gallery-add")
        tap("preset-Square")
        verifyCanvas("1 layers, 0 strokes")
        stroke(CGVector(dx:0.26,dy:0.43),CGVector(dx:0.69,dy:0.57))
        verifyCanvas("1 layers, 1 strokes")
        tap("desk-layers")
        tap("layer-background")
        XCTAssertEqual(element("layer-background").value as? String,"Transparent")
        shot("048-transparent-canvas")
        tap("desk-layers")
        tap("desk-actions")
        tap("actions-Share")
        tap("action-Share artwork")
        verifyExport("PNG · 2048 × 2048 px · RGBA")
        shot("049-png-alpha")
        tap("JPEG")
        verifyExport("JPEG · 2048 × 2048 px · RGB")
        shot("050-jpeg-matte")
        tap("PDF")
        verifyExport("PDF · 1 page · 300 DPI")
        shot("051-print-preview")
        tap("PNG")
        verifyExport("PNG · 2048 × 2048 px · RGBA")
        tap("export-done")
        verifyCanvas("1 layers, 1 strokes")
        tap("desk-gallery")
        XCTAssertTrue(element("art-Untitled Artwork").waitForExistence(timeout:7))
        app.terminate()
        launch(fresh:false)
        tap("art-Untitled Artwork")
        verifyCanvas("1 layers, 1 strokes")
        tap("desk-layers")
        XCTAssertEqual(element("layer-background").value as? String,"Transparent")
        shot("052-reopened-alpha")
    }

    private func setCanvasWidth(_ digits: String) {
        let clear = tap("canvas-width-clear")
        XCTAssertFalse(clear.isEnabled)
        let width = app.textFields["canvas-width"].firstMatch
        XCTAssertTrue(width.waitForExistence(timeout: 5))
        width.tap()
        width.typeText(digits)
        XCTAssertEqual(width.value as? String, digits)
        XCTAssertTrue(clear.isEnabled)
        let close = element("canvas-done")
        if close.waitForExistence(timeout: 2), close.isHittable { close.tap() }
    }

    func testCustomCanvasSizePresetAndGalleryOrder() {
        launch()
        tap("gallery-add")
        tap("canvas-custom")
        setCanvasWidth("8192")
        XCTAssertTrue(element("canvas-limit").waitForExistence(timeout:4))
        XCTAssertFalse(element("canvas-create").isEnabled)
        shot("053-invalid-dimensions")
        tap("canvas-cancel")
        XCTAssertTrue(element("art-Golden hour").waitForExistence(timeout:6))
        tap("gallery-add")
        tap("canvas-custom")
        let save = app.switches["canvas-save-preset"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout:8))
        save.coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap()
        XCTAssertEqual(save.value as? String,"1")
        tap("canvas-title").typeText("Card")
        setCanvasWidth("1280")
        tap("canvas-rotate")
        XCTAssertEqual(element("canvas-dimensions").label,"2048 × 1280 px")
        XCTAssertTrue(element("canvas-create").isEnabled)
        shot("054-custom-landscape")
        tap("canvas-create")
        verifyCanvas("1 layers, 0 strokes")
        stroke(CGVector(dx:0.24,dy:0.48),CGVector(dx:0.7,dy:0.52))
        verifyCanvas("1 layers, 1 strokes")
        tap("desk-gallery")
        XCTAssertTrue(element("art-Card").waitForExistence(timeout:7))
        XCTAssertEqual(element("art-Card").value as? String,"2048 × 1280 pixels")
        tap("rename-Card")
        let name = app.alerts.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout:6))
        name.coordinate(withNormalizedOffset:CGVector(dx:0.8,dy:0.5)).tap()
        name.typeText(String(repeating:XCUIKeyboardKey.delete.rawValue,count:5)+"Dawn")
        app.alerts.buttons["Rename"].tap()
        XCTAssertTrue(element("art-Dawn").waitForExistence(timeout:7))
        shot("055-renamed-artwork")
        tap("gallery-select")
        tap("art-Dawn")
        tap("gallery-duplicate")
        let copy = element("art-Dawn copy")
        let original = element("art-Dawn")
        XCTAssertTrue(copy.waitForExistence(timeout:6))
        XCTAssertLessThan(copy.frame.midX,original.frame.midX)
        copy.press(forDuration:1.1)
        tap("Move later")
        shot("056-reordered-copy")
        XCTAssertLessThan(original.frame.midX,copy.frame.midX)
        tap("art-Dawn copy")
        verifyCanvas("1 layers, 1 strokes")
        stroke(CGVector(dx:0.28,dy:0.53),CGVector(dx:0.69,dy:0.47))
        verifyCanvas("1 layers, 2 strokes")
        tap("desk-gallery")
        XCTAssertTrue(original.waitForExistence(timeout:7))
        app.terminate()
        launch(fresh:false)
        XCTAssertTrue(copy.waitForExistence(timeout:6))
        XCTAssertLessThan(original.frame.midX,copy.frame.midX)
        XCTAssertEqual(copy.value as? String,original.value as? String)
        shot("057-independent-copy")
        tap("art-Dawn")
        verifyCanvas("1 layers, 1 strokes")
        tap("desk-gallery")
        tap("gallery-add")
        XCTAssertTrue(element("preset-Card").waitForExistence(timeout:5))
        shot("058-saved-preset")
        tap("preset-Card")
        verifyCanvas("1 layers, 0 strokes")
        tap("desk-gallery")
        XCTAssertTrue(element("art-Card").waitForExistence(timeout:7))
        XCTAssertEqual(element("art-Card").value as? String,"2048 × 1280 pixels")
        XCTAssertTrue(original.exists && copy.exists)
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

    func testSelectionAdjustmentCompareUndoAndBranch() {
        launch()
        tap("gallery-add")
        tap("preset-Square")
        verifyCanvas("0 strokes, brush")
        let canvas = element("paint-canvas")
        func at(_ x: Double, _ y: Double) -> XCUICoordinate {
            canvas.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
        }
        func sample(_ x: Double, _ y: Double) -> String {
            tap("rail-sample")
            verifyCanvas("0 strokes, sample")
            at(x, y).tap()
            verifyCanvas("0 strokes, brush")
            let hex = (canvas.value as? String)?.split(separator: " ").last.map(String.init) ?? ""
            XCTAssertEqual(hex.count, 6)
            return hex
        }
        func beginAdjustment() {
            tap("desk-selection")
            stroke(CGVector(dx: 0.31, dy: 0.40), CGVector(dx: 0.66, dy: 0.52))
            XCTAssertTrue(element("Copy").isEnabled)
            tap("desk-adjustments")
            tap("adjust-Monochrome")
            let scope = element("tone-scope")
            XCTAssertTrue(scope.waitForExistence(timeout: 5))
            XCTAssertEqual(scope.label, "Selection")
            verifyCanvas("0 strokes, select")
        }

        tap("desk-colors")
        tap("swatch-008375")
        tap("color-drop")
        verifyCanvas("0 strokes, drop")
        at(0.5, 0.47).tap()
        verifyCanvas("0 strokes, brush")
        let original = sample(0.5, 0.47)
        XCTAssertNotEqual(original, "FFFFFF")
        beginAdjustment()
        // Trying to draw while comparing must leave the pending mask alone.
        stroke(CGVector(dx: 0.35, dy: 0.44), CGVector(dx: 0.71, dy: 0.49))
        verifyCanvas("0 strokes, select")
        shot("059-selected-monochrome")
        tap("tone-compare")
        XCTAssertEqual(element("tone-compare").label, "Show preview")
        shot("060-before-adjusting")
        tap("tone-compare")
        tap("tone-reset")
        XCTAssertFalse(element("tone-compare").isEnabled)
        tap("Light")
        let brightness = element("studio-slider-Brightness")
        XCTAssertTrue(brightness.waitForExistence(timeout: 5))
        brightness.adjust(toNormalizedSliderPosition: 0.74)
        XCTAssertTrue(element("tone-compare").isEnabled)
        shot("061-light-preview")
        tap("tone-cancel")
        verifyCanvas("0 strokes, brush")
        XCTAssertEqual(sample(0.5, 0.47), original)
        XCTAssertFalse(element("rail-redo").isEnabled)

        beginAdjustment()
        tap("tone-apply")
        verifyCanvas("0 strokes, brush")
        let gray = sample(0.5, 0.47)
        XCTAssertNotEqual(gray, original)
        let rgb = Int(gray, radix: 16) ?? 0
        let channels = [rgb >> 16, (rgb >> 8) & 255, rgb & 255]
        XCTAssertLessThanOrEqual((channels.max() ?? 255) - (channels.min() ?? 0), 5)
        XCTAssertEqual(sample(0.73, 0.47), original)
        XCTAssertEqual(sample(0.5, 0.58), original)
        shot("062-applied-inside")
        tap("rail-undo")
        XCTAssertEqual(sample(0.5, 0.47), original)
        tap("rail-undo")
        XCTAssertEqual(sample(0.5, 0.47), "FFFFFF")
        tap("rail-redo")
        tap("rail-redo")
        XCTAssertEqual(sample(0.5, 0.47), gray)
        shot("063-repeated-correction")
        tap("rail-undo")
        stroke(CGVector(dx: 0.31, dy: 0.43), CGVector(dx: 0.69, dy: 0.52))
        verifyCanvas("1 strokes, brush")
        XCTAssertFalse(element("rail-redo").isEnabled)
        shot("064-new-branch")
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

// The tablet journey stays in its own case so phone and iPad recordings can
// be selected independently without treating a phone rotation as an iPad.
extension OpenProcreateUITests {
    @MainActor
    func testIPadLandscapePaintingStudioAndReopen() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else {
            throw XCTSkip("This landscape painting walkthrough needs an iPad.")
        }
        let previous = XCUIDevice.shared.orientation
        defer { XCUIDevice.shared.orientation = previous == .unknown ? .portrait : previous }

        func openStudio(fresh: Bool) {
            launch(fresh: fresh)
            XCUIDevice.shared.orientation = .landscapeLeft
            let deadline = Date().addingTimeInterval(8)
            while app.frame.width <= app.frame.height && Date() < deadline {
                Thread.sleep(forTimeInterval: 0.12)
            }
            XCTAssertGreaterThan(app.frame.width, app.frame.height)
            XCTAssertTrue(element("art-Golden hour").waitForExistence(timeout: 8))
        }

        func present(_ name: String, line: UInt = #line) -> XCUIElement {
            let item = element(name)
            XCTAssertTrue(item.waitForExistence(timeout: 7), "Missing \(name)", line: line)
            return item
        }

        // Use canvas coordinates to follow the foreground boat at 69%, 79%.
        // Artwork is 1600 x 1200 and may be letterboxed on a wider iPad.
        func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            let canvas = element("paint-canvas")
            let bounds = canvas.frame.size
            let width = min(bounds.width, bounds.height * 4 / 3)
            let height = width * 3 / 4
            return canvas.coordinate(withNormalizedOffset: CGVector(
                dx: 0.5 + (x - 0.5) * width / bounds.width,
                dy: 0.5 + (y - 0.5) * height / bounds.height
            ))
        }

        func mark(_ x: CGFloat, _ y: CGFloat, _ xx: CGFloat, _ yy: CGFloat) {
            point(x, y).press(forDuration: 0.09, thenDragTo: point(xx, yy),
                              withVelocity: .slow, thenHoldForDuration: 0.04)
        }

        func sampleSky() -> String {
            tap("rail-sample")
            verifyCanvas("3 strokes, sample")
            point(0.50, 0.08).tap()
            verifyCanvas("3 strokes, brush")
            let value = element("paint-canvas").value as? String ?? ""
            let hex = String(value.split(separator: " ").last ?? "")
            XCTAssertEqual(hex.count, 6)
            return hex
        }

        func practiceCount(_ count: Int, line: UInt = #line) {
            let pad = present("brush-practice", line: line)
            let value = NSPredicate(format: "value CONTAINS %@", "\(count) strokes")
            let waiting = XCTNSPredicateExpectation(predicate: value, object: pad)
            XCTAssertEqual(XCTWaiter.wait(for: [waiting], timeout: 6), .completed,
                           "Drawing pad reported \(pad.value ?? "missing")", line: line)
        }

        func adjust(_ id: String, _ amount: CGFloat, line: UInt = #line) -> String {
            let slider = present(id, line: line)
            let readout = present(id + "-readout", line: line)
            let original = readout.label
            slider.adjust(toNormalizedSliderPosition: amount)
            XCTAssertNotEqual(readout.label, original, line: line)
            return readout.label
        }

        openStudio(fresh: true)
        XCTAssertEqual(element("art-Golden hour").value as? String, "1600 × 1200 pixels")
        shot("073-pad-gallery")
        tap("art-Golden hour")
        verifyCanvas("3 layers, 0 strokes, brush")
        shot("074-pad-cove")

        // Tear off the color panel, choose a second color, and verify that
        // its compact position is remembered while the artist switches tools.
        tap("desk-colors")
        tap("swatch-FF4B3E")
        let handle = present("palette-grip")
        let dock = handle.frame
        XCTAssertEqual(handle.value as? String, "Docked")
        let start = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let target = handle.coordinate(withNormalizedOffset: CGVector(dx: -0.80, dy: 2.90))
        start.press(forDuration: 0.10, thenDragTo: target)
        XCTAssertTrue(element("palette-dock").waitForExistence(timeout: 5))
        XCTAssertEqual(handle.value as? String, "Floating")
        let floating = handle.frame
        XCTAssertLessThan(floating.midX, dock.midX - 60)
        XCTAssertGreaterThan(floating.midY, dock.midY + 20)
        shot("075-pad-floating-disc")
        tap("color-Palettes")
        tap("swatch-FFFAE6")
        tap("save-swatch")
        shot("076-pad-saved-cream")
        tap("color-done")
        verifyCanvas("FFFAE6")

        tap("desk-brush")
        tap("brush-group-All tips")
        tap("brush-Dry gouache")
        tap("desk-brush")
        XCTAssertTrue(present("brush-Dry gouache").isSelected)
        shot("077-pad-gouache-library")
        tap("brush-open-studio")
        practiceCount(0)
        let pad = present("brush-practice")
        XCTAssertGreaterThan(pad.frame.width, 270)
        XCTAssertEqual(present("brush-name").label, "Dry gouache")
        let pressure = adjust("brush-firmness", 0.18)
        let taper = adjust("brush-taper", 0.89)
        let nib = "Harbor foam"
        func scratch(_ y: CGFloat, _ velocity: XCUIGestureVelocity) {
            let a = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: y))
            let b = pad.coordinate(withNormalizedOffset: CGVector(dx: 0.84, dy: y - 0.13))
            a.press(forDuration: 0.1, thenDragTo: b, withVelocity: velocity, thenHoldForDuration: 0.04)
        }
        scratch(0.34, .slow)
        practiceCount(1)
        scratch(0.52, .fast)
        practiceCount(2)
        shot("078-pad-response")
        tap("brush-mode-Stroke")
        let width = adjust("brush-size", 0.10)
        let flow = adjust("brush-flow", 0.65)
        let smoothing = adjust("brush-smoothing", 0.79)
        scratch(0.71, .slow)
        practiceCount(3)
        tap("pad-undo")
        practiceCount(2)
        tap("pad-redo")
        practiceCount(3)
        shot("079-pad-practice")
        tap("brush-save-copy")
        XCTAssertFalse(present("saved-brush-commit").isEnabled)
        tap("saved-brush-name").typeText(nib)
        tap("saved-brush-commit")
        XCTAssertEqual(present("brush-saved-name").label, nib)
        shot("080-pad-named-tip")
        tap("brush-save")
        XCTAssertTrue(element("brush-open-studio").waitForNonExistence(timeout: 6))
        verifyCanvas("3 layers, 0 strokes, brush")

        tap("desk-layers")
        tap("layer-add")
        XCTAssertEqual(layerValue("Layer 4"), "4 of 4, Normal, 100%")
        tap("desk-layers")
        tap("desk-colors")
        XCTAssertTrue(handle.waitForExistence(timeout: 6))
        XCTAssertEqual(handle.frame.midX, floating.midX, accuracy: 2)
        XCTAssertEqual(handle.frame.midY, floating.midY, accuracy: 2)
        tap("color-Disc")
        // Three short highlights on the water, while the wheel is floating.
        mark(0.625, 0.806, 0.465, 0.830)
        verifyCanvas("4 layers, 1 strokes, brush")
        mark(0.641, 0.819, 0.539, 0.845)
        verifyCanvas("4 layers, 2 strokes, brush")
        mark(0.517, 0.848, 0.446, 0.858)
        verifyCanvas("4 layers, 3 strokes, brush")
        XCTAssertTrue(handle.exists)
        shot("081-pad-wake")
        tap("palette-dock")
        XCTAssertEqual(handle.value as? String, "Docked")
        XCTAssertEqual(handle.frame.midX, dock.midX, accuracy: 2)
        tap("color-done")

        tap("desk-smudge")
        mark(0.536, 0.812, 0.596, 0.860)
        verifyCanvas("4 layers, 0 strokes, smudge")
        shot("082-pad-blended-wake")
        tap("rail-undo")
        verifyCanvas("4 layers, 3 strokes")
        tap("desk-eraser")
        mark(0.495, 0.806, 0.525, 0.881)
        verifyCanvas("4 layers, 4 strokes, eraser")
        shot("083-pad-erased-wake")
        tap("rail-undo")
        verifyCanvas("4 layers, 3 strokes")
        tap("desk-brush")
        verifyCanvas("4 layers, 3 strokes, brush")

        tap("desk-layers")
        tap("options-Layer 4")
        present("layer-opacity").adjust(toNormalizedSliderPosition: 0.56)
        XCTAssertNotEqual(layerValue("Layer 4"), "4 of 4, Normal, 100%")
        tap("layer-blend")
        tap("Screen")
        let wake = layerValue("Layer 4")
        XCTAssertTrue(wake.hasPrefix("4 of 4, Screen"), wake)
        shot("084-pad-layer-options")
        tap("options-Layer 4")
        tap("visibility-Layer 4")
        XCTAssertTrue(layerValue("Layer 4").contains("Hidden"))
        tap("visibility-Layer 4")
        XCTAssertEqual(layerValue("Layer 4"), wake)
        tap("layer-Ground")
        XCTAssertTrue(present("layer-Ground").isSelected)
        shot("085-pad-planes")
        tap("desk-layers")
        let originalSky = sampleSky()

        tap("desk-adjustments")
        tap("adjust-Hue, Saturation, Brightness")
        XCTAssertEqual(present("tone-scope").label, "Layer")
        present("studio-slider-Hue").adjust(toNormalizedSliderPosition: 0.83)
        XCTAssertTrue(element("tone-compare").isEnabled)
        shot("086-pad-evening-preview")
        tap("tone-compare")
        XCTAssertEqual(element("tone-compare").label, "Show preview")
        shot("087-pad-compare-sky")
        tap("tone-compare")
        tap("tone-apply")
        verifyCanvas("4 layers, 3 strokes, brush")
        let eveningSky = sampleSky()
        XCTAssertNotEqual(eveningSky, originalSky)
        tap("rail-undo")
        XCTAssertEqual(sampleSky(), originalSky)
        tap("rail-redo")
        XCTAssertEqual(sampleSky(), eveningSky)
        shot("088-pad-reapplied-sky")

        // Copy the sailboat from its own plane to a new editable layer.
        tap("desk-layers")
        tap("layer-Golden hour")
        XCTAssertTrue(present("layer-Golden hour").isSelected)
        tap("desk-layers")
        tap("desk-selection")
        mark(0.597, 0.546, 0.798, 0.824)
        XCTAssertTrue(present("Copy").isEnabled)
        shot("089-pad-sailboat-region")
        tap("Copy")
        verifyCanvas("5 layers, 3 strokes, brush")
        tap("desk-transform")
        mark(0.697, 0.684, 0.437, 0.748)
        tap("Flip H")
        present("studio-slider-Size").adjust(toNormalizedSliderPosition: 0.14)
        shot("090-pad-transformed-boat")
        tap("Apply")
        verifyCanvas("5 layers, 3 strokes, brush")
        tap("desk-layers")
        XCTAssertTrue(layerValue("From selection").hasPrefix("3 of 5"))
        XCTAssertTrue(layerValue("Layer 4").hasPrefix("5 of 5, Screen"))
        shot("091-pad-transformed-layer")
        tap("desk-layers")
        tap("rail-undo")
        tap("rail-undo")
        verifyCanvas("4 layers, 3 strokes")
        tap("rail-redo")
        tap("rail-redo")
        verifyCanvas("5 layers, 3 strokes")

        tap("desk-brush")
        tap("brush-group-Sketching")
        tap("brush-Graphite")
        tap("desk-gallery")
        XCTAssertTrue(element("art-Golden hour").waitForExistence(timeout: 8))
        app.terminate()
        openStudio(fresh: false)
        tap("art-Golden hour")
        verifyCanvas("5 layers, 3 strokes, brush")
        XCTAssertEqual(sampleSky(), eveningSky)
        tap("desk-layers")
        XCTAssertTrue(layerValue("From selection").hasPrefix("3 of 5"))
        XCTAssertEqual(layerValue("Layer 4"), wake.replacingOccurrences(of: "4 of 4", with: "5 of 5"))
        tap("desk-layers")
        shot("092-pad-reopened-cove")
        tap("desk-brush")
        tap("brush-group-My brushes")
        let stored = present("saved-brush-" + nib)
        XCTAssertFalse(stored.isSelected)
        XCTAssertEqual(stored.value as? String, "Dry gouache")
        shot("093-pad-my-brushes")
        stored.tap()
        tap("desk-brush")
        tap("brush-open-studio")
        practiceCount(0)
        XCTAssertEqual(present("brush-name").label, "Dry gouache")
        XCTAssertEqual(present("brush-firmness-readout").label, pressure)
        XCTAssertEqual(present("brush-taper-readout").label, taper)
        tap("brush-mode-Stroke")
        XCTAssertEqual(present("brush-size-readout").label, width)
        XCTAssertEqual(present("brush-flow-readout").label, flow)
        XCTAssertEqual(present("brush-smoothing-readout").label, smoothing)
        shot("094-pad-recovered-settings")
        tap("brush-save")
        verifyCanvas("5 layers, 3 strokes")
        tap("desk-actions")
        tap("actions-Share")
        tap("action-Share artwork")
        tap("JPEG")
        verifyExport("JPEG · 1600 × 1200 px · RGB")
        shot("095-pad-jpeg-preview")
        tap("PDF")
        verifyExport("PDF · 1 page · 300 DPI")
        shot("096-pad-print-preview")
        tap("export-done")
        verifyCanvas("5 layers, 3 strokes")
    }
}
