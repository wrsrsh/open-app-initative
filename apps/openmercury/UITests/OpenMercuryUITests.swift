import XCTest

@MainActor
final class OpenMercuryUITests: XCTestCase {
    let app = XCUIApplication()

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
    }

    private func launch(reset: Bool = true, welcome: Bool = false) {
        app.launchArguments = ["-study", "-AppleLanguages","(en)", "-AppleLocale","en_US"] + (reset ? ["-reset"] : [])
        app.launch()
        if reset && !welcome { tap("demo.start") }
    }

    @discardableResult private func item(_ name: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let candidate = app.descendants(matching: .any).matching(identifier: name).firstMatch
        XCTAssertTrue(candidate.waitForExistence(timeout: 6), "Expected \(name)", file: file, line: line)
        return candidate
    }

    private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let c = item(name, file: file, line: line)
        if !c.isHittable && c.frame.midY > app.frame.maxY - 90 { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(c.wait(for: \.isHittable, toEqual: true, timeout: 3), "Cannot tap \(name)", file: file, line: line)
        c.tap()
    }

    private func tab(_ name: String) {
        let c = app.tabBars.buttons[name].firstMatch
        XCTAssertTrue(c.waitForExistence(timeout: 4))
        c.tap()
    }

    private func shot(_ label: String) {
        RunLoop.current.run(until: Date().addingTimeInterval(0.52))
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "mercury-" + label + "--at-" + String(Int64(Date().timeIntervalSince1970 * 1000))
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testWelcomePagesAndDemoBoundary() {
        launch(welcome: true)
        let names = ["035-spending", "036-transfers", "037-requests", "038-spaces"]
        for (i, name) in names.enumerated() {
            tap("intro.page.\(i + 2)")
            let heading = item("intro.\(i + 2)")
            XCTAssertTrue(heading.wait(for: \.isHittable, toEqual: true, timeout: 4))
            shot(name)
        }
        tap("intro.page.0")
        item("intro.0")
        tap("demo.info")
        item("Explore the example")
        shot("039-demo-boundary")
        tap("Return to introduction")
        XCTAssertFalse(app.tabBars.firstMatch.exists)
        tap("demo.start")
        XCTAssertEqual(item("balance.amount").label, "$1,999.45")
    }

    func testOverviewAndWorkspaceIsolation() {
        launch(welcome: true)
        item("intro.0")
        shot("001-start")
        app.swipeLeft()
        item("intro.1")
        shot("002-grow")
        tap("demo.info")
        item("Explore the example")
        tap("Return to introduction")
        tap("demo.start")
        XCTAssertEqual(item("balance.amount").label, "$1,999.45")
        shot("003-overview")
        let graph = item("balance.chart")
        graph.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.3))
            .press(forDuration: 0.12, thenDragTo: graph.coordinate(withNormalizedOffset: CGVector(dx: 0.17, dy: 0.35)))
        item("chart.reset")
        shot("006-by-date")
        tap("chart.reset")
        tap("workspace.switch")
        item("workspace.home")
        shot("007-switch")
        tap("workspace.home")
        XCTAssertTrue(app.staticTexts["$1,999.45"].firstMatch.waitForNonExistence(timeout: 4))
        XCTAssertNotEqual(item("balance.amount").label, "$1,999.45")
        let balance = item("balance.amount").label
        shot("008-personal")
        app.terminate()
        launch(reset: false)
        XCTAssertEqual(item("balance.amount").label, balance)
        tab("Accounts")
        tap("allocation")
        item("Rainy Day")
        shot("009-allocation")
    }

    func testFindAndAnnotate() {
        launch()
        tab("Activity")
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("North")
        item("activity.North Line")
        shot("010-filter")
        tap("activity.North Line")
        let memo = item("memo")
        memo.tap()
        memo.typeText("To studio")
        XCTAssertEqual(memo.value as? String, "To studio")
        tap("memo.done")
        XCTAssertEqual(item("memo").value as? String, "To studio")
        shot("011-memo")
        tap("receipt.add")
        item("receipt.close")
        shot("012-receipt")
        tap("receipt.close")
        app.terminate()
        launch(reset: false)
        tab("Activity")
        tap("activity.North Line")
        XCTAssertEqual(item("memo").value as? String, "To studio")
        tap("receipt.remove")
        item("receipt.add")
        shot("013-removed")
    }

    func testCancelAndPostOnce() {
        launch()
        let original = item("balance.amount").label
        tab("Move Money")
        tap("transfer.start")
        tap("transfer.review")
        item("transfer.error")
        shot("014-invalid")
        for pass in 0..<2 {
            if pass == 1 { tap("transfer.start") }
            let amount = item("transfer.amount")
            amount.tap()
            amount.typeText("10.25")
            tap("amount.done")
            tap("transfer.review")
            item("transfer.confirm")
            shot(pass == 0 ? "015-review" : "017-reopened")
            if pass == 0 {
                tap("transfer.cancel")
                item("transfer.start")
                XCTAssertFalse(app.descendants(matching: .any)["transfer.entry"].exists)
                shot("016-cancelled")
            }
        }
        tap("transfer.confirm")
        item("transfer.success")
        shot("018-confirmed")
        tap("transfer.done")
        item("transfer.entry")
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: "transfer.entry").count, 1)
        app.terminate()
        launch(reset: false)
        XCTAssertEqual(item("balance.amount").label, original)
        tab("Accounts")
        item("account.reserve")
        shot("019-balanced")
        tab("Move Money")
        item("transfer.entry")
        shot("020-reconciled")
    }

    func testCardStatusAndLimit() {
        launch()
        tap("home.card.day")
        item("card.freeze")
        shot("004-card")
        tap("card.freeze")
        tap("Freeze card")
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 4))
        item("frozen")
        shot("021-frozen")
        tap("card.freeze")
        item("Unfreeze card")
        tap("Cancel")
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 4))
        item("frozen")
        tap("card.freeze")
        tap("Unfreeze card")
        XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 4))
        item("active")
        tap("card.limit")
        let amount = item("limit.amount")
        amount.tap()
        amount.typeText("420")
        tap("limit.save")
        item("card.limit")
        shot("022-limit")
        app.terminate()
        launch(reset: false)
        tab("Cards")
        tap("card.day")
        let limit = item("card.limit")
        XCTAssertTrue(limit.label.contains("420") || app.staticTexts["$420.00"].exists)
        shot("023-reopened-card")
    }

    func testStatementSelectionAndReceipt() {
        launch()
        tap("statement.open")
        item("statement.close")
        item("statement.holds")
        shot("029-statement")
        tap("Out")
        item("statement.North Line")
        XCTAssertFalse(app.descendants(matching: .any)["statement.Willow Print Shop"].exists)
        shot("030-spending")
        tap("statement.North Line")
        item("memo")
        shot("031-spending-detail")
        app.navigationBars.buttons.firstMatch.tap()
        tap("Pending")
        item("statement.Willow Print Shop")
        shot("032-pending")
        tap("Transfers")
        item("statement.empty")
        shot("033-no-transfers")
        app.navigationBars.buttons.firstMatch.tap()
        let chart = item("balance.chart")
        chart.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.4)).tap()
        item("chart.reset")
        tap("statement.open")
        item("statement.empty")
        XCTAssertFalse(app.descendants(matching: .any)["statement.holds"].exists)
        shot("034-quiet-day")
    }

    func testRequestAndAppearance() {
        launch()
        tab("Move Money")
        tap("approval.Studio rental")
        item("request.approve")
        shot("024-approval")
        tap("request.approve")
        tap("Confirm")
        item("request.result")
        shot("025-reviewed")
        app.terminate()
        launch(reset: false)
        tab("Move Money")
        item("resolved.Studio rental")
        tap("profile")
        tap("settings.notices")
        let option = item("notify.outgoing")
        option.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        shot("026-notices")
        app.navigationBars.buttons.firstMatch.tap()
        tap("settings.appearance")
        item("theme.Dark")
        shot("005-appearance")
        tap("theme.Dark")
        XCTAssertTrue(item("theme.Dark").isSelected)
        shot("027-dark")
        app.terminate()
        launch(reset: false)
        item("balance.amount")
        shot("028-dark-restored")
        tap("profile")
        tap("settings.appearance")
        XCTAssertTrue(item("theme.Dark").isSelected)
        tap("theme.Auto")
        XCTAssertTrue(item("theme.Auto").isSelected)
    }
}
