import XCTest

final class OpenFlightyUITests: XCTestCase {
    var app:XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure=false
        app=XCUIApplication()
    }
    func launch(_ flags:String...) {
        app.launchArguments=["-checkpoints","-AppleLanguages","(en)","-AppleLocale","en_US"]+flags
        app.launch()
        XCTAssertTrue(element("flight-desk").waitForExistence(timeout:20))
    }
    func element(_ name:String)->XCUIElement { app.descendants(matching:.any)[name].firstMatch }
    @discardableResult func tap(_ name:String,file:StaticString=#filePath,line:UInt=#line)->XCUIElement {
        let e=element(name)
        XCTAssertTrue(e.waitForExistence(timeout:7),"Missing control \(name)",file:file,line:line)
        e.tap()
        return e
    }
    func button(_ name:String) {
        let item=app.buttons[name].firstMatch
        XCTAssertTrue(item.waitForExistence(timeout:5),"Missing button \(name)")
        item.tap()
    }
    func shot(_ name:String,delay:TimeInterval=0.55) {
        Thread.sleep(forTimeInterval:delay)
        let image=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        image.name = "\(name)--at-\(Int64(Date().timeIntervalSince1970 * 1000))"
        image.lifetime = .keepAlways
        add(image)
    }
    func desk(_ title:String) {
        tap("flight-desk")
        if element("desk-"+title).waitForExistence(timeout:1) {tap("desk-"+title)}
        else {button(title)}
    }
    func reveal(_ name: String) {
        for _ in 0..<3 {
            if element(name).exists && element(name).isHittable { return }
            app.swipeUp()
        }
    }

    func testRejectReportsAndRecoverOffline() {
        launch("-fresh", "-sample")
        tap("flight-JL2")
        tap("detail-actions")
        button("Flight updates")
        tap("report.current")
        XCTAssertEqual(element("report.route").label, "HND → SFO")
        XCTAssertEqual(element("report.gate").label, "114")
        shot("flighty-037-report")
        tap("report.wrong")
        XCTAssertTrue(element("report.response").label.contains("unchanged"))
        XCTAssertEqual(element("report.route").label, "HND → SFO")
        shot("flighty-038-wrong-route")
        tap("report.missing")
        XCTAssertTrue(element("report.position").label.contains("estimated"))
        shot("flighty-039-position-missing")
        reveal("report.expired")
        tap("report.expired")
        XCTAssertTrue(element("report.response").label.contains("too old"))
        shot("flighty-040-expired")
        reveal("report.offline")
        tap("report.offline")
        XCTAssertTrue(element("report.response").label.contains("Offline"))
        shot("flighty-041-offline")
        app.terminate()
        launch()
        tap("flight-JL2")
        tap("detail-actions")
        button("Flight updates")
        XCTAssertTrue(element("report.route").waitForExistence(timeout: 5))
        XCTAssertEqual(element("report.route").label, "HND → SFO")
        XCTAssertEqual(element("report.gate").label, "114")
        shot("flighty-042-offline-reopen")
        reveal("report.retry")
        tap("report.retry")
        XCTAssertEqual(element("report.gate").label, "115")
        XCTAssertTrue(element("report.position").label.contains("Observed"))
        shot("flighty-043-retry")
        tap("report.done")
    }

    func testPlanDepartureAndChangeAirportSteps() {
        launch("-fresh")
        tap("search-open")
        tap("flight-query").typeText("DL1533")
        tap("result-DL1533")
        tap("confirm-flight")
        tap("detail-actions")
        button("Time to Leave")
        XCTAssertTrue(element("plan.leave").waitForExistence(timeout: 5))
        XCTAssertTrue(element("plan.leave").label.contains("11:16"))
        shot("flighty-044-plan-before")
        tap("plan.drive")
        button("15 min")
        tap("plan.buffer")
        button("10 min")
        XCTAssertTrue(element("plan.leave").label.contains("10:51"))
        shot("flighty-045-drive-buffer")
        tap("plan.plus.airport")
        XCTAssertTrue(element("plan.leave").label.contains("10:46"))
        shot("flighty-046-airport-adjusted")
        tap("plan.activities")
        tap("plan.toggle.Parking")
        tap("plan.toggle.Security")
        tap("plan.toggle.Lounge")
        shot("flighty-047-step-choices")
        tap("plan.activities.done")
        XCTAssertEqual(element("plan.minutes.airport").label, "50m")
        shot("flighty-048-steps-total")
        tap("plan.activities")
        tap("plan.toggle.Parking")
        tap("plan.toggle.Security")
        tap("plan.toggle.Lounge")
        tap("plan.activities.done")
        XCTAssertEqual(element("plan.minutes.airport").label, "2h 5m")
        reveal("plan.mode")
        tap("plan.mode")
        reveal("plan.shift")
        tap("plan.shift")
        shot("flighty-049-proposed-reminder")
        tap("plan.save")
        tap("detail-close")
        app.terminate()
        launch()
        tap("flight-DL1533")
        tap("detail-actions")
        button("Time to Leave")
        XCTAssertTrue(element("plan.leave").waitForExistence(timeout: 5))
        XCTAssertTrue(element("plan.leave").label.contains("11:01"))
        XCTAssertTrue(element("plan.depart").label.contains("1:31"))
        shot("flighty-050-saved-plan")
        tap("plan.cancel")
    }

    func testLandingAndSearch() {
        launch("-fresh")
        shot("flighty-001-welcome",delay:2)
        tap("map-options")
        shot("flighty-002-map")
        app.coordinate(withNormalizedOffset:CGVector(dx:0.14,dy:0.35)).tap()
        tap("weather")
        shot("flighty-003-weather")
        button("Done")
        tap("search-open")
        shot("flighty-004-search")
        let query=tap("flight-query")
        query.typeText("BA178")
        shot("flighty-005-result")
        tap("result-BA178")
        shot("flighty-006-confirm")
        tap("confirm-flight")
        XCTAssertTrue(element("detail-close").waitForExistence(timeout:6))
        shot("flighty-007-detail")
        tap("detail-close")
        app.terminate()
        launch()
        if !element("flight-BA178").exists {desk("Past Flights")}
        XCTAssertTrue(element("flight-BA178").waitForExistence(timeout:6))
        shot("flighty-008-relaunch")
    }
    func testItinerary() {
        launch("-fresh","-sample")
        shot("flighty-009-home",delay:2.5)
        tap("flight-JL2")
        shot("flighty-010-tracking")
        tap("detail-actions")
        shot("flighty-011-actions")
        app.coordinate(withNormalizedOffset:CGVector(dx:0.8,dy:0.21)).tap()
        tap("alert-options")
        shot("flighty-012-alerts")
        app.coordinate(withNormalizedOffset:CGVector(dx:0.8,dy:0.2)).tap()
        let close=element("detail-close")
        XCTAssertTrue(close.waitForExistence(timeout:5))
        app.coordinate(withNormalizedOffset:CGVector(dx:0.44,dy:0.40))
            .press(forDuration:0.1,thenDragTo:app.coordinate(withNormalizedOffset:CGVector(dx:0.44,dy:0.08)))
        shot("flighty-013-expanded")
        if !element("edit-booking").isHittable {app.swipeUp()}
        tap("edit-booking")
        shot("flighty-014-editor")
        let seat=tap("entry-Seat")
        seat.typeText("B")
        tap("save-edit")
        XCTAssertTrue(element("detail-close").waitForExistence(timeout:6))
        if !element("aircraft").isHittable {app.swipeUp()}
        shot("flighty-015-journey")
        tap("aircraft")
        shot("flighty-016-inbound")
        button("Done")
        if !element("timeline").isHittable {app.swipeUp()}
        tap("timeline")
        shot("flighty-017-timeline")
        button("Done")
        tap("detail-close")
        tap("flight-AA101")
        shot("flighty-018-delayed")
    }
    func testFriendsAndPassport() {
        launch("-fresh","-sample")
        tap("flight-desk")
        shot("flighty-019-desk")
        if element("desk-Friends’ Flights").waitForExistence(timeout:1) {tap("desk-Friends’ Flights")}
        else {button("Friends’ Flights")}
        shot("flighty-020-friends")
        tap("friend-filter-Maya")
        XCTAssertTrue(element("friend-filter-Maya").isSelected)
        XCTAssertFalse(element("flight-AA121").exists)
        shot("flighty-021-filter")
        desk("Past Flights")
        shot("flighty-022-history")
        tap("flight-desk")
        if element("passport").waitForExistence(timeout:1){tap("passport")}
        else {button("Flighty Passport")}
        XCTAssertTrue(element("passport-close").waitForExistence(timeout:7))
        shot("flighty-023-passport")
        if !element("passport-stats").isHittable {app.swipeUp()}
        tap("passport-stats")
        shot("flighty-024-statistics")
        button("Weekday")
        shot("flighty-025-weekdays")
        app.swipeUp()
        button("Aircraft")
        shot("flighty-026-aircraft")
        button("Done")
        tap("passport-close")
    }
    func testAirportsAndProfile() {
        launch("-fresh","-sample")
        tap("airports-tool")
        XCTAssertFalse(element("share-visible").exists)
        shot("flighty-027-airports")
        tap("airport-search").typeText("LHR")
        shot("flighty-028-airport-search")
        tap("station-LHR")
        shot("flighty-029-airport",delay:1.6)
        tap("favorite-airport")
        XCTAssertEqual(element("favorite-airport").label, "Remove from favorites")
        shot("flighty-030-favorite")
        tap("airport-close")
        tap("profile")
        shot("flighty-031-profile")
        app.swipeUp()
        shot("flighty-032-privacy")
        tap("settings-done")
    }
    func testManualFlight() {
        launch("-fresh")
        tap("search-open")
        tap("manual")
        shot("flighty-033-manual")
        tap("number").typeText("UA 128")
        tap("to-airport")
        shot("flighty-034-pick")
        tap("choose-LAX")
        tap("save-edit")
        XCTAssertTrue(element("detail-close").waitForExistence(timeout:7))
        shot("flighty-035-saved")
        tap("detail-actions")
        button("Remove flight")
        shot("flighty-036-delete")
        button("Delete UA 128")
        XCTAssertTrue(element("samples").waitForExistence(timeout:5))
    }
}
