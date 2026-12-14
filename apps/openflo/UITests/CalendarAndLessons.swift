import XCTest

extension OpenFloUITests {
    func testCalendar(){
        launch(mid:true)
        shot(133,"current-day","today-title")
        tap("calendar");shot(134,"month","date-2024-03-15")
        tap("edit-dates")
        let current = need("period-date-2024-03-15")
        XCTAssertTrue(current.wait(for: \.isHittable, toEqual: true, timeout: 4))
        shot(135,"calendar-edit","period-save")
        app.swipeDown(velocity:.slow)
        visible("period-date-2024-02-06");shot(136,"earlier-month")
        tap("period-date-2024-02-06");tap("period-date-2024-02-07")
        shot(137,"period-edit")
        tap("period-save")
        shot(138,"calendar-saving","calendar-update-1")
        shot(139,"calendar-progress","calendar-update-2")
        shot(140,"calendar-updated","calendar-update-3")
        tap("Year");shot(141,"year-view","month-2024-03-01")
        tap("month-2024-03-01");tap("date-2024-03-03")
        shot(142,"earlier-date","calendar-entry")
        tap("calendar-entry");tap("tag-Medium")
        shot(143,"logged-flow");tap("entry-apply")
    }

    func testCategoryOrder(){
        launch(mid:true)
        tap("calendar");tap("date-2024-03-03")
        shot(142,"category-date","calendar-entry")
        tap("calendar-entry");tap("tag-Medium")
        shot(143,"category-start","edit-categories");tap("edit-categories")
        shot(144,"category-list","suggested-toggle");toggle("suggested-toggle")
        shot(145,"manual-categories","category-Mood")
        let a=visible("category-Mood")
        let previous=visible("category-Intimacy")
        // The inset list handle is centered 48 pt from the screen edge.
        // Move past the next center without reaching the third row.
        let screen = app.frame
        let x = screen.width - 48
        let start = previous.frame.midY - screen.minY
        let next = a.frame.midY - screen.minY
        XCTAssertLessThan(start, next)
        let origin = app.coordinate(withNormalizedOffset:.zero)
        let from = origin.withOffset(CGVector(dx:x,dy:start))
        let to = origin.withOffset(CGVector(dx:x,dy:next + (next-start)*0.25))
        proof("reorder-begin")
        from.press(forDuration:0.75,thenDragTo:to,withVelocity:.slow,thenHoldForDuration:1.1)
        shot(147,"reordered")
        XCTAssertLessThan(a.frame.midY,previous.frame.midY)
        let pregnancy=visible("category-Pregnancy test")
        let remove=app.coordinate(withNormalizedOffset:.zero).withOffset(CGVector(dx:41,dy:pregnancy.frame.midY))
        remove.tap()
        shot(148,"delete-option","Delete");tap("Delete")
        XCTAssertTrue(pregnancy.waitForNonExistence(timeout:4))
        shot(149,"category-hidden");tap("category-done")
        shot(150,"reordered-entry","tag-Medium")
        tap("tag-Headache");shot(151,"headache");tap("entry-apply")

        // Verify the stored list in a new editor, independent of the row animation.
        app.terminate()
        launch(reset:false,mid:true)
        tap("calendar");tap("date-2024-03-03")
        tap("calendar-entry");tap("edit-categories")
        XCTAssertLessThan(visible("category-Mood").frame.midY,visible("category-Intimacy").frame.midY)
        XCTAssertFalse(find("category-Pregnancy test").exists)
        tap("category-done")
    }

    func testInsightsAndPlanning(){
        launch(period:true,extra:["-slow-materials"])
        shot(65,"before-insights","battery-open")
        tap("tab-Insights");shot(152,"insights","insights-search")
        app.swipeUp(velocity:.slow);shot(153,"insights-next")
        app.swipeUp();shot(154,"insights-more")
        tap("tab-Insights");shot(155,"shortcuts","shortcut-plans")
        tap("shortcut-plans");shot(156,"loading-article","reading-loading")
        XCTAssertTrue(find("reading-loading").waitForNonExistence(timeout:6))
        shot(157,"planning","reading-hero");tap("question-0")
        shot(158,"question");app.swipeUp(velocity:.slow);shot(159,"expanded")
        app.swipeUp(velocity:.slow);shot(160,"related")
        app.swipeUp();shot(161,"reading-end")
    }

    func testSearchQuestionsAndClearAnExpandedAnswer() {
        launch(mid: true)
        tap("tab-Insights")
        tap("shortcut-plans")
        need("reading-hero")
        let search = app.textFields["topic-query"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 7))
        XCTAssertTrue(search.isHittable)
        tap("question-0")
        let firstAnswer = app.staticTexts.matching(
            NSPredicate(format: "label BEGINSWITH %@", "A clinician can help you review")
        ).firstMatch
        XCTAssertTrue(firstAnswer.waitForExistence(timeout: 5))
        enter("topic-query", "calendar")
        XCTAssertTrue(find("question-0").waitForNonExistence(timeout: 5))
        need("question-1")
        XCTAssertTrue(firstAnswer.waitForNonExistence(timeout: 5))
        search.typeText("xyz")
        XCTAssertTrue(app.staticTexts["No matching questions."].waitForExistence(timeout: 5))
        let clear = app.buttons["Clear"].firstMatch
        XCTAssertTrue(clear.waitForExistence(timeout: 5))
        clear.tap()
        for index in 0...2 { need("question-\(index)") }
        XCTAssertFalse(firstAnswer.exists, "Clearing a filter should not reopen a dismissed answer")
    }

    func testCoursePlayback(){
        launch(mid:true,extra:["-slow-materials"])
        tap("tab-Insights")
        shot(155,"before-syllabus","shortcut-plans")
        visible("lesson-method")
        shot(162,"course-card","lesson-method")
        tap("lesson-method")
        XCTAssertTrue(find("reading-loading").waitForNonExistence(timeout:6))
        shot(163,"course","episode-0")
        visible("episode-4");shot(164,"syllabus")
        tap("episode-1");shot(165,"lesson-wait","lesson-loading")
        shot(166,"lesson-video","lesson-toggle")
        tap("lesson-toggle")
        shot(167,"lesson-paused","lesson-slider")
        tap("lesson-mute");tap("lesson-captions");tap("lesson-captions")
        app.sliders.firstMatch.adjust(toNormalizedSliderPosition:0.5)
        tap("lesson-text");proof("transcript",waiting:"transcript-close");tap("transcript-close")
        tap("lesson-close");shot(168,"lesson-resume","episode-1")
    }

    func testUnavailableLesson(){
        launch(mid:true,extra:["-missing-lesson"])
        tap("tab-Insights");tap("lesson-method");tap("episode-0")
        proof("offline-fallback",waiting:"lesson-unavailable");tap("lesson-close")
        need("episode-0")
    }

    func testReadingSaveAndRules(){
        launch(mid:true)
        tap("tab-Insights");visible("lesson-irregular");shot(154,"before-article")
        tap("lesson-irregular")
        shot(169,"irregular","article-save");tap("article-save")
        tap("read-article");shot(170,"article")
        back();tap("flo-close");tap("tab-Insights")
        shot(155,"before-bookmarks","shortcut-plans");tap("bookmarks")
        shot(171,"saved","lesson-irregular")
        tap("flo-close");shot(155,"before-inbox","insights-inbox")
        tap("insights-inbox");shot(172,"notices","notice-rules")
        tap("notice-rules");shot(173,"rules")
        app.swipeUp(velocity:.fast);shot(174,"rules-more")
    }
}
