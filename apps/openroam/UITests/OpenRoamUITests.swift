import XCTest

@MainActor
final class OpenRoamUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--sample-library", UUID().uuidString]
        app.launch()
        return app
    }

    private func capture(_ state: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = "roam-" + state + "--at-" + String(Int64(Date().timeIntervalSince1970 * 1000))
        image.lifetime = .keepAlways
        add(image)
    }

    @discardableResult
    private func visible(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(element.waitForExistence(timeout: 8), element.debugDescription, file: file, line: line)
        return element
    }

    private func tap(_ app: XCUIApplication, _ id: String) { visible(app.buttons[id]).tap() }

    private func field(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        visible(app.descendants(matching: .any).matching(identifier: id).firstMatch)
    }

    private func open(_ title: String, in app: XCUIApplication) {
        tap(app, "roam.search")
        let query = visible(app.textFields["roam.query"])
        query.tap()
        query.typeText(title)
        tap(app, "page." + title)
    }

    func testPublisherViewsAndCapture() {
        let app = launch()
        tap(app, "roam.capture")
        visible(app.buttons["capture.send"])
        capture("001-quick-capture")
        tap(app, "roam.notes")
        visible(app.buttons["roam.start"])
        capture("002-daily-note")
        tap(app, "roam.graphs")
        visible(app.buttons["graph.Serena_Cearra"])
        capture("003-graph-list")
        tap(app, "graph.Serena_Cearra")
        tap(app, "roam.capture")
        let input = field(app, "capture.input")
        input.tap()
        input.typeText("Read about [[Tidal Pools]]")
        capture("004-capture-draft")
        tap(app, "capture.send")
        let row = visible(app.buttons["recent.Read about [[Tidal Pools]]"])
        if !row.isHittable { app.swipeUp() }
        capture("005-recent")
        row.tap()
        visible(app.buttons["bullet.Read about [[Tidal Pools]]"])
        capture("006-timestamped-note")
        app.terminate()
        app.launch()
        visible(app.buttons["bullet.Read about [[Tidal Pools]]"])
        open("Tidal Pools", in: app)
        visible(app.buttons["refs.Linked References"])
        capture("007-backlinks")
    }

    func testOutlineAndTask() {
        let app = launch()
        tap(app, "roam.start")
        let first = field(app, "roam.blockEditor")
        first.tap()
        first.typeText("Packing list")
        tap(app, "edit.return")
        let child = field(app, "roam.blockEditor")
        child.tap()
        child.typeText("/")
        visible(app.buttons["command.TODO"])
        capture("008-slash-commands")
        tap(app, "command.TODO")
        let task = field(app, "roam.blockEditor")
        task.typeText("Bring a notebook")
        tap(app, "edit.indent")
        tap(app, "edit.done")
        visible(app.buttons["todo.Bring a notebook"])
        capture("009-nested-blocks")
        tap(app, "bullet.Packing list")
        XCTAssertFalse(app.buttons["todo.Bring a notebook"].exists)
        capture("010-folded")
        tap(app, "bullet.Packing list")
        tap(app, "todo.Bring a notebook")
        capture("011-completed")
        tap(app, "roam.sidebar")
        tap(app, "sidebar.tasks")
        tap(app, "DONE")
        visible(app.staticTexts["Bring a notebook"].firstMatch)
        capture("012-done-tasks")
    }

    func testNavigationAndReferences() {
        let app = launch()
        tap(app, "roam.sidebar")
        visible(app.buttons["sidebar.pages"])
        capture("013-sidebar")
        tap(app, "sidebar.pages")
        visible(app.buttons["page.Field Notes"])
        capture("014-all-pages")
        tap(app, "page.Field Notes")
        visible(app.buttons["todo.Bring the library books"])
        capture("015-field-notes")
        open("Reading Group", in: app)
        visible(app.buttons["refs.Linked References"])
        capture("016-reading-group")
        tap(app, "ref.Questions for the [[Reading Group]]")
        visible(app.buttons["todo.Bring the library books"])
        tap(app, "roam.sidebar")
        tap(app, "sidebar.map")
        visible(app.buttons["node.Field Notes"])
        capture("017-graph-overview")
        tap(app, "roam.close")
        tap(app, "roam.calendar")
        visible(app.buttons["calendar.open"])
        capture("018-calendar")
        tap(app, "calendar.1")
        visible(app.buttons["roam.start"])
        capture("019-tomorrow")
    }

    func testGraphIsolationAndCreatePage() {
        let app = launch()
        tap(app, "roam.graphs")
        tap(app, "graph.new")
        let name = visible(app.alerts.textFields.firstMatch)
        name.tap()
        name.typeText("Sketchbook")
        app.alerts.buttons["Create"].tap()
        tap(app, "roam.search")
        let query = visible(app.textFields["roam.query"])
        query.tap()
        query.typeText("Tidal Pools")
        capture("020-create-page")
        tap(app, "roam.createPage")
        tap(app, "roam.start")
        let input = field(app, "roam.blockEditor")
        input.tap()
        input.typeText("Return at low tide")
        tap(app, "edit.done")
        visible(app.buttons["bullet.Return at low tide"])
        capture("021-new-page")
        tap(app, "roam.graphs")
        visible(app.buttons["graph.Sketchbook"])
        capture("022-graph-switcher")
        tap(app, "graph.Serena_Cearra")
        tap(app, "roam.search")
        let search = visible(app.textFields["roam.query"])
        search.tap()
        search.typeText("Tidal Pools")
        visible(app.buttons["roam.createPage"])
        XCTAssertFalse(app.buttons["page.Tidal Pools"].exists)
    }
}
