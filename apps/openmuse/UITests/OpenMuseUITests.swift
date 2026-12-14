import XCTest

final class OpenMuseUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(fresh: Bool = true) {
        app.launchArguments = ["-checkpoints","-outbox","-AppleLanguages","(en)","-AppleLocale","en_US"]
        if fresh { app.launchArguments.append("-fresh") }
        app.launch()
        XCTAssertTrue(element("outbox-add").waitForExistence(timeout:20))
    }

    private func element(_ name: String) -> XCUIElement { app.descendants(matching:.any)[name].firstMatch }

    @discardableResult
    private func tap(_ name: String, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let item = element(name)
        XCTAssertTrue(item.waitForExistence(timeout:8),"Missing \(name)",file:file,line:line)
        item.tap()
        return item
    }

    private func shot(_ name: String) {
        Thread.sleep(forTimeInterval:0.5)
        let attachment = XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        attachment.name = "muse-\(name)--at-\(Int64(Date().timeIntervalSince1970*1000))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testQuickSendToInbox() {
        launch()
        XCTAssertTrue(element("outbox-Finches of the coast").waitForExistence(timeout:8))
        shot("001-outbox")
        tap("outbox-add")
        XCTAssertTrue(element("capture-Scan Doc").waitForExistence(timeout:6))
        shot("003-quick-send")
        tap("capture-Text")
        let note = "Compare the shape of each bill."
        tap("outbox-draft").typeText(note)
        shot("004-writing")
        tap("outbox-send")
        XCTAssertTrue(element("outbox-"+note).waitForExistence(timeout:8))
        shot("005-delivered")
        tap("muse-boards")
        tap("board-Inbox")
        XCTAssertTrue(element("result-"+note).waitForExistence(timeout:6))
        shot("006-inbox")
        tap("result-"+note)
        XCTAssertTrue(element("card-"+note).waitForExistence(timeout:7))
        shot("007-placed-card")
        app.terminate()
        launch(fresh:false)
        tap("muse-boards")
        tap("board-Search")
        let query = app.searchFields.firstMatch
        XCTAssertTrue(query.waitForExistence(timeout:7))
        query.tap()
        query.typeText("Compare the shape")
        tap("result-"+note)
        let editor = element("muse-editor")
        XCTAssertTrue(editor.waitForExistence(timeout:7))
        XCTAssertTrue((editor.value as? String)?.contains("each bill") == true)
        shot("008-linked-text")
    }

    func testCaptionedImageToBoardAndCloseEmptyDraft() {
        launch()
        let caption = "Compare the two ground finches."
        let id = "outbox-" + caption
        let receipt = element("outbox-time-" + caption)
        let destination = element("thought-destination")
        let send = element("outbox-send")

        tap("outbox-thought")
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        XCTAssertFalse(send.isEnabled)
        XCTAssertEqual(destination.value as? String, "Inbox")
        tap("thought-photo")
        XCTAssertTrue(element("thought-photos").waitForExistence(timeout: 6))
        shot("051-attach-image")
        tap("thought-image-cancel")
        XCTAssertTrue(send.waitForExistence(timeout: 6))
        XCTAssertFalse(send.isEnabled)
        tap("thought-close")
        XCTAssertFalse(receipt.exists)

        tap("outbox-add")
        tap("capture-Text")
        let text = tap("outbox-draft")
        text.typeText(caption)
        tap("thought-photo")
        tap("thought-example")
        let attachment = element("thought-remove-image")
        XCTAssertTrue(attachment.waitForExistence(timeout: 7))
        XCTAssertEqual(text.value as? String, caption)
        shot("052-illustrated-note")
        tap("thought-destination")
        let target = element("Beaks & seeds")
        XCTAssertTrue(target.waitForExistence(timeout: 6))
        shot("053-destination")
        target.tap()
        XCTAssertEqual(destination.value as? String, "Beaks & seeds")
        tap("thought-photo")
        tap("thought-image-cancel")
        XCTAssertTrue(attachment.waitForExistence(timeout: 6))
        XCTAssertEqual(text.value as? String, caption)
        XCTAssertTrue(send.isEnabled)
        tap("outbox-send")
        XCTAssertTrue(receipt.waitForExistence(timeout: 6))
        let sentAt = receipt.label
        XCTAssertFalse(sentAt.isEmpty)
        let locator = element("outbox-locate-" + caption)
        XCTAssertTrue(locator.waitForExistence(timeout: 5))
        XCTAssertTrue(locator.label.contains("Beaks & seeds"), locator.label)
        XCTAssertFalse(element("outbox-inbox-" + caption).exists)
        XCTAssertEqual(element("outbox-caption-" + caption).label, caption)
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: id).count, 1)
        shot("054-image-delivery")
        app.terminate()

        launch(fresh: false)
        for _ in 0..<3 where !locator.isHittable { app.swipeUp() }
        XCTAssertTrue(receipt.waitForExistence(timeout: 6))
        XCTAssertEqual(receipt.label, sentAt)
        XCTAssertEqual(app.descendants(matching: .any).matching(identifier: id).count, 1)
        shot("055-delivery-history")
        tap("outbox-locate-" + caption)
        let board = element("crumb-Beaks & seeds")
        XCTAssertTrue(board.waitForExistence(timeout: 6))
        XCTAssertEqual(board.value as? String, "7 cards")
        XCTAssertTrue(element("resize-" + caption).waitForExistence(timeout: 6))
        shot("056-located-illustration")
        tap("card-" + caption)
        let reopened = element("reader-caption")
        XCTAssertTrue(reopened.waitForExistence(timeout: 6))
        XCTAssertEqual(reopened.label, caption)
        shot("057-illustration-reader")
        tap("reader-done")
        tap("board-Inbox")
        XCTAssertTrue(element("result-Finches of the coast").waitForExistence(timeout: 6))
        XCTAssertFalse(element("result-" + caption).exists)
    }

    func testKeepFieldPageInInboxAndPlaceOnBoard() {
        launch()
        let title = "Field observations on beak shape"
        let reference = title + " · p. 2"
        let original = element("outbox-" + title)
        for _ in 0..<2 where !original.isHittable { app.swipeUp() }
        tap("outbox-" + title)
        let page = element("article-page")
        let zoom = element("article-zoom")
        XCTAssertTrue(page.waitForExistence(timeout: 7))
        XCTAssertEqual(page.label, "1 of 2")
        XCTAssertFalse(element("article-prev").isEnabled)
        shot("064-field-study")
        tap("article-next")
        XCTAssertEqual(page.label, "2 of 2")
        XCTAssertFalse(element("article-next").isEnabled)
        shot("065-profile-comparison")
        tap("article-zoom")
        XCTAssertEqual(zoom.value as? String, "200%")
        shot("066-detail-view")
        tap("article-prev")
        XCTAssertEqual(page.label, "1 of 2")
        XCTAssertEqual(zoom.value as? String, "100%")
        tap("article-next")
        tap("article-keep")
        let saved = element("outbox-inbox-" + reference)
        XCTAssertTrue(saved.waitForExistence(timeout: 6))
        shot("067-kept-page")
        tap("muse-boards")
        tap("card-Beaks & seeds")
        tap("board-Inbox")
        tap("result-" + reference)
        let board = element("crumb-Beaks & seeds")
        let item = element("card-" + reference)
        XCTAssertTrue(item.waitForExistence(timeout: 7))
        XCTAssertEqual(board.value as? String, "7 cards")
        shot("068-page-on-board")
        app.terminate()

        launch(fresh: false)
        for _ in 0..<2 where !original.isHittable { app.swipeUp() }
        tap("outbox-" + title)
        XCTAssertTrue(page.waitForExistence(timeout: 7))
        XCTAssertEqual(page.label, "1 of 2")
        tap("reader-done")
        tap("muse-boards")
        XCTAssertTrue(item.waitForExistence(timeout: 7))
        XCTAssertEqual(board.value as? String, "7 cards")
        item.tap()
        XCTAssertTrue(page.waitForExistence(timeout: 7))
        XCTAssertEqual(page.label, "2 of 2")
        shot("069-reopened-field-page")
    }

    func testNestedBoardsInkAndExport() {
        launch()
        tap("muse-boards")
        XCTAssertTrue(element("card-Beaks & seeds").waitForExistence(timeout:8))
        shot("009-home")
        tap("card-Beaks & seeds")
        XCTAssertTrue(element("crumb-Beaks & seeds").waitForExistence(timeout:6))
        shot("010-nested")
        tap("board-New board")
        tap("board-name").typeText("Cove visit")
        tap("board-save")
        XCTAssertTrue(element("crumb-Cove visit").waitForExistence(timeout:8))
        tap("board-Text")
        tap("muse-editor").typeText("Return before sunrise")
        tap("editor-done")
        XCTAssertTrue(element("card-Return before sunrise").waitForExistence(timeout:8))
        shot("011-note")
        tap("board-Pen")
        let surface = element("board-ink")
        XCTAssertTrue(surface.waitForExistence(timeout:6))
        let a = surface.coordinate(withNormalizedOffset:CGVector(dx:0.25,dy:0.43))
        let b = surface.coordinate(withNormalizedOffset:CGVector(dx:0.7,dy:0.53))
        a.press(forDuration:0.1,thenDragTo:b)
        shot("012-ink")
        tap("board-Undo")
        XCTAssertTrue(element("board-Redo").isEnabled)
        tap("board-Redo")
        tap("board-Pen")
        tap("board-options")
        tap("Export")
        XCTAssertTrue(element("board-share").waitForExistence(timeout:9))
        shot("013-export")
        tap("PNG")
        XCTAssertTrue(element("board-share").waitForExistence(timeout:8))
        tap("board-export-done")
        tap("board-Back")
        XCTAssertTrue(element("card-Cove visit").waitForExistence(timeout:8))
        shot("014-parent")
        app.terminate()
        launch(fresh:false)
        tap("muse-boards")
        tap("board-Workspace")
        tap("result-Cove visit")
        XCTAssertTrue(element("card-Return before sunrise").waitForExistence(timeout:10))
        shot("015-relaunch")
    }

    private func enabled(_ identifier: String, shouldChange: Bool,
                         file: StaticString = #filePath, line: UInt = #line) {
        let control = app.switches[identifier].firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 6), file: file, line: line)
        if shouldChange {
            XCTAssertEqual(control.value as? String, "0", file: file, line: line)
            // A SwiftUI form can expose a switch as its whole row. Aim at
            // the trailing thumb even if its label occupies most of the row.
            let x = control.frame.width > 90 ? 1 - 27 / control.frame.width : 0.5
            control.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.5)).tap()
        }
        let state = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == '1'"), object: control)
        XCTAssertEqual(XCTWaiter.wait(for: [state], timeout: 4), .completed,
                       "\(identifier) should be enabled", file: file, line: line)
    }

    func testZoomMoveResizeAndRestoreView() {
        launch()
        tap("muse-boards")
        tap("card-Beaks & seeds")
        let note = element("card-Field hypothesis")
        XCTAssertTrue(note.waitForExistence(timeout: 7))
        let base = note.frame
        tap("board-options")
        tap("Zoom In")
        let enlarged = note.frame
        XCTAssertGreaterThan(enlarged.width, base.width * 1.15)
        shot("025-zoomed-board")

        let first = note.coordinate(withNormalizedOffset: CGVector(dx: 0.55, dy: 0.36))
        let target = note.coordinate(withNormalizedOffset: CGVector(dx: 0.30, dy: 1.06))
        first.press(forDuration: 0.1, thenDragTo: target)
        let grip = element("resize-Field hypothesis")
        XCTAssertTrue(grip.waitForExistence(timeout: 6))
        let moved = note.frame
        XCTAssertLessThan(moved.midX, enlarged.midX - 14)
        XCTAssertGreaterThan(moved.midY, enlarged.midY + 18)
        shot("026-moved-card")

        let corner = grip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let lower = grip.coordinate(withNormalizedOffset: CGVector(dx: -0.35, dy: 1.4))
        corner.press(forDuration: 0.1, thenDragTo: lower)
        let resized = note.frame
        XCTAssertLessThan(resized.width, moved.width - 12)
        XCTAssertGreaterThan(resized.height, moved.height + 12)
        shot("027-resized-card")
        tap("board-Undo")
        XCTAssertEqual(note.frame.width, moved.width, accuracy: 2)
        tap("board-Redo")
        XCTAssertEqual(note.frame.width, resized.width, accuracy: 2)

        let empty = app.coordinate(withNormalizedOffset: CGVector(dx: 0.73, dy: 0.19))
        let pan = app.coordinate(withNormalizedOffset: CGVector(dx: 0.63, dy: 0.24))
        empty.press(forDuration: 0.08, thenDragTo: pan)
        let savedFrame = note.frame
        XCTAssertLessThan(savedFrame.midX, resized.midX - 15)
        XCTAssertGreaterThan(savedFrame.midY, resized.midY + 15)
        shot("028-board-position")

        func restored() {
            XCTAssertTrue(note.waitForExistence(timeout: 8))
            XCTAssertEqual(note.frame.midX, savedFrame.midX, accuracy: 3)
            XCTAssertEqual(note.frame.midY, savedFrame.midY, accuracy: 3)
            XCTAssertEqual(note.frame.width, savedFrame.width, accuracy: 3)
            XCTAssertEqual(note.frame.height, savedFrame.height, accuracy: 3)
        }
        tap("board-Back")
        tap("card-Beaks & seeds")
        restored()
        app.terminate()
        launch(fresh: false)
        tap("muse-boards")
        restored()
        shot("029-restored-position")
        tap("board-options")
        tap("Fit board")
        XCTAssertLessThan(note.frame.width, savedFrame.width * 0.92)
        shot("030-fit-board")
    }

    func testImportPDFPageReferenceAndLocalLink() {
        launch()
        tap("muse-boards")
        tap("board-New board")
        tap("board-name").typeText("Coastal study")
        tap("board-save")
        let board = element("crumb-Coastal study")
        XCTAssertTrue(board.waitForExistence(timeout: 7))
        XCTAssertEqual(board.value as? String, "0 cards")

        tap("board-File")
        XCTAssertTrue(element("document-browse").waitForExistence(timeout: 5))
        shot("031-import-sources")
        tap("document-example")
        let file = "card-Coast notebook.pdf"
        XCTAssertTrue(element(file).waitForExistence(timeout: 10))
        XCTAssertEqual(board.value as? String, "1 card")
        shot("032-pdf-card")
        tap(file)

        func assertPage(_ label: String, line: UInt = #line) {
            let page = element("reader-page")
            XCTAssertTrue(page.waitForExistence(timeout: 7), line: line)
            XCTAssertTrue(page.wait(for: \.label, toEqual: label, timeout: 4), line: line)
        }
        assertPage("1 of 2")
        XCTAssertFalse(element("reader-previous").isEnabled)
        shot("033-first-page")
        tap("reader-next")
        assertPage("2 of 2")
        XCTAssertFalse(element("reader-next").isEnabled)
        shot("034-measurement-page")
        tap("reader-keep")
        let excerpt = "card-Coast notebook.pdf · p. 2"
        XCTAssertTrue(element(excerpt).waitForExistence(timeout: 8))
        XCTAssertEqual(board.value as? String, "2 cards")

        tap("board-Text")
        tap("muse-editor").typeText("https://example.org/coast")
        tap("editor-done")
        XCTAssertTrue(element("card-example.org").waitForExistence(timeout: 7))
        XCTAssertEqual(board.value as? String, "3 cards")
        tap("board-File")
        tap("document-cancel")
        XCTAssertTrue(element("document-browse").waitForNonExistence(timeout: 4))
        XCTAssertEqual(board.value as? String, "3 cards")
        tap("board-options")
        tap("Fit board")
        XCTAssertTrue(element(file).isHittable)
        XCTAssertTrue(element(excerpt).isHittable)
        shot("035-document-and-link")

        app.terminate()
        launch(fresh: false)
        tap("muse-boards")
        XCTAssertTrue(board.waitForExistence(timeout: 7))
        XCTAssertEqual(board.value as? String, "3 cards")
        tap(excerpt)
        assertPage("2 of 2")
        shot("036-reopened-page-link")
        tap("reader-previous")
        assertPage("1 of 2")
        tap("reader-done")
        tap("card-example.org")
        XCTAssertTrue(element("reader-url").waitForExistence(timeout: 7))
        XCTAssertEqual(element("reader-url").label, "https://example.org/coast")
        shot("037-reopened-url")
        tap("reader-done")
    }

    func testDuplicateBoardAndKeepOriginal() {
        launch()
        tap("muse-boards")
        tap("card-Beaks & seeds")
        let original = element("crumb-Beaks & seeds")
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        XCTAssertEqual(original.value as? String, "6 cards")
        tap("board-options")
        tap("Duplicate board")
        let copy = element("crumb-Beaks & seeds copy")
        XCTAssertTrue(copy.waitForExistence(timeout: 8))
        XCTAssertEqual(copy.value as? String, "6 cards")
        XCTAssertTrue(element("card-Field hypothesis").waitForExistence(timeout: 5))
        shot("020-duplicate")
        let note = "Only on the duplicate"
        tap("board-Text")
        tap("muse-editor").typeText(note)
        tap("editor-done")
        XCTAssertTrue(element("card-" + note).waitForExistence(timeout: 8))
        XCTAssertEqual(copy.value as? String, "7 cards")
        shot("021-private-copy")
        tap("board-options")
        tap("Export")
        XCTAssertTrue(element("board-share").waitForExistence(timeout: 10))
        shot("022-copy-export")
        tap("board-export-done")
        app.terminate()
        launch(fresh: false)
        tap("muse-boards")
        tap("board-Workspace")
        tap("result-Beaks & seeds")
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        XCTAssertEqual(original.value as? String, "6 cards")
        XCTAssertTrue(element("card-Field hypothesis").waitForExistence(timeout: 5))
        XCTAssertFalse(element("card-" + note).exists)
        shot("023-original-reopened")
        tap("board-Workspace")
        tap("result-Beaks & seeds copy")
        XCTAssertTrue(copy.waitForExistence(timeout: 8))
        XCTAssertEqual(copy.value as? String, "7 cards")
        XCTAssertTrue(element("card-" + note).waitForExistence(timeout: 7))
        shot("024-copy-reopened")
    }

    #if targetEnvironment(simulator)
    /// The simulator holds a separate workspace. Reset only this app's
    /// microphone prompt, and only ever choose the negative system action.
    func testAudioDraftSurvivesDenialAndRelaunch() {
        app.terminate()
        app.resetAuthorizationStatus(for: .microphone)
        launch()
        tap("outbox-add")
        tap("capture-Transcribe")
        tap("memo-example")
        let editor = element("memo-transcript")
        XCTAssertTrue(editor.waitForExistence(timeout: 6))
        let sample = "Three calls, with a pause between them."
        XCTAssertEqual(editor.value as? String, sample)
        XCTAssertTrue(element("memo-duration").waitForExistence(timeout: 5))
        XCTAssertEqual(element("memo-duration").label, "0:06")
        shot("038-synthesized-example")

        tap("memo-clear")
        XCTAssertTrue(editor.exists)
        XCTAssertFalse(element("memo-text-only").isEnabled)
        let note = "Three short calls by the pier."
        editor.tap()
        editor.typeText(note)
        tap("memo-finish-editing")
        XCTAssertEqual(editor.value as? String, note)
        shot("039-edited-annotation")

        tap("memo-rerecord")
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let decline = system.alerts.buttons.matching(
            NSPredicate(format: "label BEGINSWITH[c] 'Don' AND label ENDSWITH[c] 'Allow'")
        ).firstMatch
        if decline.waitForExistence(timeout: 4) { decline.tap() }
        let warning = element("memo-warning")
        XCTAssertTrue(warning.waitForExistence(timeout: 8))
        XCTAssertTrue(warning.label.contains("Microphone access is off"), warning.label)
        XCTAssertFalse(element("memo-timer").exists)
        XCTAssertEqual(editor.value as? String, note)
        XCTAssertEqual(element("memo-duration").label, "0:06")
        shot("040-denied-retained-draft")
        tap("memo-save")
        let saved = element("outbox-Dawn calls")
        XCTAssertTrue(saved.waitForExistence(timeout: 6))
        shot("041-audio-outbox")
        app.terminate()

        launch(fresh: false)
        for _ in 0..<3 where !saved.isHittable { app.swipeUp() }
        tap("outbox-Dawn calls")
        let caption = element("reader-caption")
        XCTAssertTrue(caption.waitForExistence(timeout: 6))
        XCTAssertEqual(caption.label, note)
        XCTAssertEqual(element("memo-duration").label, "0:06")
        let play = tap("memo-play")
        let playbackError = element("memo-playback-failed")
        if playbackError.exists {
            XCTAssertTrue(playbackError.label.contains("Playback is unavailable"), playbackError.label)
        } else {
            XCTAssertEqual(play.label, "Pause")
            Thread.sleep(forTimeInterval: 0.9)
            play.tap()
            XCTAssertEqual(play.label, "Play")
        }
        let seek = app.sliders["memo-position"].firstMatch
        XCTAssertTrue(seek.waitForExistence(timeout: 5))
        seek.adjust(toNormalizedSliderPosition: 0.54)
        let position = element("memo-elapsed").label
        XCTAssertTrue(["0:02", "0:03", "0:04"].contains(position), position)
        shot("042-reopened-audio-position")
        tap("reader-done")

        // A second attempt exercises the already-denied case, so no system
        // dialog should block the alternate text-only save.
        tap("outbox-add")
        tap("capture-Audio Recording")
        tap("memo-record")
        XCTAssertTrue(warning.waitForExistence(timeout: 7))
        XCTAssertTrue(warning.label.contains("Microphone access is off"))
        XCTAssertTrue(element("memo-write").isEnabled)
        tap("memo-example")
        tap("memo-text-only")
        XCTAssertTrue(element("outbox-" + sample).waitForExistence(timeout: 8))
        shot("043-text-only")
        tap("outbox-" + sample)
        XCTAssertTrue(element("muse-editor").waitForExistence(timeout: 6))
        XCTAssertEqual(element("muse-editor").value as? String, sample)
        XCTAssertFalse(element("memo-play").exists)
    }

    /// The source is the app's own nonverbal WAV, never microphone input.
    /// Verify the actual service response without claiming it recognized words.
    func testFileTranscriptionPreservesAudioAndNotes() {
        launch()
        tap("outbox-add")
        tap("capture-Audio Recording")
        tap("memo-example")
        let original = "Three calls, with a pause between them."
        let field = element("memo-transcript")
        XCTAssertTrue(field.waitForExistence(timeout: 7))
        XCTAssertEqual(field.value as? String, original)
        tap("memo-save")
        let source = element("outbox-Dawn calls")
        XCTAssertTrue(source.waitForExistence(timeout: 7))

        tap("outbox-add")
        tap("capture-Transcribe")
        tap("memo-open-recording")
        let clip = element("recording-Dawn calls")
        XCTAssertTrue(clip.waitForExistence(timeout: 7))
        XCTAssertTrue(element("recording-browse").exists)
        shot("058-recording-sources")
        tap("recording-close")
        XCTAssertTrue(clip.waitForNonExistence(timeout: 6))
        XCTAssertFalse(field.exists)
        tap("memo-open-recording")
        tap("recording-Dawn calls")
        XCTAssertTrue(field.waitForExistence(timeout: 6))
        XCTAssertEqual(field.value as? String, original)
        XCTAssertTrue(element("memo-file-title").label.contains("Dawn calls copy"))
        let duration = element("memo-duration")
        XCTAssertTrue(duration.waitForExistence(timeout: 6))
        XCTAssertEqual(duration.label, "0:06")
        shot("059-recording-copy")

        tap("memo-transcribe-file")
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let decline = system.alerts.buttons.matching(
            NSPredicate(format: "label BEGINSWITH[c] 'Don' AND label ENDSWITH[c] 'Allow'")
        ).firstMatch
        if decline.waitForExistence(timeout: 4) { decline.tap() }
        XCTAssertTrue(field.waitForExistence(timeout: 20), "Speech request did not finish")
        let warning = element("memo-warning")
        let proposal = element("memo-proposal")
        if warning.exists {
            let message = warning.label
            let reasons = ["Offline transcription", "Speech access is off",
                           "Transcription failed", "No spoken words"]
            XCTAssertTrue(reasons.contains(where: { message.contains($0) }), message)
            XCTAssertFalse(proposal.exists)
            XCTAssertTrue(element("memo-transcribe-file").isEnabled)
        } else {
            XCTAssertTrue(proposal.waitForExistence(timeout: 4))
            XCTAssertFalse(proposal.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        XCTAssertEqual(field.value as? String, original)
        XCTAssertEqual(duration.label, "0:06")
        shot("060-speech-response")
        if proposal.exists { tap("memo-keep-annotation") }

        tap("memo-clear")
        let revised = "Three calls at the north pier."
        field.tap()
        field.typeText(revised)
        tap("memo-finish-editing")
        XCTAssertEqual(field.value as? String, revised)
        shot("061-copy-annotation")
        tap("memo-save")
        let copy = element("outbox-Dawn calls copy")
        XCTAssertTrue(copy.waitForExistence(timeout: 8))
        app.terminate()

        launch(fresh: false)
        for _ in 0..<3 where !copy.isHittable { app.swipeUp() }
        let caption = element("reader-caption")
        func inspect(_ title: String, _ note: String) {
            tap("outbox-" + title)
            XCTAssertTrue(caption.waitForExistence(timeout: 8))
            XCTAssertEqual(caption.label, note)
            XCTAssertTrue(duration.waitForExistence(timeout: 6))
            XCTAssertEqual(duration.label, "0:06")
            XCTAssertTrue(element("memo-play").isEnabled)
        }
        inspect("Dawn calls copy", revised)
        shot("062-recording-copy-reopened")
        tap("reader-done")
        if !source.isHittable { app.swipeDown() }
        inspect("Dawn calls", original)
        shot("063-recording-original-retained")
    }
    #endif

    func testSearchLinkEditAndRemovePlacement() {
        launch()
        tap("muse-boards")
        tap("card-Beaks & seeds")
        let note = "Cove count"
        tap("board-Text")
        tap("muse-editor").typeText(note)
        tap("editor-done")
        let nest = element("crumb-Beaks & seeds")
        XCTAssertTrue(nest.waitForExistence(timeout: 8))
        XCTAssertEqual(nest.value as? String, "7 cards")
        tap("board-Back")
        let root = element("crumb-Field notes")
        XCTAssertTrue(root.waitForExistence(timeout: 8))
        XCTAssertEqual(root.value as? String, "5 cards")

        func search(_ text: String) {
            tap("board-Search")
            let query = app.searchFields.firstMatch
            XCTAssertTrue(query.waitForExistence(timeout: 6))
            query.tap()
            query.typeText(text)
        }
        search(note)
        XCTAssertTrue(element("locations-" + note).waitForExistence(timeout: 5))
        shot("044-nested-search")
        tap("result-" + note)
        let editor = element("muse-editor")
        XCTAssertTrue(editor.waitForExistence(timeout: 6))
        XCTAssertEqual(editor.value as? String, note)
        tap("editor-done")
        XCTAssertTrue(nest.waitForExistence(timeout: 7))
        XCTAssertTrue(element("resize-" + note).waitForExistence(timeout: 6))
        shot("045-revealed-note")

        tap("card-options-" + note)
        tap("Link or move")
        tap("result-Field notes")
        XCTAssertTrue(root.waitForExistence(timeout: 7))
        XCTAssertEqual(root.value as? String, "6 cards")
        shot("046-second-placement")
        tap("card-" + note)
        XCTAssertTrue(editor.waitForExistence(timeout: 7))
        editor.tap()
        editor.typeText(" at dawn")
        let renamed = (editor.value as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        XCTAssertTrue(renamed.contains("dawn") && renamed.contains(note), renamed)
        tap("editor-done")
        XCTAssertTrue(element("card-" + renamed).waitForExistence(timeout: 8))

        search("dawn")
        tap("locations-" + renamed)
        let target = "Field notes › Beaks & seeds"
        XCTAssertTrue(element(target).waitForExistence(timeout: 6))
        shot("047-two-locations")
        tap(target)
        XCTAssertTrue(nest.waitForExistence(timeout: 7))
        XCTAssertTrue(element("resize-" + renamed).waitForExistence(timeout: 7))
        shot("048-linked-edit")
        tap("board-Back")
        tap("card-options-" + renamed)
        tap("Remove")
        tap("Remove from board")
        XCTAssertTrue(element("card-" + renamed).waitForNonExistence(timeout: 6))
        XCTAssertEqual(root.value as? String, "5 cards")
        shot("049-reference-removed")

        app.terminate()
        launch(fresh: false)
        tap("muse-boards")
        search("dawn")
        tap("result-" + renamed)
        XCTAssertTrue(editor.waitForExistence(timeout: 6))
        XCTAssertEqual(editor.value as? String, renamed)
        tap("editor-done")
        XCTAssertTrue(nest.waitForExistence(timeout: 7))
        XCTAssertEqual(nest.value as? String, "7 cards")
        XCTAssertTrue(element("card-" + renamed).isHittable)
        shot("050-original-reopened")
    }

    func testReadAndPrivacyControls() {
        launch()
        tap("outbox-Finches of the coast")
        XCTAssertTrue(element("reader-done").waitForExistence(timeout:7))
        shot("016-plate")
        tap("reader-done")
        tap("outbox-add")
        tap("capture-Audio Recording")
        XCTAssertTrue(element("memo-record").waitForExistence(timeout:6))
        shot("017-before-permission")
        tap("memo-cancel")
        tap("muse-settings")
        enabled("muse-dark", shouldChange:true)
        enabled("muse-grid", shouldChange:true)
        shot("018-appearance")
        tap("settings-done")
        tap("muse-boards")
        XCTAssertTrue(element("board-Text").waitForExistence(timeout:6))
        shot("019-night-board")
        app.terminate()
        launch(fresh: false)
        tap("muse-settings")
        enabled("muse-dark", shouldChange:false)
        enabled("muse-grid", shouldChange:false)
    }
}
