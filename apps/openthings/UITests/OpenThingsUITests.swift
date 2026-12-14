import XCTest

@MainActor
final class OpenThingsUITests: XCTestCase {
    private func library(_ extra: String...) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--sample-library", UUID().uuidString] + extra
        app.launch()
        return app
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "things-" + name + "--at-" + String(Int64(Date().timeIntervalSince1970 * 1000))
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @discardableResult
    private func visible(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(element.waitForExistence(timeout: 7), element.debugDescription, file: file, line: line)
        return element
    }

    private func tap(_ app: XCUIApplication, _ name: String) {
        visible(app.buttons[name]).tap()
    }

    private func home(_ app: XCUIApplication) {
        visible(app.navigationBars.buttons.firstMatch).tap()
        visible(app.buttons["things.quickFind"])
    }

    func testProjectSelection() {
        let app = library("--practice")
        tap(app, "list.Project 101")
        tap(app, "things.options")
        tap(app, "Select All")
        visible(app.buttons["things.move"])
        capture("001-project-selected")
    }

    func testGuidedIntroduction() {
        let app = library("--tour")
        for (index, title) in ["002-welcome", "003-inbox", "004-dates", "005-logbook", "006-projects"].enumerated() {
            let advance = visible(app.buttons["tour.next.\(index)"])
            capture(title)
            advance.tap()
        }
        visible(app.buttons["list.Meet Things for iPhone"])
        capture("007-tutorial-home")
        tap(app, "list.Anytime")
        tap(app, "task.Tap this to-do")
        visible(app.buttons["expanded.move"])
        capture("008-expanded-task")
        tap(app, "expanded.done")
        tap(app, "check.Tap this to-do")
        home(app)
        capture("009-home")
        tap(app, "list.Logbook")
        visible(app.buttons["task.Tap this to-do"])
        capture("012-logbook")
    }

    func testMoveAndDarkMode() {
        let app = library("--practice", "--dark")
        tap(app, "list.Today")
        tap(app, "task.Meeting with John")
        tap(app, "expanded.move")
        visible(app.buttons["move.cancel"])
        capture("010-move")
        tap(app, "list.Meet Things for iPhone")
        visible(app.buttons["things.plus"])
        home(app)
        capture("011-dark-home")
        tap(app, "list.Meet Things for iPhone")
        visible(app.buttons["task.Meeting with John"])
    }

    func testQuickEntryAndPersistence() {
        let app = library()
        visible(app.buttons["list.Inbox"])
        capture("013-main")
        tap(app, "list.Inbox")
        visible(app.buttons["task.Choose a site for our summer trip"])
        capture("014-inbox")
        tap(app, "things.plus")
        let title = visible(app.descendants(matching: .any)["editor.title"].firstMatch)
        title.tap()
        title.typeText("Buy party decorations")
        let notes = visible(app.descendants(matching: .any)["editor.notes"].firstMatch)
        notes.tap()
        notes.typeText("Ask Robert about the balloons.")
        tap(app, "editor.checklist")
        let item = visible(app.textFields["editor.item"])
        item.tap()
        item.typeText("Streamers")
        tap(app, "editor.tags")
        tap(app, "tag.Errand")
        tap(app, "tags.done")
        visible(app.buttons["editor.save"])
        capture("015-quick-entry")
        tap(app, "editor.when")
        visible(app.buttons["when.today"])
        capture("016-when")
        tap(app, "when.today")
        tap(app, "editor.save")
        visible(app.buttons["things.plus"])
        app.terminate()
        app.launch()
        tap(app, "list.Today")
        let saved = visible(app.buttons["task.Buy party decorations"])
        capture("017-today")
        if !saved.isHittable { app.swipeUp() }
        saved.tap()
        visible(app.buttons["expanded.done"])
        capture("018-restored")
        tap(app, "expanded.done")
        tap(app, "check.Buy party decorations")
        home(app)
        tap(app, "list.Logbook")
        visible(app.buttons["task.Buy party decorations"])
    }

    func testTodayWidgetPreview() {
        let app = library()
        tap(app, "things.settings")
        let toggle = visible(app.switches["things.shareWidget"])
        // A Form exposes the label and switch as a single row to XCTest.
        // Tap the trailing control so the label area never swallows this action.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.90, dy: 0.50)).tap()
        XCTAssertEqual(toggle.value as? String, "1")
        let first = visible(app.buttons["widget.Borrow Emma’s travel guide"])
        capture("024-widget-preview")
        first.tap()
        visible(app.buttons["editor.save"])
        capture("025-widget-task")
        tap(app, "editor.cancel")
        tap(app, "list.Today")
        visible(app.buttons["task.Borrow Emma’s travel guide"])
        capture("026-widget-today")
    }

    func testPlanAndSearch() {
        let app = library()
        tap(app, "list.Upcoming")
        visible(app.buttons["task.Check out restaurants"])
        capture("019-upcoming")
        home(app)
        tap(app, "list.Prepare Presentation")
        visible(app.buttons["task.Revise introduction"])
        capture("020-project")
        home(app)
        tap(app, "things.quickFind")
        let field = visible(app.textFields["find.input"])
        field.tap()
        field.typeText("Campground")
        tap(app, "Continue Search in Notes and Checklists")
        visible(app.buttons["task.Choose a site for our summer trip"])
        capture("021-quick-find")
        tap(app, "task.Choose a site for our summer trip")
        visible(app.buttons["editor.save"])
        capture("022-notes")
    }

    func testDeclineTutorialAndCreateProject() {
        let app = library("--tour")
        for index in 0..<4 { tap(app, "tour.next.\(index)") }
        tap(app, "tour.skip")
        tap(app, "things.plus")
        tap(app, "create.project")
        let name = visible(app.textFields["list.name"])
        name.tap()
        name.typeText("Garden")
        tap(app, "list.save")
        tap(app, "things.options")
        tap(app, "New Heading")
        let heading = visible(app.textFields["list.name"])
        heading.tap()
        heading.typeText("Planting")
        tap(app, "list.save")
        visible(app.staticTexts["Planting"])
        capture("023-new-heading")
        home(app)
        XCTAssertFalse(app.buttons["list.Meet Things for iPhone"].exists)
        visible(app.buttons["list.Garden"])
    }
}
