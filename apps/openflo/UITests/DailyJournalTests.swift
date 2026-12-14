import XCTest

extension OpenFloUITests {
    func testTodayAndCycleDetail(){
        launch()
        shot(63,"today","cycle-info")
        tap("cycle-info")
        shot(73,"cycle-explanation","flo-close")
        app.swipeUp(velocity:.slow)
        shot(74,"cycle-links","guide-cycle")
        tap("flo-close")
        tap("period-log");shot(75,"log-period","period-save");tap("period-save")
        shot(76,"updating","updating");shot(77,"updated","updated")
        shot(64,"assistant","skip-assistant")
        let assistant = need("skip-assistant")
        assistant.tap()
        XCTAssertTrue(assistant.waitForNonExistence(timeout: 5))
        XCTAssertTrue(need("battery-open").wait(for: \.isHittable, toEqual: true, timeout: 4))
        // The card's exit animation may finish after its accessibility node disappears.
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.7))
        shot(65,"period","battery-open")
        app.swipeUp(velocity:.slow);visible("hero-article")
        shot(66,"learning")
        visible("lower-checkin");shot(67,"questions")
        visible("open-report");shot(68,"stats")
        visible("history");shot(69,"history-section")
        visible("sleep-report");shot(70,"sleep-section")
        visible("open-graphs");shot(71,"trends")
        // The final card is below the trend graph. A fast fling can bounce back,
        // leaving its action behind the tab bar. Advance through the last card
        // in short drags and check that the button is fully clear of the bar.
        let observation = find("view-battery")
        for _ in 0..<5 {
            if observation.exists, observation.isHittable,
               observation.frame.maxY < app.frame.maxY - 93 { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.74, dy: 0.77))
                .press(forDuration: 0.08, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.74, dy: 0.52)),
                       withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        XCTAssertTrue(observation.exists && observation.isHittable)
        shot(72,"pattern-summary","view-battery")
        observation.tap()
        need("battery-tabs")
    }
    func testBatteryAndChat(){
        launch(period:true)
        shot(65,"before-battery","battery-open")
        tap("battery-open");shot(79,"battery","battery-tabs")
        app.swipeUp(velocity:.slow);shot(80,"battery-detail")
        tap("Chat");shot(81,"battery-chat","energy-boost");visible("energy-boost")
        shot(82,"prompts");tap("energy-boost")
        shot(83,"reviewing","energy-reading");shot(84,"answer","finish-chat")
        tap("finish-chat")
        need("battery-open")
    }
    func testNoRatingPeriod(){
        launch(extra:["-blank-today"])
        shot(63,"before-first-day","period-log")
        tap("period-log");shot(75,"select-first-day","period-save");tap("period-save")
        shot(76,"saving-first-day","updating");shot(77,"saved-first-day","updated")
        shot(78,"day-one","cycle-info")
        XCTAssertFalse(find("battery-open").exists)
    }
    func testEditDailyEntry(){
        launch(mid:true,extra:["-blank-today"])
        shot(85,"midcycle","rail-log");tap("rail-log")
        shot(86,"entry","top-tag-Calm");tap("top-tag-Calm");shot(87,"selected")
        tap("tag-Backache");shot(88,"backache")
        tap("tag-Taken on time");shot(89,"pill")
        tap("water-more");shot(90,"water")
        tap("water-more")
        tap("write-Weight");shot(91,"weight","measure-done");tap("measure-done")
        shot(92,"weight-saved","clear-Weight")
        tap("write-Temperature");shot(93,"temperature","measure-done")
        tap("measure-done");shot(94,"temperature-saved","clear-Temperature")
        visible("write-Notes");shot(95,"notes")
        tap("write-Notes");shot(96,"edit-note","private-note");enter("private-note","A little tired")
        shot(97,"typed");tap("note-done");shot(98,"entry-review","entry-apply")
        tap("entry-apply");shot(99,"forecast","updating");shot(100,"forecast-done","updated")
        if find("skip-assistant").waitForExistence(timeout:4) {tap("skip-assistant")}
        shot(101,"midcycle-saved","cycle-info")
        app.terminate()
        launch(sample:false,reset:false,mid:true)
        tap("rail-log")
        XCTAssertTrue(need("top-tag-Calm").isSelected)
        need("entry-close")
    }
    func testTestReading(){
        launch(mid:true)
        tap("rail-log");visible("record-test");shot(102,"test-section")
        tap("record-test");shot(103,"device","test-Strip")
        XCTAssertFalse(need("test-next").isEnabled)
        tap("test-Strip");shot(104,"strip");tap("test-next")
        shot(105,"shade","test-reading")
        app.sliders.firstMatch.adjust(toNormalizedSliderPosition:0.76)
        tap("test-reading");tap("Negative")
        shot(106,"reading");tap("test-save")
        tap("record-test");shot(107,"readings","tests-done");tap("tests-done")
        shot(108,"test-summary");tap("entry-apply")
    }
    func testPillReminder(){
        launch(mid:true)
        tap("rail-log");visible("remind-Pills");shot(109,"pill-reminder")
        tap("remind-Pills");toggle("reminder-switch")
        let field=visible("reminder-name")
        field.tap()
        if let existing=field.value as? String, !existing.isEmpty {
            field.typeText(String(repeating:XCUIKeyboardKey.delete.rawValue,count:existing.count))
        }
        shot(110,"new-pill")
        field.typeText("Pill 1\n");shot(111,"pill-name")
        visible("pill-icon-pills.fill");shot(112,"pill-options")
        tap("pill-icon-capsule.fill");shot(113,"pill-icon")
        tap("reminder-done");shot(114,"reminder-set","remind-Pills")
    }
    func testWaterSettings(){
        launch(mid:true)
        tap("rail-log")
        tap("water-more");tap("water-more")
        shot(115,"water-entry");tap("water-settings");shot(116,"water-settings","edit-water-reminder")
        tap("edit-water-reminder");shot(117,"drink-water","reminder-switch")
        toggle("reminder-switch");shot(118,"drink-water-on","reminder-end")
        tap("reminder-end")
        let wheel=app.pickerWheels.firstMatch
        XCTAssertTrue(wheel.waitForExistence(timeout:4))
        wheel.adjust(toPickerWheelValue:"7")
        shot(119,"end-time")
        tap("reminder-end")
        XCTAssertTrue((need("reminder-end").value as? String)?.contains("7:00") == true)
        shot(120,"end-time-set")
        tap("reminder-done");shot(121,"reminder-saved","water-save")
        tap("water-save");tap("entry-apply")
    }
    func testMeasurementCharts(){
        launch(mid:true)
        tap("rail-log")
        visible("chart-Weight");shot(115,"before-weight")
        tap("chart-Weight");shot(122,"weight-chart","trend-graph")
        tap("flo-close")
        visible("chart-Temperature");shot(115,"before-temperature")
        tap("chart-Temperature");shot(123,"temperature-chart","trend-graph")
        tap("flo-close");tap("entry-close")
    }
    func testTwoCardCheckIn(){
        launch(period:true)
        shot(65,"before-checkin","checkin")
        tap("checkin");shot(124,"snack","checkin-yes");tap("checkin-yes")
        shot(125,"cramps","checkin-no");tap("checkin-no");shot(126,"checkin-complete","checkin-done");tap("checkin-done")
        proof("checkin-returned",waiting:"profile")
    }
    func testDailyStory(){
        launch(period:true)
        shot(65,"before-story","story-period")
        tap("story-period");shot(127,"story","story-menu")
        tap("story-menu");shot(129,"story-menu","story-bookmark")
        tap("story-bookmark")
        tap("story-next");shot(128,"story-second","story-menu")
        tap("story-menu");XCTAssertEqual(need("story-bookmark").label,"Remove bookmark")
    }
    func testCycleHistoryAndSleep(){
        launch(period:true)
        visible("history");shot(69,"history-start")
        tap("history");shot(130,"cycle-history","flo-close");tap("flo-close")
        visible("sleep-report");shot(70,"sleep-start")
        tap("sleep-report");shot(131,"night-report","sleep-next");tap("sleep-next")
        shot(132,"night-report-details","sleep-back");tap("sleep-next")
    }
}
