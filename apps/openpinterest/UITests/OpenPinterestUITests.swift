import XCTest

final class OpenPinterestUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
    }

    override func tearDownWithError() throws {
        XCUIDevice.shared.orientation = .portrait
    }

    private func launch(fresh:Bool = true,feed:Bool = true,args:[String] = []) {
        app.launchArguments = ["-checkpoints","-AppleLanguages","(en)","-AppleLocale","en_US"]+args
        if fresh { app.launchArguments.append("-fresh") }
        if feed { app.launchArguments.append("-feed") }
        app.launch()
        if feed { wait("tab-Home",timeout:20) }
    }

    private func element(_ id:String) -> XCUIElement {
        app.descendants(matching:.any)[id].firstMatch
    }

    @discardableResult
    private func wait(_ id:String,timeout:Double = 8,file:StaticString = #filePath,line:UInt = #line) -> XCUIElement {
        let item = element(id)
        XCTAssertTrue(item.waitForExistence(timeout:timeout),"Missing \(id)",file:file,line:line)
        return item
    }

    private func tap(_ id:String,file:StaticString = #filePath,line:UInt = #line) {
        wait(id,file:file,line:line).tap()
    }

    private func fill(_ id:String,_ text:String) {
        let item = wait(id)
        item.tap()
        item.typeText(text)
    }

    private func check(_ id:String,_ label:String) {
        let condition = XCTNSPredicateExpectation(predicate:NSPredicate(format:"label CONTAINS[c] %@",label),object:element(id))
        XCTAssertEqual(XCTWaiter.wait(for:[condition],timeout:6),.completed,"Missing \(label) at \(id)")
    }

    private func shot(_ name:String,delay:Double = 0.49) {
        Thread.sleep(forTimeInterval:delay)
        let capture = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        capture.name = "pinterest-\(name)--at-\(Int64(Date().timeIntervalSince1970*1000))"
        capture.lifetime = .keepAlways
        add(capture)
    }

    private func topBack() {
        let back = app.navigationBars.firstMatch.buttons.element(boundBy:0)
        XCTAssertTrue(back.waitForExistence(timeout:7))
        back.tap()
    }

    private func pressSystemAlert(_ title:String) {
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout:8))
        alert.buttons[title].tap()
    }

    private func dismissToast() {
        let item = element("dismiss-toast")
        if item.waitForExistence(timeout:1.4) && item.isHittable { item.tap() }
    }

    private func openLamp() {
        tap("tab-Search")
        fill("search-field","lamp\n")
        tap("result-pin-f0")
        check("pin-title","reading corner")
    }

    func test1CreateProfileAndChooseTopics() {
        launch(feed:false,args:["-slow-profile-save"])
        wait("signup",timeout:20)
        shot("001-welcome-mosaic")
        tap("signup")
        wait("setup-field")
        XCTAssertFalse(element("setup-next").isEnabled)
        shot("002-address-step")
        tap("example-address")
        XCTAssertTrue(element("setup-next").isEnabled)
        shot("003-sample-email")
        tap("setup-next")
        wait("profile-saving")
        shot("004-saving-profile",delay:0.04)
        wait("preview-name")
        shot("005-profile-name")
        tap("preview-name")
        shot("006-name-preview")
        fill("setup-field","Sage West")
        shot("007-fictional-name")
        tap("setup-next")
        shot("008-age-step")
        fill("setup-field","27")
        shot("009-example-age")
        tap("setup-next")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout:6))
        shot("010-local-reminders")
        pressSystemAlert("Skip")
        wait("profile-skip")
        shot("011-optional-profile")
        tap("profile-skip")
        wait("country-select")
        shot("012-choose-country")
        tap("country-select")
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout:5))
        search.tap(); search.typeText("France")
        tap("region-FR")
        check("country-select","France")
        tap("setup-next")
        wait("topic-count")
        shot("013-pick-topics")
        for topic in ["Photography","Design","Art","Astronomy","Animals"] { tap("topic-"+topic) }
        check("topic-count","5 selected")
        XCTAssertTrue(element("topic-Animals").isSelected)
        tap("topic-Animals")
        check("topic-count","4 selected")
        XCTAssertFalse(element("topic-Animals").isSelected)
        XCTAssertFalse(element("topics-next").isEnabled)
        shot("024-topic-removed")
        tap("topic-Animals")
        XCTAssertTrue(element("topics-next").isEnabled)
        shot("014-five-topics")
        tap("topics-next")
        let first = wait("preparing-first")
        XCTAssertFalse(first.frame.isEmpty)
        XCTAssertTrue(app.frame.contains(first.frame), "The headline must remain above the tile placeholders")
        shot("015-preparing-grid",delay:0.21)
        let second = wait("preparing-second")
        XCTAssertTrue(app.frame.contains(second.frame))
        shot("016-selected-image",delay:0.30)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout:8))
        shot("017-private-activity")
        pressSystemAlert("No thanks")
        wait("feed-roll")
        shot("018-personalized-feed",delay:0.93)
        tap("tab-Saved")
        check("profile-name","Sage West")
        app.terminate()
        launch(fresh:false,feed:false)
        wait("feed-roll",timeout:14)
        shot("025-home-after-launch")
    }

    func test2InvalidInputAndInterruptedProfile() {
        launch(feed:false)
        tap("signup")
        fill("setup-field","invalid")
        XCTAssertFalse(element("setup-next").isEnabled)
        shot("026-invalid-address")
        tap("keyboard-close")
        shot("027-keyboard-dismissed")
        tap("setup-clear")
        tap("example-address")
        tap("setup-next")
        wait("preview-name")
        fill("setup-field","Hazel Lee")
        tap("setup-back")
        XCTAssertTrue(element("setup-next").isEnabled)
        tap("setup-next")
        wait("preview-name")
        app.terminate()
        launch(fresh:false,feed:false)
        let field = wait("setup-field",timeout:14)
        XCTAssertEqual(field.value as? String,"Hazel Lee")
        shot("028-continued-profile")
        tap("setup-back"); tap("setup-back")
        tap("guest")
        wait("feed-roll")
    }

    func test3BrowseDetailAndRelated() {
        launch()
        tap("feed-roll")
        check("pin-title","rhythm")
        shot("029-tall-pin")
        tap("detail-like")
        tap("expand-caption")
        shot("030-description")
        tap("pin-follow")
        tap("pin-curator")
        wait("creator-follow")
        shot("031-creator")
        topBack()
        let related = app.buttons.matching(NSPredicate(format:"identifier BEGINSWITH 'related-pin-'")).firstMatch
        for _ in 0..<4 where !related.isHittable { app.swipeUp() }
        XCTAssertTrue(related.waitForExistence(timeout:6))
        let initial = element("pin-title").label
        related.tap()
        wait("open-image")
        XCTAssertNotEqual(element("pin-title").label,initial)
        shot("032-related-image")
        tap("detail-back")
        check("pin-title","rhythm")
        tap("detail-back")
        wait("feed-roll")
        shot("033-feed-restored")
        app.swipeUp()
        shot("034-more-pins")
        tap("home-topics")
        tap("home-Photography")
        wait("feed-pin-f17")
        shot("035-photography")
        tap("browse")
        tap("watch")
        wait("watch-feed")
        shot("021-watch")
        let follow = wait("watch-follow-roll")
        XCTAssertTrue(follow.isSelected)
        XCTAssertEqual(follow.label, "Following")
        let motion = element("watch-motion-roll")
        if motion.exists {
            motion.tap()
            XCTAssertEqual(motion.label, "Animate")
            XCTAssertTrue(app.staticTexts["Paused"].firstMatch.exists)
            let progress = wait("watch-progress-roll")
            let start = progress.coordinate(withNormalizedOffset: CGVector(dx: 0.26, dy: 0.5))
            let finish = progress.coordinate(withNormalizedOffset: CGVector(dx: 0.72, dy: 0.5))
            start.press(forDuration: 0.12, thenDragTo: finish)
            let position = progress.value as? String ?? ""
            let percent = Int(position.dropLast()) ?? -1
            XCTAssertTrue((62...82).contains(percent), "Unexpected seek position \(position)")
            Thread.sleep(forTimeInterval: 0.35)
            XCTAssertEqual(progress.value as? String, position)
            motion.tap()
            XCTAssertEqual(motion.label, "Pause")
        } else {
            XCTAssertTrue(app.staticTexts["Poster"].firstMatch.exists)
        }
        tap("watch-creator-roll")
        wait("creator-follow")
        shot("070-watch-creator")
        topBack()
        wait("watch-feed")
        app.swipeUp()
        shot("036-next-poster")
        tap("browse")
        tap("feed-pin-f17")
        wait("open-image")
        let origin = app.coordinate(withNormalizedOffset:CGVector(dx:0.066,dy:0.55))
        origin.press(forDuration:0.12,thenDragTo:app.coordinate(withNormalizedOffset:CGVector(dx:0.81,dy:0.55)))
        wait("feed-pin-f17")
        shot("037-edge-return")
    }

    func test4VisualAndTextSearch() {
        launch()
        openLamp()
        shot("038-minimal-interior")
        tap("open-image")
        tap("viewer-colors")
        wait("viewer-swab-0")
        shot("019-color-spots")
        tap("viewer-close")
        tap("pin-color")
        wait("sample-0")
        tap("sample-0")
        shot("039-visual-matches")
        tap("sample-7")
        shot("040-color-selected")
        tap("refine-color")
        wait("clear-visual")
        shot("041-refine")
        tap("search-back")
        topBack()
        tap("term-chair")
        wait("result-pin-f0")
        shot("042-related-search")
        tap("search-back"); tap("detail-back")
        tap("clear-search")
        fill("search-field","rose\n")
        wait("result-pin-f18")
        shot("043-roses")
        tap("search-color-Black")
        wait("empty-search")
        XCTAssertTrue(wait("filter-reset").isHittable)
        shot("044-no-match")
        tap("filter-reset")
        wait("result-pin-f18")
        tap("clear-search")
        tap("delete-search-rose")
        XCTAssertFalse(element("recent-rose").exists)
        shot("045-remove-history-item")
        tap("clear-history")
        XCTAssertFalse(element("recent-chair").exists)
        shot("046-discovery")
    }

    func test5CreateSaveSectionMoveAndUndo() {
        launch()
        tap("feed-pin-f17")
        tap("detail-save")
        wait("new-board")
        shot("047-choose-board")
        tap("new-board")
        fill("board-name","High country")
        shot("048-create-board")
        tap("board-create")
        check("detail-save","Saved")
        shot("049-saved")
        dismissToast()
        tap("detail-save")
        tap("destination-High country")
        tap("new-section")
        fill("section-name","Alpine")
        shot("050-new-section")
        tap("section-create")
        dismissToast()
        tap("detail-save")
        tap("destination-High country")
        tap("choose-section-Alpine")
        dismissToast()
        tap("detail-back")
        let tile = wait("feed-pin-f17")
        XCTAssertEqual(tile.value as? String,"Saved")
        tap("tab-Saved")
        tap("board-High country")
        check("board-count","1 pin")
        tap("board-section-Alpine")
        wait("board-pin-pin-f17")
        shot("051-one-section-pin")
        tap("move-pin-f17")
        tap("destination-Weekend plans")
        wait("undo-board-change")
        shot("052-moved")
        tap("undo-board-change")
        wait("board-pin-pin-f17")
        shot("053-undone")
        app.terminate()
        launch(fresh:false)
        tap("tab-Saved")
        tap("board-High country")
        tap("board-section-Alpine")
        wait("board-pin-pin-f17")
        check("board-count","1 pin")
        shot("054-reopened-board")
    }

    func test6ComposeAndKeepLocalDraft() {
        launch()
        tap("tab-Create")
        tap("create-Collage")
        wait("collage-start")
        shot("020-collage-start")
        tap("collage-start")
        tap("scrap-pin-f17")
        wait("piece-up")
        tap("collage-add")
        tap("scrap-roll")
        wait("piece-down")
        shot("055-two-pieces")
        tap("piece-down"); tap("piece-rotate")
        let paper = wait("collage-paper")
        let from = paper.coordinate(withNormalizedOffset:CGVector(dx:0.78,dy:0.54))
        let to = paper.coordinate(withNormalizedOffset:CGVector(dx:0.68,dy:0.71))
        from.press(forDuration:0.16,thenDragTo:to)
        shot("056-transformed")
        tap("collage-undo"); tap("collage-redo")
        tap("collage-text")
        fill("collage-words","Field notes")
        tap("collage-insert-text")
        shot("057-caption")
        tap("collage-layers")
        let caption = app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "Field notes")).firstMatch
        XCTAssertTrue(caption.waitForExistence(timeout:6))
        XCTAssertTrue(caption.isSelected)
        shot("058-layers")
        app.buttons["Done"].firstMatch.tap()
        tap("collage-next")
        fill("collage-title","Mountain light")
        shot("059-local-preview")
        tap("save-collage")
        wait("collage-Mountain light")
        dismissToast()
        shot("022-created-profile")
        tap("tab-Create"); tap("create-Collage")
        tap("collage-add"); tap("scrap-pin-f17")
        tap("collage-close")
        XCTAssertTrue(app.buttons["Discard changes"].firstMatch.waitForExistence(timeout:6))
        shot("060-discard-other")
        app.buttons["Discard changes"].firstMatch.tap()
        wait("collage-Mountain light")
        app.terminate(); launch(fresh:false,args:["-blocked-collage-replacement"])
        tap("tab-Saved"); tap("profile-Created")
        tap("collage-Mountain light")
        tap("collage-next")
        XCTAssertEqual(wait("collage-title").value as? String,"Mountain light")
        XCTAssertTrue(wait("export-collage").isHittable)
        shot("061-reopened-collage")
        tap("save-collage")
        XCTAssertTrue(app.alerts["Collage not saved"].waitForExistence(timeout:6))
        shot("081-failed-replacement")
        app.alerts.firstMatch.buttons["OK"].tap()
        XCTAssertEqual(wait("collage-title").value as? String,"Mountain light")
        tap("save-collage")
        wait("collage-Mountain light")
        app.terminate(); launch(fresh:false)
        tap("tab-Saved"); tap("profile-Created")
        wait("collage-Mountain light")
        XCTAssertEqual(app.descendants(matching:.any).matching(identifier:"collage-Mountain light").count,1)
        shot("082-resaved-single-copy")
    }

    func test7ProfilePrivacyAndDeletion() {
        launch()
        tap("tab-Saved")
        shot("062-saved-profile")
        tap("board-Color studies")
        tap("board-edit")
        let name = wait("edit-title")
        name.tap()
        name.typeText(" II")
        tap("edit-secret")
        shot("063-edited-privacy")
        tap("apply-board")
        check("board-title","II")
        dismissToast()
        shot("064-renamed-board")
        tap("board-edit")
        tap("delete-board")
        XCTAssertTrue(app.buttons["Delete local board"].firstMatch.waitForExistence(timeout:6))
        shot("065-confirm-deletion")
        app.buttons["Delete local board"].firstMatch.tap()
        wait("board-Weekend plans")
        shot("066-other-board-remains")
        app.terminate(); launch(fresh:false)
        tap("tab-Saved")
        wait("board-Weekend plans")
        XCTAssertFalse(element("board-Color studies II").exists)
        tap("board-Weekend plans")
        check("board-count","5 pins")
        shot("067-other-pins")
    }

    func test9PinpointColorAndPanLimits() throws {
        launch()
        openLamp()
        tap("open-image")
        let image = wait("viewer-image")
        XCTAssertEqual(image.value as? String,"100%")
        image.doubleTap()
        let reset = wait("viewer-reset")
        XCTAssertEqual(image.value as? String,"230%")
        let start = image.coordinate(withNormalizedOffset:CGVector(dx:0.76,dy:0.64))
        let end = image.coordinate(withNormalizedOffset:CGVector(dx:0.13,dy:0.34))
        start.press(forDuration:0.08,thenDragTo:end)
        XCTAssertEqual(image.value as? String,"230%")
        shot("071-zoomed-photo")
        reset.tap()
        XCTAssertTrue(reset.waitForNonExistence(timeout:4))
        XCTAssertEqual(image.value as? String,"100%")
        tap("viewer-colors")
        let marker = wait("viewer-swab-0")
        let shade = try XCTUnwrap(marker.value as? String)
        XCTAssertTrue(shade.hasPrefix("#"))
        marker.tap()
        check("clear-visual",shade)
        shot("072-spot-results")
        tap("search-back")

        tap("pin-color")
        tap("sample-0")
        let previous = wait("color-value").label
        let photo = wait("color-image")
        let from = photo.coordinate(withNormalizedOffset:CGVector(dx:0.32,dy:0.71))
        let to = photo.coordinate(withNormalizedOffset:CGVector(dx:0.72,dy:0.94))
        from.press(forDuration:0.12,thenDragTo:to)
        XCTAssertTrue(element("sample-0").wait(for:\.isSelected,toEqual:false,timeout:4))
        let picked = wait("color-value").label
        XCTAssertNotEqual(previous,picked)
        XCTAssertTrue(picked.hasPrefix("#"))
        shot("073-custom-shade")
        tap("refine-color")
        check("clear-visual",picked)
        shot("074-picked-color-results")
        tap("search-back")
        XCTAssertEqual(wait("color-value").label,picked)
        tap("sample-0")
        XCTAssertEqual(wait("color-value").label,previous)
    }

    func testTemplateCaptionUndoAndReopen() {
        launch()
        tap("tab-Create")
        tap("create-Collage")
        tap("collage-templates")
        wait("starter-0")
        shot("077-editable-templates")
        tap("starter-0")
        wait("piece-edit-text")
        XCTAssertTrue(wait("collage-undo").isEnabled)
        shot("078-wild-garden")
        tap("collage-undo")
        wait("collage-start")
        XCTAssertFalse(wait("collage-next").isEnabled)
        tap("collage-redo")
        XCTAssertTrue(wait("collage-next").isEnabled)
        tap("collage-layers")
        let original = app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "Wild garden")).firstMatch
        XCTAssertTrue(original.waitForExistence(timeout:6))
        original.tap()
        tap("piece-edit-text")
        fill("collage-words"," notes")
        tap("collage-insert-text")
        tap("collage-layers")
        let edited = app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "notes")).firstMatch
        XCTAssertTrue(edited.waitForExistence(timeout:6))
        XCTAssertTrue(edited.isSelected)
        shot("079-edited-caption")
        app.buttons["Done"].firstMatch.tap()
        tap("collage-next")
        fill("collage-title","Spring collection")
        tap("save-collage")
        wait("collage-Spring collection")
        app.terminate()
        launch(fresh:false)
        tap("tab-Saved")
        tap("profile-Created")
        tap("collage-Spring collection")
        tap("collage-layers")
        XCTAssertTrue(edited.waitForExistence(timeout:6))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format:"label CONTAINS[c] %@", "apricot spiral")).firstMatch.waitForExistence(timeout:6))
        shot("080-reopened-template")
    }

    func testProductStudySavesToBoard() {
        launch()
        tap("tab-Search")
        fill("search-field","porcelain\n")
        tap("result-pin-l47")
        tap("product-open")
        check("product-title","porcelain vase")
        check("product-price","140")
        check("product-sample","Fictional listing")
        XCTAssertTrue(wait("product-source").isHittable)
        shot("023-sample-product")
        tap("product-details")
        check("product-dimensions","32 cm")
        shot("075-product-dimensions")
        tap("product-save")
        tap("destination-Weekend plans")
        check("product-save","Saved")
        tap("product-close")
        check("detail-save","Saved")
        app.terminate()
        launch(fresh:false)
        tap("tab-Saved")
        tap("board-Weekend plans")
        check("board-count","6 pins")
        wait("board-pin-pin-l47")
        shot("076-product-reopened")
    }

    private func checkLandscape() {
        let turned = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in self.app.frame.width > self.app.frame.height },
            object: app
        )
        XCTAssertEqual(XCTWaiter.wait(for: [turned], timeout: 8), .completed)
    }

    func testLandscapeGuestEntryWithLargerText() {
        launch(feed: false, args: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"])
        wait("signup", timeout: 20)
        XCUIDevice.shared.orientation = .landscapeLeft
        let guest = wait("guest")
        checkLandscape()
        if !guest.isHittable { app.swipeUp() }
        XCTAssertTrue(guest.isHittable)
        XCTAssertGreaterThanOrEqual(guest.frame.height, 44)
        guest.tap()
        wait("tab-Home", timeout: 20)
        XCTAssertFalse(element("setup-field").exists)
        XCUIDevice.shared.orientation = .portrait
        app.terminate()
        launch(fresh: false, feed: false)
        wait("tab-Home")
        XCTAssertFalse(element("signup").exists)
    }

    func test8LargeTextAndMissingImage() {
        launch(args:["-missing-photo","-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryXXXL"])
        wait("feed-pin-f17")
        shot("068-unavailable-image")
        XCUIDevice.shared.orientation = .landscapeLeft
        checkLandscape()
        shot("069-grid-rotation",delay:1.1)
        XCUIDevice.shared.orientation = .portrait
    }
}
