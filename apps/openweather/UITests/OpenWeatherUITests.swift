import XCTest

final class OpenWeatherUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        app = XCUIApplication()
        continueAfterFailure = false
    }

    private func launch(fresh: Bool = true, options: [String] = []) {
        app.launchArguments = ["-checkpoints","-AppleLanguages","(en)","-AppleLocale","en_US"] + options
        if fresh { app.launchArguments.append("-fresh") }
        app.launch()
        XCTAssertTrue(element("weather-places").waitForExistence(timeout:20))
    }

    private func element(_ name:String) -> XCUIElement { app.descendants(matching:.any)[name].firstMatch }

    private func tap(_ name:String,file:StaticString = #filePath,line:UInt = #line) {
        let item = element(name)
        XCTAssertTrue(item.waitForExistence(timeout:7),"Missing \(name)",file:file,line:line)
        item.tap()
    }

    private func shot(_ name:String,delay:Double = 0.6) {
        Thread.sleep(forTimeInterval:delay)
        let capture = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        capture.name = "weather-\(name)--at-\(Int64(Date().timeIntervalSince1970*1000))"
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func expect(_ name:String,_ label:String,file:StaticString = #filePath,line:UInt = #line) {
        let query = XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS[c] %@",label),object:element(name))
        XCTAssertEqual(XCTWaiter.wait(for:[query],timeout:6),.completed,"Expected \(label) in \(name)",file:file,line:line)
    }

    private func acknowledge(_ title:String,file:StaticString = #filePath,line:UInt = #line) {
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.staticTexts[title].waitForExistence(timeout:9),file:file,line:line)
        let ok = alert.buttons["OK"]
        XCTAssertTrue(ok.wait(for:\.isHittable,toEqual:true,timeout:5),file:file,line:line)
        // A system alert can be hittable while the sheet is still animating in.
        var stable = 0
        var last = ok.frame
        let deadline = Date(timeIntervalSinceNow:4)
        while stable < 3 && Date() < deadline {
            RunLoop.current.run(until:Date(timeIntervalSinceNow:0.18))
            let next = ok.frame
            stable = !next.isEmpty && next == last && ok.isHittable ? stable+1 : 0
            last = next
        }
        XCTAssertEqual(stable,3,file:file,line:line)
        ok.tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout:6),file:file,line:line)
    }

    private func scrub(_ hour:Int) {
        let rail = element("hour-rail")
        XCTAssertTrue(rail.waitForExistence(timeout:6))
        rail.coordinate(withNormalizedOffset:CGVector(dx:(CGFloat(hour)+0.5)/24,dy:0.38)).tap()
    }

    private func chooseUnits(imperial:Bool) {
        tap("weather-options")
        tap("options-Units")
        for option in (imperial ? ["Fahrenheit","mph","mi · in"] : ["Celsius","m/s","km · mm"]) {
            let segment = app.buttons[option].firstMatch
            XCTAssertTrue(segment.waitForExistence(timeout:6))
            segment.tap()
        }
        tap("units-done")
    }

    func test1PlanWalkthroughAndCoin() {
        launch()
        tap("weather-options"); tap("options-plans")
        shot("001-plan-intro")
        tap("demo-plans")
        shot("002-app-yearly")
        tap("demo-Super")
        shot("003-super-yearly")
        tap("demo-monthly")
        shot("004-super-monthly")
        tap("demo-continue")
        shot("005-demo-pending",delay:0.25)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout:7))
        XCTAssertTrue(app.alerts.firstMatch.staticTexts["Demo unlocked"].exists)
        shot("006-demo-confirmation")
        acknowledge("Demo unlocked")
        XCTAssertTrue(element("demo-insert").waitForExistence(timeout:6))
        shot("007-insert-token")
        tap("demo-insert")
        shot("008-dropping-token",delay:0.83)
        shot("009-reward-sparks",delay:0.54)
        XCTAssertTrue(element("forecast-day-0").waitForExistence(timeout:7))
        expect("weather-condition","Cloudy")
        expect("weather-places","Seattle")
        shot("010-cloudy-week")
    }

    private func acknowledgeIcon(capture: Bool) {
        let springboard = XCUIApplication(bundleIdentifier:"com.apple.springboard")
        let systemPrompt = springboard.alerts.firstMatch
        let inAppPrompt = app.alerts.firstMatch
        // SpringBoard can present this several seconds after setAlternateIconName
        // completes. The weather view underneath already exposes its controls.
        if systemPrompt.waitForExistence(timeout:10) || inAppPrompt.exists {
            let alert = systemPrompt.exists ? systemPrompt : inAppPrompt
            let ok = alert.buttons["OK"]
            XCTAssertTrue(ok.wait(for:\.isHittable,toEqual:true,timeout:5))
            if capture && !alert.staticTexts["OpenWeather"].exists {
                shot("014-icon-updated",delay:0.75)
            }
            ok.tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout:7))
        }
    }

    @discardableResult
    private func centeredPreview(_ name: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        expect("skin-info", name, file: file, line: line)
        let strip = element("skin-strip")
        XCTAssertTrue(strip.waitForExistence(timeout: 5), file: file, line: line)
        let badge = element("preview-" + name)
        XCTAssertTrue(badge.wait(for: \.isSelected, toEqual: true, timeout: 6), name, file: file, line: line)
        XCTAssertTrue(badge.wait(for: \.isHittable, toEqual: true, timeout: 6), name, file: file, line: line)
        let viewport = strip.frame.intersection(app.frame)
        XCTAssertTrue(viewport.insetBy(dx: -1, dy: -1).contains(badge.frame), name, file: file, line: line)
        XCTAssertEqual(badge.frame.midX, viewport.midX, accuracy: 3, name, file: file, line: line)
        XCTAssertEqual(element("skin-artwork").label, name, file: file, line: line)
        return badge
    }

    private func returnToSkins(file: StaticString = #filePath, line: UInt = #line) {
        let back = app.buttons["skin-back"].firstMatch
        let artwork = element("skin-artwork")
        XCTAssertTrue(artwork.waitForExistence(timeout: 5), file: file, line: line)
        XCTAssertTrue(back.wait(for: \.isHittable, toEqual: true, timeout: 6), file: file, line: line)
        XCTAssertTrue(app.frame.contains(back.frame), file: file, line: line)
        XCTAssertGreaterThanOrEqual(back.frame.width, 43, file: file, line: line)
        XCTAssertGreaterThanOrEqual(back.frame.height, 43, file: file, line: line)
        XCTAssertLessThanOrEqual(back.frame.maxY, artwork.frame.minY + 1, file: file, line: line)
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout: 6), file: file, line: line)
        XCTAssertTrue(element("options-close").wait(for: \.isHittable, toEqual: true, timeout: 6), file: file, line: line)
    }

    private func scrollToPlaymates() {
        // With Chroma centered, Playmates can be clipped at the trailing edge.
        // Drag the strip by one measured interval and let it snap to Dice.
        let chroma = centeredPreview("Chroma")
        let dice = element("preview-Dice")
        XCTAssertTrue(dice.wait(for: \.isHittable, toEqual: true, timeout: 5))
        let step = dice.frame.midX - chroma.frame.midX
        XCTAssertGreaterThan(step, 44)
        let screen = app.frame
        let x = (chroma.frame.midX - screen.minX) / screen.width
        let y = (chroma.frame.midY - screen.minY) / screen.height
        let dx = step / (2 * screen.width)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: x + dx, dy: y))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: x - dx, dy: y))
        start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        centeredPreview("Dice")

        let next = element("preview-Playmates")
        XCTAssertTrue(next.wait(for: \.isHittable, toEqual: true, timeout: 5))
        let viewport = element("skin-strip").frame.intersection(app.frame)
        XCTAssertTrue(viewport.insetBy(dx: -1, dy: -1).contains(next.frame))
        XCTAssertGreaterThan(next.frame.midX, dice.frame.midX)
        next.tap()
        centeredPreview("Playmates")
    }

    func test2SkinsHoursAndMetrics() {
        launch(options:["-lisbon"])
        expect("weather-places","Lisbon")
        tap("weather-options")
        shot("011-skin-library")
        tap("skin-Chroma")
        shot("012-chroma-preview",delay:1.25)
        scrollToPlaymates()
        shot("013-playmates-preview",delay:1.25)
        tap("skin-wear")
        acknowledgeIcon(capture:true)
        expect("weather-places","Lisbon")
        expect("weather-details","21°C")
        scrub(0)
        shot("015-mostly-cloudy",delay:1.25)
        scrub(4)
        expect("weather-condition","Drizzle")
        expect("weather-details","19°C")
        shot("016-evening-rain",delay:1)
        tap("time-reset")
        tap("weather-details")
        expect("detail-heading","Temp")
        shot("017-temperature")
        tap("detail-next")
        expect("detail-heading","Sun")
        shot("018-sun")
        tap("detail-next")
        expect("detail-heading","Air")
        shot("019-air")
        tap("detail-done")
        app.terminate()
        launch(fresh:false)
        expect("weather-places","Lisbon")
        tap("weather-options")
        shot("021-skin-reopened")
        tap("skin-Playmates")
        centeredPreview("Playmates")
        XCTAssertEqual(element("skin-wear").label,"CURRENT")
        shot("022-current-skin")
        tap("skin-info")
        shot("047-type-only")
        tap("skin-info")
        returnToSkins()
        tap("skin-Graphite")
        tap("skin-wear")
        acknowledgeIcon(capture:false)
        expect("weather-places","Lisbon")
        expect("weather-details","21°C")
        shot("048-graphite-restored")
        tap("weather-options")
        tap("skin-Graphite")
        expect("skin-wear","CURRENT")
        returnToSkins()
        tap("options-close")
    }

    func test3SavedPlaceSearchAndNight() {
        launch(options:["-offline"])
        tap("weather-places")
        tap("saved-place-example-lisbon")
        expect("weather-details","21°C")
        tap("weather-places")
        tap("saved-place-example-seattle")
        expect("weather-places","Seattle")
        expect("weather-condition","Cloudy")
        expect("weather-details","9°C")
        XCTAssertTrue(element("forecast-day-6").waitForExistence(timeout:5))
        shot("020-cloudy-return",delay:1)
        tap("weather-places")
        tap("place-nearby")
        XCTAssertTrue(app.staticTexts["Location access is off. Find a city instead."].waitForExistence(timeout:5))
        shot("023-location-unavailable")
        let search = app.searchFields.firstMatch
        search.tap(); search.typeText("Jaipur")
        XCTAssertTrue(element("place-example-jaipur").waitForExistence(timeout:8))
        shot("024-search-jaipur")
        tap("place-example-jaipur")
        expect("weather-places","Jaipur")
        expect("weather-condition","Sunny")
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout:8))
        shot("025-sunny-day",delay:1.1)
        expect("period-toggle","Hourly forecast")
        let period = element("period-toggle")
        XCTAssertTrue(period.wait(for: \.isHittable,toEqual:true,timeout:6))
        period.tap()
        expect("period-toggle","Daily forecast")
        scrub(8)
        expect("weather-condition","Clear")
        shot("026-clear-night",delay:1)
        app.terminate()
        launch(fresh:false)
        expect("weather-places","Jaipur")
        tap("weather-places")
        shot("027-saved-city")
        tap("saved-place-example-lisbon")
        expect("weather-places","Lisbon")
        tap("weather-places")
        element("saved-place-example-jaipur").swipeLeft()
        app.buttons["Remove"].firstMatch.tap()
        XCTAssertTrue(element("saved-place-example-lisbon").exists)
        XCTAssertTrue(element("saved-place-example-jaipur").waitForNonExistence(timeout:4))
        shot("028-removed-from-saved")
        tap("places-close")
        app.terminate()
        launch(options:["-saved-example"])
        expect("weather-places","STALE")
        shot("029-offline-cache")
        app.terminate()
        launch(fresh:false)
        expect("weather-places","Reykjavík")
        expect("weather-places","STALE")
        shot("030-cache-after-relaunch")
    }

    func test4ConversionsAndFutureForecast() {
        launch(options:["-lisbon"])
        scrub(4)
        expect("weather-details","19°C")
        chooseUnits(imperial:true)
        shot("031-imperial-units")
        tap("options-close")
        expect("weather-details","66°F")
        shot("032-fahrenheit-rain")
        tap("weather-details")
        shot("033-mph-detail")
        tap("detail-prev")
        expect("detail-heading","Precip")
        shot("034-precipitation-inches")
        tap("detail-done")
        chooseUnits(imperial:false)
        tap("options-close")
        expect("weather-details","19°C")
        shot("035-return-to-metric")
        tap("weather-details")
        tap("detail-prev")
        shot("036-precipitation-mm")
        tap("detail-period")
        let slider = app.sliders["detail-scrubber"]
        XCTAssertTrue(slider.waitForExistence(timeout:7))
        slider.adjust(toNormalizedSliderPosition:0.35)
        shot("037-midweek")
        slider.adjust(toNormalizedSliderPosition:0.5)
        shot("038-adjacent-day")
        tap("detail-done")
        expect("weather-places","Lisbon")
        shot("039-day-selected")
    }

    func test5DatedNoticeAndExpiry() {
        launch()
        openExample()
        shot("040-dated-example")
        tap("sample-alert")
        shot("041-example-times")
        tap("alert-expire")
        XCTAssertTrue(element("time-reset").waitForExistence(timeout:6))
        XCTAssertFalse(element("sample-alert").exists)
        shot("042-example-expired")
        scrub(5)
        tap("sample-alert")
        tap("alert-dismiss")
        XCTAssertTrue(element("time-reset").waitForExistence(timeout:6))
        XCTAssertFalse(element("sample-alert").exists)
        shot("043-example-dismissed")
        app.terminate(); launch(fresh:false)
        scrub(5)
        XCTAssertFalse(element("sample-alert").exists)
    }

    private func openExample() {
        tap("weather-options")
        let example = element("demo-alert")
        for _ in 0..<3 where !example.isHittable { app.swipeUp() }
        tap("demo-alert")
        XCTAssertTrue(element("sample-alert").waitForExistence(timeout:6))
    }


    func test7SkinSwipeTypeAndPreviewOnly() {
        launch(options:["-lisbon","-offline"])
        tap("weather-options")
        tap("skin-Chroma")
        expect("skin-info","Chroma")
        let artwork = element("skin-artwork")
        XCTAssertEqual(artwork.value as? String,"Type only")
        app.coordinate(withNormalizedOffset:CGVector(dx:0.48,dy:0.32)).tap()
        XCTAssertEqual(element("skin-info").value as? String,"Weather and type")
        shot("049-chroma-weather",delay:1)
        tap("skin-info")
        XCTAssertEqual(artwork.value as? String,"Type only")

        let start = app.coordinate(withNormalizedOffset:CGVector(dx:0.78,dy:0.29))
        let end = app.coordinate(withNormalizedOffset:CGVector(dx:0.25,dy:0.29))
        start.press(forDuration:0.08,thenDragTo:end)
        expect("skin-info","Dice")
        XCTAssertTrue(element("preview-Dice").isSelected)
        centeredPreview("Dice")
        shot("050-next-material",delay:1)
        let strip = element("skin-strip")
        XCTAssertTrue(strip.waitForExistence(timeout:4))
        strip.swipeLeft(velocity:.slow)
        let changed = XCTNSPredicateExpectation(predicate:NSPredicate(format:"NOT (label CONTAINS 'Dice')"),
                                                 object:element("skin-info"))
        XCTAssertEqual(XCTWaiter.wait(for:[changed],timeout:7),.completed)
        let name = element("skin-artwork").label
        XCTAssertFalse(name.isEmpty)
        let current = element("preview-" + name)
        XCTAssertTrue(current.waitForExistence(timeout:5))
        XCTAssertTrue(current.isSelected && current.isHittable)
        centeredPreview(name)
        shot("051-centered-material",delay:1)

        returnToSkins()
        XCTAssertTrue(element("skin-Graphite").waitForExistence(timeout:5))
        XCTAssertTrue(element("skin-Graphite").isSelected)
        tap("options-close")
        expect("weather-details","21°C")
        app.terminate()
        launch(fresh:false)
        tap("weather-options")
        XCTAssertTrue(element("skin-Graphite").isSelected)
    }

    func test8CompareTermsAndCancel() {
        launch(options:["-offline"])
        tap("weather-options")
        tap("options-plans")
        tap("demo-details")
        expect("demo-annual-total","$19.98")
        tap("demo-review-Super Monthly")
        expect("demo-annual-total","$83.76")
        shot("052-demo-comparison")
        tap("demo-review-cancel")
        XCTAssertTrue(element("demo-review-cancel").waitForNonExistence(timeout:5))
        XCTAssertFalse(element("demo-Super").exists)
        tap("demo-details")
        expect("demo-annual-total","$19.98")
        tap("demo-review-Super Yearly")
        expect("demo-annual-total","$39.98")
        shot("053-demo-annual")
        tap("demo-review-apply")
        XCTAssertTrue(element("demo-review-apply").waitForNonExistence(timeout:5))
        XCTAssertTrue(element("demo-Super").isSelected && element("demo-yearly").isSelected)
        tap("demo-monthly")
        XCTAssertTrue(element("demo-monthly").isSelected)
        tap("demo-details")
        expect("demo-annual-total","$83.76")
        tap("demo-review-Super Yearly")
        tap("demo-review-cancel")
        XCTAssertTrue(element("demo-review-cancel").waitForNonExistence(timeout:5))
        XCTAssertTrue(element("demo-monthly").isSelected)
        shot("054-retained-demo-draft")
        tap("demo-close")
        app.terminate()
        launch(fresh:false)
        tap("weather-options")
        tap("options-plans")
        tap("demo-restore")
        acknowledge("No saved demo")
    }

    func test6CancelAndRestoreDemo() {
        launch()
        tap("weather-options"); tap("options-plans")
        tap("demo-continue"); tap("demo-plans")
        expect("demo-continue","Continue")
        shot("044-plan-canceled")
        tap("demo-restore")
        XCTAssertTrue(app.alerts.firstMatch.staticTexts["No saved demo"].waitForExistence(timeout:5))
        shot("045-no-demo-to-restore")
        acknowledge("No saved demo")
        tap("demo-continue")
        acknowledge("Demo unlocked")
        XCTAssertTrue(element("demo-insert").waitForExistence(timeout:6))
        tap("demo-skip")
        expect("weather-condition","Cloudy")
        app.terminate(); launch(fresh:false)
        tap("weather-options"); tap("options-plans"); tap("demo-restore")
        XCTAssertTrue(app.alerts.firstMatch.staticTexts["Demo restored"].waitForExistence(timeout:5))
        shot("046-demo-restored")
        acknowledge("Demo restored")
        XCTAssertTrue(element("demo-insert").waitForExistence(timeout:6))
        tap("demo-skip")
        expect("weather-condition","Cloudy")
    }
}
