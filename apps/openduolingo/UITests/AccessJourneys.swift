import XCTest

extension OpenDuolingoUITests {
    private func revealPracticeControl(_ name: String, line: UInt = #line) -> XCUIElement {
        let control = item(name, line: line)
        for _ in 0..<4 where !control.isHittable {
            if control.frame.midY < app.frame.midY { app.swipeDown(velocity: .slow) }
            else { app.swipeUp(velocity: .slow) }
        }
        XCTAssertTrue(control.wait(for: \.isHittable, toEqual: true, timeout: 4), name, line: line)
        return control
    }

    func test12LargeTextAndSilentStudy() {
        launch()
        tap("tab.3")
        let speech = item("speech")
        speech.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertEqual(speech.value as? String, "0")
        app.terminate()

        // App-scoped dynamic type for this launch. Leave the host and
        // simulator accessibility settings untouched.
        launch(["-enrolled", "-UIPreferredContentSizeCategoryName",
                "UICTContentSizeCategoryAccessibilityL"], reset: false)
        beginLesson()
        item("question.0")
        let bread = item("answer.1")
        let coffee = item("answer.0")
        XCTAssertGreaterThan(bread.frame.width, app.frame.width * 0.66)
        XCTAssertEqual(bread.frame.midX, coffee.frame.midX, accuracy: 2)
        XCTAssertLessThanOrEqual(bread.frame.maxY, coffee.frame.minY)
        shot("126-large-text")
        tap("answer.1")
        tap("check")
        item("try.again")
        let study = revealPracticeControl("feedback.study")
        let next = item("continue.answer")
        XCTAssertLessThanOrEqual(study.frame.maxY, next.frame.minY + 2)
        shot("127-readable-correction")
        study.tap()
        revealPracticeControl("guide.speak").tap()
        let silent = revealPracticeControl("guide.silent")
        XCTAssertTrue(silent.label.contains("Speech is off"))
        shot("128-text-alternative")
        tap("guide.close")
        tap("continue.answer")
        item("question.1")
    }
}
