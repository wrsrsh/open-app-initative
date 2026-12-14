import XCTest

@MainActor
final class OpenClaudeUITests: XCTestCase {
    private func launch(_ flags: String...) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--sample-library", UUID().uuidString] + flags
        app.launch()
        return app
    }

    private func capture(_ label: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "claude-" + label + "--at-" + String(Int64(Date().timeIntervalSince1970 * 1000))
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @discardableResult
    private func visible(_ item: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(item.waitForExistence(timeout: 10), item.debugDescription, file: file, line: line)
        return item
    }

    private func tap(_ app: XCUIApplication, _ name: String) {
        visible(app.buttons[name].firstMatch).tap()
    }

    private func enter(_ app: XCUIApplication, _ value: String, _ id: String = "chat.prompt") {
        let item = visible(app.descendants(matching: .any).matching(identifier: id).firstMatch)
        item.tap()
        item.typeText(value)
    }

    private func bottom(_ app: XCUIApplication) {
        if app.buttons["chat.latest"].isHittable { tap(app, "chat.latest") }
    }

    func testWelcomeAndDraft() {
        let app = launch("--intro")
        visible(app.buttons["welcome.profile"])
        capture("006-welcome")
        tap(app, "welcome.profile")
        enter(app, "Alex", "welcome.name")
        capture("001-local-profile")
        if app.buttons["welcome.done"].isHittable { tap(app, "welcome.done") }
        else { visible(app.staticTexts["Independent offline app. Chats stay on this device. No account, email or password required."]).tap() }
        capture("007-keyboard-dismissed")
        tap(app, "welcome.back")
        tap(app, "welcome.demo")
        visible(app.staticTexts["chat.welcome"])
        capture("002-new-chat")
        tap(app, "chat.model")
        visible(app.buttons["model.Local Brief"])
        capture("008-models")
        tap(app, "model.Local Brief")
        enter(app, "Summarize the day\nUse three bullets")
        capture("009-multiline-draft")
        tap(app, "chat.history")
        visible(app.buttons["thread.Untitled"].firstMatch)
        capture("010-draft-history")
        tap(app, "thread.Untitled")
        let prompt = visible(app.descendants(matching: .any).matching(identifier: "chat.prompt").firstMatch)
        XCTAssertTrue((prompt.value as? String)?.contains("Use three bullets") == true)
        XCTAssertTrue(visible(app.buttons["chat.model"]).label.contains("Local Brief"))
        capture("011-restored-draft")
    }

    func testAttachReviewAndRemove() {
        let app = launch()
        tap(app, "chat.plus")
        visible(app.buttons["sample.Workshop notes.md"])
        capture("012-attachment-options")
        tap(app, "sample.Workshop notes.md")
        tap(app, "file.Workshop notes.md")
        visible(app.staticTexts["file.text"])
        capture("013-file-preview")
        tap(app, "file.close")
        tap(app, "chat.plus")
        tap(app, "files.cancel")
        tap(app, "chat.plus")
        tap(app, "sample.large")
        visible(app.alerts.firstMatch)
        capture("014-file-too-large")
        app.alerts.buttons["OK"].tap()
        tap(app, "sample.Reading list.txt")
        capture("015-two-files")
        tap(app, "remove.Workshop notes.md")
        XCTAssertFalse(app.buttons["file.Workshop notes.md"].exists)
        enter(app, "Make flashcards")
        capture("016-selected-file")
        tap(app, "chat.send")
        visible(app.buttons["answer.retry"])
        bottom(app)
        capture("017-study-cards")
        XCTAssertFalse(app.buttons["file.Workshop notes.md"].exists)
    }

    func testStopRetryAndInterruptedRelaunch() {
        let app = launch()
        enter(app, "Make a plan for a weekly photography club")
        tap(app, "chat.send")
        let stop = visible(app.buttons["chat.stop"])
        capture("018-streaming")
        stop.tap()
        visible(app.buttons["answer.retry"])
        capture("019-stopped")
        tap(app, "answer.retry")
        visible(app.buttons["answer.artifact"])
        bottom(app)
        capture("020-retried")
        enter(app, "Make a plan for opening a community garden")
        tap(app, "chat.send")
        visible(app.buttons["chat.stop"])
        app.terminate()
        app.launch()
        visible(app.buttons["answer.retry"])
        bottom(app)
        capture("021-interrupted")
        tap(app, "answer.retry")
        visible(app.buttons["chat.stop"])
        tap(app, "chat.new")
        visible(app.staticTexts["chat.welcome"])
        XCTAssertFalse(app.buttons["answer.retry"].exists)
        capture("022-other-chat")
        tap(app, "chat.history")
        tap(app, "thread.Make a plan for a weekly photography club")
        visible(app.buttons["answer.retry"])
        bottom(app)
        capture("023-completed-in-background")
    }

    func testCodeAndArtifact() {
        let app = launch()
        enter(app, "Make a Python list:\nReview proofs\nConfirm colors\nPrint booklets")
        tap(app, "chat.send")
        visible(app.buttons["answer.retry"])
        let code = visible(app.buttons["answer.copyCode"])
        if !code.isHittable { app.swipeDown() }
        capture("024-markdown-code")
        code.tap()
        visible(app.staticTexts["chat.notice"])
        capture("025-code-copied")
        tap(app, "notice.close")
        bottom(app)
        tap(app, "answer.artifact")
        visible(app.buttons["artifact.versions"])
        capture("026-artifact")
        tap(app, "artifact.edit")
        enter(app, " # draft", "artifact.editor")
        tap(app, "artifact.edit")
        visible(app.buttons["artifact.versions"])
        capture("027-edited-artifact")
        tap(app, "artifact.versions")
        tap(app, "Version 1")
        capture("028-original-version")
        tap(app, "artifact.export")
        let cancel = visible(app.buttons["Cancel"].firstMatch)
        capture("029-file-export")
        cancel.tap()
        tap(app, "artifact.close")
    }

    func testVoiceFallbackAndReview() {
        let app = launch("--deny-voice")
        tap(app, "chat.voice")
        visible(app.buttons["voice.record"])
        capture("030-voice")
        tap(app, "voice.record")
        visible(app.staticTexts["voice.error"])
        capture("031-simulated-denial")
        tap(app, "voice.use")
        enter(app, "Calculate 24 * 3")
        capture("032-typing-after-denial")
        tap(app, "chat.send")
        tap(app, "answer.share")
        visible(app.buttons["share.cancel"])
        capture("033-review-sharing")
        tap(app, "share.cancel")
        tap(app, "chat.plus")
        tap(app, "files.tools")
        visible(app.buttons["tools.close"])
        capture("034-offline-tools")
        tap(app, "tools.close")
        visible(app.buttons["answer.share"])
    }

    func testSearchStarAndMove() {
        let app = launch()
        tap(app, "chat.history")
        visible(app.buttons["thread.2-day meal plan"])
        capture("035-history")
        tap(app, "history.filter")
        visible(app.buttons["Starred"])
        capture("005-history-filter")
        tap(app, "All chats")
        enter(app, "green beans", "history.query")
        visible(app.buttons["thread.2-day meal plan"])
        capture("036-result")
        tap(app, "thread.2-day meal plan")
        visible(app.buttons["answer.copy"])
        bottom(app)
        tap(app, "answer.copy")
        visible(app.staticTexts["chat.notice"])
        capture("003-message-copied")
        tap(app, "notice.close")
        tap(app, "chat.options")
        tap(app, "Star")
        tap(app, "chat.options")
        tap(app, "Move to project")
        visible(app.buttons["move.Print studio"])
        capture("037-projects")
        tap(app, "move.Print studio")
        tap(app, "chat.history")
        tap(app, "history.filter")
        tap(app, "Starred")
        visible(app.buttons["thread.2-day meal plan"])
        capture("038-starred")
        tap(app, "history.filter")
        tap(app, "Print studio")
        visible(app.buttons["thread.2-day meal plan"])
        capture("039-project")
    }

    func testDeleteArchiveAndPrivateChat() {
        let app = launch()
        tap(app, "chat.history")
        tap(app, "thread.Casual greeting exchange")
        tap(app, "chat.options")
        tap(app, "Delete")
        visible(app.buttons["Delete chat"])
        capture("040-delete-choice")
        tap(app, "Cancel")
        tap(app, "chat.options")
        tap(app, "Delete")
        tap(app, "Delete chat")
        tap(app, "chat.history")
        tap(app, "thread.Two day shopping list")
        tap(app, "chat.options")
        tap(app, "Archive")
        tap(app, "chat.private")
        enter(app, "Private notes for this session")
        capture("041-temporary")
        app.terminate()
        app.launch()
        tap(app, "chat.history")
        XCTAssertFalse(app.buttons["thread.Casual greeting exchange"].exists)
        XCTAssertFalse(app.buttons["thread.Two day shopping list"].exists)
        enter(app, "Private notes", "history.query")
        XCTAssertFalse(app.buttons["thread.Untitled"].firstMatch.exists)
        capture("042-private-not-saved")
        tap(app, "history.clear")
        tap(app, "history.filter")
        tap(app, "Archived")
        visible(app.buttons["thread.Two day shopping list"])
        capture("043-archive")
        tap(app, "history.filter")
        tap(app, "Artifacts")
        tap(app, "thread.Workshop planning")
        visible(app.buttons["answer.artifact"])
        visible(app.buttons["file.Workshop notes.md"])
        capture("044-preserved-chat")
    }
}
