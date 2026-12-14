import XCTest

final class OpenMuseUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(fresh: Bool = true) {
        app.launchArguments = ["-checkpoints","-outbox","-AppleLanguages","(en)","-AppleLocale","en_US"]
        if fresh { app.launchArguments.append("-fresh") }
        app.launch()
        XCTAssertTrue(element("outbox-add").waitForExistence(timeout:20))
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
        Thread.sleep(forTimeInterval:0.5)
        let attachment = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        attachment.name = "muse-\(name)--at-\(Int64(Date().timeIntervalSince1970*1000))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testQuickSendToInbox() {
        launch()
        XCTAssertTrue(element("outbox-Finches of the coast").waitForExistence(timeout:8))
        shot("001-outbox")
        tap("outbox-add")
        XCTAssertTrue(element("capture-Scan Doc").waitForExistence(timeout:6))
        shot("003-quick-send")
        tap("capture-Text")
        let note = "Compare the shape of each bill."
        tap("outbox-draft").typeText(note)
        shot("004-writing")
        tap("outbox-send")
        XCTAssertTrue(element("outbox-"+note).waitForExistence(timeout:8))
        shot("005-delivered")
        tap("muse-boards")
        tap("board-Inbox")
        XCTAssertTrue(element("result-"+note).waitForExistence(timeout:6))
        shot("006-inbox")
        tap("result-"+note)
        XCTAssertTrue(element("card-"+note).waitForExistence(timeout:7))
        shot("007-placed-card")
        app.terminate()
        launch(fresh:false)
        tap("muse-boards")
        tap("board-Search")
        let query = app.searchFields.firstMatch
        XCTAssertTrue(query.waitForExistence(timeout:7))
        query.tap()
        query.typeText("Compare the shape")
        tap("result-"+note)
        let editor = element("muse-editor")
        XCTAssertTrue(editor.waitForExistence(timeout:7))
        XCTAssertTrue((editor.value as? String)?.contains("each bill") == true)
        shot("008-linked-text")
    }

    func testNestedBoardsInkAndExport() {
        launch()
        tap("muse-boards")
        XCTAssertTrue(element("card-Beaks & seeds").waitForExistence(timeout:8))
        shot("009-home")
        tap("card-Beaks & seeds")
        XCTAssertTrue(element("crumb-Beaks & seeds").waitForExistence(timeout:6))
        shot("010-nested")
        tap("board-New board")
        tap("board-name").typeText("Cove visit")
        tap("board-save")
        XCTAssertTrue(element("crumb-Cove visit").waitForExistence(timeout:8))
        tap("board-Text")
        tap("muse-editor").typeText("Return before sunrise")
        tap("editor-done")
        XCTAssertTrue(element("card-Return before sunrise").waitForExistence(timeout:8))
        shot("011-note")
        tap("board-Pen")
        let surface = element("board-ink")
        XCTAssertTrue(surface.waitForExistence(timeout:6))
        let a = surface.coordinate(withNormalizedOffset:CGVector(dx:0.25,dy:0.43))
        let b = surface.coordinate(withNormalizedOffset:CGVector(dx:0.7,dy:0.53))
        a.press(forDuration:0.1,thenDragTo:b)
        shot("012-ink")
        tap("board-Undo")
        XCTAssertTrue(element("board-Redo").isEnabled)
        tap("board-Redo")
        tap("board-Pen")
        tap("board-options")
        tap("Export")
        XCTAssertTrue(element("board-share").waitForExistence(timeout:9))
        shot("013-export")
        tap("PNG")
        XCTAssertTrue(element("board-share").waitForExistence(timeout:8))
        tap("board-export-done")
        tap("board-Back")
        XCTAssertTrue(element("card-Cove visit").waitForExistence(timeout:8))
        shot("014-parent")
        app.terminate()
        launch(fresh:false)
        tap("muse-boards")
        tap("board-Workspace")
        tap("result-Cove visit")
        XCTAssertTrue(element("card-Return before sunrise").waitForExistence(timeout:10))
        shot("015-relaunch")
    }

    private func enabled(_ identifier: String, shouldChange: Bool,
                         file: StaticString = #filePath, line: UInt = #line) {
        let control = app.switches[identifier].firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 6), file: file, line: line)
        if shouldChange {
            XCTAssertEqual(control.value as? String, "0", file: file, line: line)
            // A SwiftUI form can expose a switch as its whole row. Aim at
            // the trailing thumb even if its label occupies most of the row.
            let x = control.frame.width > 90 ? 1 - 27 / control.frame.width : 0.5
            control.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
        }
        let state = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '1'"), object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [state], timeout: 4), .completed,
                       "\(identifier) should be enabled", file: file, line: line)
    }

    func testDuplicateBoardAndKeepOriginal() {
        launch()
        tap("muse-boards")
        tap("card-Beaks & seeds")
        let original = element("crumb-Beaks & seeds")
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        XCTAssertEqual(original.value as? String, "6 cards")
        tap("board-options")
        tap("Duplicate board")
        let copy = element("crumb-Beaks & seeds copy")
        XCTAssertTrue(copy.waitForExistence(timeout: 8))
        XCTAssertEqual(copy.value as? String, "6 cards")
        XCTAssertTrue(element("card-Field hypothesis").waitForExistence(timeout: 5))
        shot("020-duplicate")
        let note = "Only on the duplicate"
        tap("board-Text")
        tap("muse-editor").typeText(note)
        tap("editor-done")
        XCTAssertTrue(element("card-" + note).waitForExistence(timeout: 8))
        XCTAssertEqual(copy.value as? String, "7 cards")
        shot("021-private-copy")
        tap("board-options")
        tap("Export")
        XCTAssertTrue(element("board-share").waitForExistence(timeout: 10))
        shot("022-copy-export")
        tap("board-export-done")
        app.terminate()
        launch(fresh: false)
        tap("muse-boards")
        tap("board-Workspace")
        tap("result-Beaks & seeds")
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        XCTAssertEqual(original.value as? String, "6 cards")
        XCTAssertTrue(element("card-Field hypothesis").waitForExistence(timeout: 5))
        XCTAssertFalse(element("card-" + note).exists)
        shot("023-original-reopened")
        tap("board-Workspace")
        tap("result-Beaks & seeds copy")
        XCTAssertTrue(copy.waitForExistence(timeout: 8))
        XCTAssertEqual(copy.value as? String, "7 cards")
        XCTAssertTrue(element("card-" + note).waitForExistence(timeout: 7))
        shot("024-copy-reopened")
    }

    func testReadAndPrivacyControls() {
        launch()
        tap("outbox-Finches of the coast")
        XCTAssertTrue(element("reader-done").waitForExistence(timeout:7))
        shot("016-plate")
        tap("reader-done")
        tap("outbox-add")
        tap("capture-Audio Recording")
        XCTAssertTrue(element("memo-record").waitForExistence(timeout:6))
        shot("017-before-permission")
        tap("memo-cancel")
        tap("muse-settings")
        enabled("muse-dark", shouldChange:true)
        enabled("muse-grid", shouldChange:true)
        shot("018-appearance")
        tap("settings-done")
        tap("muse-boards")
        XCTAssertTrue(element("board-Text").waitForExistence(timeout:6))
        shot("019-night-board")
        app.terminate()
        launch(fresh: false)
        tap("muse-settings")
        enabled("muse-dark", shouldChange:false)
        enabled("muse-grid", shouldChange:false)
    }
}
