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

    // Verify the text itself is fully readable on opening, without a test swipe.
    // Static article text has no tap action. Use the reader's actionable Close
    // control and the visible match marker to detect a covered or stale reader.
    private func assertOpenMatch(_ text: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let close = need("search-reader-close", file: file, line: line)
        XCTAssertTrue(close.wait(for: \.isHittable, toEqual: true, timeout: 4), file: file, line: line)
        let marker = app.descendants(matching: .any).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "reading-match-")
        ).firstMatch
        XCTAssertTrue(marker.waitForExistence(timeout: 4), file: file, line: line)
        XCTAssertTrue(marker.wait(for: \.isHittable, toEqual: true, timeout: 4), file: file, line: line)
        XCTAssertFalse(app.keyboards.firstMatch.exists, "Keyboard obscures the reader", file: file, line: line)
        let top = close.frame.maxY
        let viewport = CGRect(x: app.frame.minX, y: top, width: app.frame.width,
                              height: max(0, app.frame.maxY - top))
        let label = text.frame
        XCTAssertFalse(label.isEmpty, file: file, line: line)
        XCTAssertTrue(viewport.contains(label), "Text \(label) outside reader \(viewport)", file: file, line: line)
        XCTAssertGreaterThanOrEqual(label.minY, marker.frame.minY, file: file, line: line)
    }

    func testInsightsSearchRelatedBookmarkRoundTrip() {
        launch(mid: true)
        tap("tab-Insights")
        enter("insights-search", "zzzzzz")
        need("insights-no-results")
        tap("insights-clear")
        need("shortcut-plans")

        // This phrase occurs in one example answer and in no title or summary.
        let phrase = "earlier dates"
        enter("insights-search", phrase)
        let result = visible("result-plans")
        XCTAssertTrue(result.label.localizedCaseInsensitiveContains(phrase))
        result.tap()
        need("search-reader-close")
        let answer = app.staticTexts["answer-1"].firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 5))
        XCTAssertTrue(answer.label.localizedCaseInsensitiveContains(phrase))
        assertOpenMatch(answer)
        proof("insights-search-answer")

        let middle = visible("lesson-estimate-topic-cycle")
        middle.swipeLeft(velocity: .slow)
        let card = visible("lesson-testing-topic-cycle")
        let before = card.frame
        card.tap()
        need("flo-close")
        let bookmarks = app.buttons.matching(identifier: "article-save")
        let save = bookmarks.firstMatch
        XCTAssertTrue(save.wait(for: \.isHittable, toEqual: true, timeout: 5))
        XCTAssertEqual(bookmarks.count, 1, "Only the presented reader should offer a bookmark")
        XCTAssertEqual(save.label, "Bookmark")
        save.tap()
        let marked = bookmarks.matching(NSPredicate(format: "label == %@", "Remove bookmark")).firstMatch
        XCTAssertTrue(marked.waitForExistence(timeout: 6))
        XCTAssertTrue(marked.isHittable)
        proof("insights-related-bookmarked")
        tap("flo-close")

        let returned = need("lesson-testing-topic-cycle")
        XCTAssertTrue(returned.wait(for: \.isHittable, toEqual: true, timeout: 4))
        XCTAssertLessThan(abs(returned.frame.midX - before.midX), 24)
        XCTAssertLessThan(abs(returned.frame.midY - before.midY), 42)
        XCTAssertTrue(answer.exists, "Visiting a related article should leave the answer expanded")
        proof("insights-related-return")
        tap("search-reader-close")
        XCTAssertEqual(need("insights-search").value as? String, phrase)
        need("result-plans")

        app.terminate()
        launch(reset: false, mid: true)
        tap("tab-Insights")
        tap("bookmarks")
        tap("lesson-testing")
        XCTAssertEqual(need("article-save").label, "Remove bookmark")
        tap("article-save")
        XCTAssertTrue(need("article-save").wait(for: \.label, toEqual: "Bookmark", timeout: 3))
        tap("flo-close")
        need("bookmarks-empty")
        XCTAssertFalse(find("lesson-testing").exists)
        proof("insights-bookmarks-empty")
    }

    func testInsightsHeadingOpensLongReadSection() {
        launch(mid: true)
        tap("tab-Insights")
        enter("insights-search", "Name one color")
        tap("result-rest")
        let match = need("reading-match-1")
        XCTAssertTrue(match.wait(for: \.isHittable, toEqual: true, timeout: 4))
        let heading = app.staticTexts["reading-heading-1"].firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout: 4))
        XCTAssertEqual(heading.label, "Name one color")
        assertOpenMatch(heading)
        proof("insights-heading-match")
        tap("search-reader-close")
        XCTAssertEqual(need("insights-search").value as? String, "Name one color")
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

    private func reopenCourse(missing: Bool = false) {
        app.terminate()
        launch(reset: false, mid: true, extra: missing ? ["-missing-lesson"] : [])
        tap("tab-Insights")
        tap("lesson-method")
        need("episode-0")
    }

    func testLessonTranscriptSeekAndResume() {
        launch(mid: true)
        tap("tab-Insights")
        tap("lesson-method")
        let episode = visible("episode-1")
        let originalY = episode.frame.midY
        XCTAssertEqual(episode.value as? String, "Not started")
        episode.tap()
        tap("lesson-toggle")
        XCTAssertEqual(need("lesson-toggle").label, "Play")
        tap("lesson-mute")
        XCTAssertEqual(need("lesson-mute").label, "Unmute")
        tap("lesson-captions")
        XCTAssertEqual(need("lesson-captions").value as? String, "Off")
        XCTAssertTrue(find("lesson-caption").waitForNonExistence(timeout: 3))
        tap("lesson-captions")
        tap("lesson-text")
        let cue = visible("transcript-jump-1")
        let text = cue.label
        XCTAssertEqual(cue.value as? String, "00:08")
        cue.tap()
        let position = need("lesson-position")
        XCTAssertTrue(position.wait(for: \.label, toEqual: "00:08 / 00:24", timeout: 4))
        XCTAssertTrue(text.contains(need("lesson-caption").label))
        XCTAssertEqual(need("lesson-toggle").label, "Play")
        XCTAssertEqual(need("lesson-mute").label, "Unmute")
        proof("transcript-position")
        tap("lesson-close")
        let saved = need("episode-1")
        XCTAssertTrue(saved.wait(for: \.isHittable, toEqual: true, timeout: 4))
        XCTAssertLessThan(abs(saved.frame.midY - originalY), 64)
        XCTAssertEqual(saved.value as? String, "Resume from 00:08")
        XCTAssertEqual(need("episode-0").value as? String, "Not started")
        proof("lesson-bookmark")

        reopenCourse(missing: true)
        tap("episode-1")
        need("lesson-unavailable")
        let fallback = visible("transcript-read")
        XCTAssertEqual(fallback.label, "Read transcript")
        fallback.tap()
        need("transcript-line-1")
        XCTAssertFalse(find("transcript-jump-1").exists)
        proof("transcript-without-video")
        tap("transcript-close")
        tap("lesson-close")
        XCTAssertEqual(need("episode-1").value as? String, "Resume from 00:08")

        reopenCourse()
        tap("episode-1")
        tap("lesson-toggle")
        let elapsed = need("lesson-position").label.prefix(5)
        guard elapsed.hasPrefix("00:"), let seconds = Int(elapsed.suffix(2)) else {
            return XCTFail("Missing playback time")
        }
        XCTAssertTrue((8...15).contains(seconds), "Playback should continue in the bookmarked section")
        XCTAssertTrue(text.contains(need("lesson-caption").label))
        proof("lesson-resumed-after-relaunch")
        tap("lesson-close")
        XCTAssertEqual(need("episode-0").value as? String, "Not started")
    }

    func testLessonCompletionAndReplay() {
        launch(mid: true)
        tap("tab-Insights")
        tap("lesson-method")
        tap("episode-0")
        tap("lesson-toggle")
        tap("lesson-text")
        tap("transcript-jump-2")
        XCTAssertTrue(need("lesson-position").wait(for: \.label, toEqual: "00:16 / 00:24", timeout: 4))
        tap("lesson-toggle")
        let replay = app.buttons.matching(NSPredicate(
            format: "identifier == %@ AND label == %@", "lesson-toggle", "Replay"
        )).firstMatch
        XCTAssertTrue(replay.waitForExistence(timeout: 15))
        XCTAssertEqual(need("lesson-position").label, "00:24 / 00:24")
        proof("lesson-complete")
        tap("lesson-close")
        XCTAssertEqual(need("episode-0").value as? String, "Watched")
        XCTAssertEqual(need("episode-1").value as? String, "Not started")
        reopenCourse()
        XCTAssertEqual(need("episode-0").value as? String, "Watched")
        tap("episode-0")
        tap("lesson-toggle")
        let elapsed = need("lesson-position").label.prefix(5)
        XCTAssertTrue(elapsed.hasPrefix("00:0"), "A finished video should open at the beginning")
        tap("lesson-close")
        XCTAssertEqual(need("episode-1").value as? String, "Not started")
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
