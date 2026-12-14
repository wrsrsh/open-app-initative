import XCTest

@MainActor
final class OpenIAWriterUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--sample-library", UUID().uuidString]
        app.launch()
        return app
    }

    private func capture(_ name: String) {
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "iawriter-" + name + "--at-" + String(Int64(Date().timeIntervalSince1970 * 1000))
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @discardableResult
    private func visible(_ item: XCUIElement, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(item.waitForExistence(timeout: 8), item.debugDescription, file: file, line: line)
        return item
    }

    private func tap(_ app: XCUIApplication, _ name: String) {
        visible(app.buttons[name]).tap()
    }

    private func workingDraft(_ app: XCUIApplication) {
        tap(app, "writer.list.Favorites")
        tap(app, "writer.file.A Working Draft.txt")
        visible(app.textViews["writer.editor"])
    }

    func testLibraryPreviewAndLinks() {
        let app = launch()
        visible(app.buttons["writer.list.Alice in Wonderland"])
        capture("001-library")
        tap(app, "writer.list.Alice in Wonderland")
        visible(app.buttons["writer.file.01. Into the Rabbit Hole.txt"])
        capture("002-folder")
        tap(app, "writer.file.01. Into the Rabbit Hole.txt")
        visible(app.textViews["writer.editor"])
        capture("003-editor")
        tap(app, "writer.outline")
        visible(app.buttons["writer.outline.The Long Fall"])
        capture("004-outline")
        tap(app, "writer.panelDone")
        tap(app, "writer.preview")
        visible(app.staticTexts["Into the Rabbit Hole"])
        capture("005-preview")
        let link = app.buttons["writer.link.02. The Pool of Tears"]
        if !link.isHittable { app.swipeUp() }
        visible(link).tap()
        let editor = visible(app.textViews["writer.editor"])
        XCTAssertTrue((editor.value as? String)?.contains("Curiouser") == true)
        capture("006-wikilink")
    }

    func testWriteAndReopen() {
        let app = launch()
        tap(app, "writer.new")
        let editor = visible(app.textViews["writer.editor"])
        editor.tap()
        editor.typeText("A winter walk")
        tap(app, "writer.heading")
        editor.typeText("\n\nSnow fell on the old railway station.")
        capture("007-formatting")
        tap(app, "writer.commands")
        visible(app.buttons["Heading"])
        capture("008-command-palette")
        tap(app, "writer.panelDone")
        if app.buttons["writer.hideKeyboard"].exists { tap(app, "writer.hideKeyboard") }
        tap(app, "writer.more")
        tap(app, "Rename")
        let input = visible(app.alerts.textFields.firstMatch)
        input.tap()
        let old = input.value as? String ?? ""
        input.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count))
        input.typeText("Winter.md")
        app.alerts.buttons["Save"].tap()
        tap(app, "writer.stats")
        visible(app.staticTexts["Words"])
        capture("009-statistics")
        tap(app, "writer.panelDone")
        visible(app.navigationBars.buttons.firstMatch).tap()
        app.terminate()
        app.launch()
        tap(app, "writer.list.Recents")
        tap(app, "writer.file.Winter.md")
        let written = visible(app.textViews["writer.editor"]).value as? String ?? ""
        XCTAssertTrue(written.contains("# A winter walk"))
        XCTAssertTrue(written.contains("railway station"))
        capture("010-reopened")
    }

    private func turnOn(_ name: String, in app: XCUIApplication) {
        let control = visible(app.switches[name])
        if !control.isHittable { app.swipeUp() }
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.91, dy: 0.5)).tap()
        XCTAssertEqual(control.value as? String, "1")
    }

    func testFilesRoundTripAndCancel() {
        let app = launch()
        tap(app, "writer.list.Files")
        tap(app, "exports.file.Café.md")
        visible(app.staticTexts["exports.preview"])
        capture("025-utf8-source")
        tap(app, "exports.import")
        let editor = visible(app.textViews["writer.editor"])
        let original = editor.value as? String ?? ""
        XCTAssertTrue(original.contains("Crème brûlée · **olá** · _été_ · 東京"))
        XCTAssertTrue(original.contains("🎨"))
        editor.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)).tap()
        editor.typeText("\n\nAdded at sunset.")
        let revised = editor.value as? String ?? ""
        XCTAssertTrue(revised.contains("Added at sunset."))
        capture("026-edited-import")
        if app.buttons["writer.hideKeyboard"].exists { tap(app, "writer.hideKeyboard") }
        tap(app, "writer.export")
        tap(app, "exports.save")
        XCTAssertEqual(visible(app.staticTexts["export.result"]).label, "Saved Café 2.md")
        visible(app.buttons["exports.share"])
        capture("027-new-copy")
        tap(app, "writer.panelDone")
        visible(app.navigationBars.buttons.firstMatch).tap()
        visible(app.buttons["exports.file.Café.md"])
        visible(app.buttons["exports.file.Café 2.md"])
        capture("028-original-and-copy")
        tap(app, "exports.file.Café 2.md")
        tap(app, "exports.import")
        XCTAssertEqual(visible(app.textViews["writer.editor"]).value as? String, revised)
        capture("029-utf8-reopened")
        visible(app.navigationBars.buttons.firstMatch).tap()
        tap(app, "exports.file.Café.md")
        XCTAssertEqual(visible(app.staticTexts["exports.preview"]).label, original)
        capture("030-name-conflict")
        tap(app, "exports.cancel")
        visible(app.buttons["exports.file.Café.md"])
        XCTAssertFalse(app.buttons["exports.import"].exists)
    }

    func testFocusStyleAndSources() {
        let app = launch()
        workingDraft(app)
        tap(app, "writer.focus")
        tap(app, "focus.Sentence")
        capture("011-focus-controls")
        tap(app, "writer.panelDone")
        visible(app.textViews["writer.editor"])
        capture("012-sentence")
        tap(app, "writer.focus")
        tap(app, "focus.Off")
        turnOn("writer.syntax", in: app)
        tap(app, "writer.panelDone")
        capture("013-syntax")
        tap(app, "writer.focus")
        turnOn("writer.style", in: app)
        turnOn("writer.authors", in: app)
        tap(app, "writer.panelDone")
        capture("014-style-authorship")
        tap(app, "writer.export")
        visible(app.buttons["Markdown"])
        capture("015-export")
        tap(app, "Copy Markdown")
        let confirmation = visible(app.staticTexts["export.result"])
        XCTAssertEqual(confirmation.label, "Markdown copied")
        capture("024-markdown-copied")
    }

    func testTasksAndReplacement() {
        let app = launch()
        tap(app, "writer.list.On My iPhone")
        tap(app, "writer.file.Field Notes.md")
        tap(app, "writer.preview")
        tap(app, "writer.task.Compare the editions")
        capture("016-interactive-tasks")
        tap(app, "writer.preview")
        let editor = visible(app.textViews["writer.editor"])
        XCTAssertTrue((editor.value as? String)?.contains("[x] Compare") == true)
        tap(app, "writer.more")
        tap(app, "Find and Replace")
        let search = visible(app.textFields["writer.find"])
        search.tap()
        search.typeText("editions")
        let replacement = visible(app.textFields["writer.replace"])
        replacement.tap()
        replacement.typeText("printings")
        capture("017-find-and-replace")
        tap(app, "writer.replaceAll")
        visible(app.buttons["writer.more"])
        XCTAssertTrue((editor.value as? String)?.contains("printings") == true)
        tap(app, "writer.more")
        tap(app, "Versions")
        tap(app, "Save Current Version")
        visible(app.buttons["Restore"].firstMatch)
        capture("018-history")
    }

    func testContentBlocksAndWarnings() {
        let app = launch()
        tap(app, "writer.new")
        let editor = visible(app.textViews["writer.editor"])
        editor.tap()
        editor.typeText("# Travel Journal\n\n/Field Notes.md\n\n/Missing.md\n\n/Untitled.md")
        capture("021-content-source")
        tap(app, "writer.hideKeyboard")
        tap(app, "writer.preview")
        visible(app.buttons["writer.task.Compare the editions"])
        visible(app.staticTexts["Missing content · Missing.md"])
        visible(app.staticTexts["Circular content · Untitled.md"])
        capture("022-content-warnings")
        tap(app, "writer.task.Compare the editions")
        tap(app, "writer.preview")
        XCTAssertTrue((visible(app.textViews["writer.editor"]).value as? String)?.contains("/Field Notes.md") == true)
        visible(app.navigationBars.buttons.firstMatch).tap()
        tap(app, "writer.list.On My iPhone")
        tap(app, "writer.file.Field Notes.md")
        let linked = visible(app.textViews["writer.editor"])
        XCTAssertTrue((linked.value as? String)?.contains("[x] Compare the editions") == true)
        capture("023-content-origin")
    }

    func testCompleteLinkCancelCreationAndRename() {
        let app = launch()
        tap(app, "writer.new")
        let editor = visible(app.textViews["writer.editor"])
        editor.tap()
        editor.typeText("[[Field")
        visible(app.buttons["writer.suggest.Field Notes.md"])
        capture("031-wikilink-completion")
        tap(app, "writer.suggest.Field Notes.md")
        XCTAssertEqual(editor.value as? String, "[[Field Notes]]")
        editor.typeText("\n\n[[Camp book]]")
        tap(app, "writer.hideKeyboard")
        tap(app, "writer.preview")
        visible(app.buttons["writer.link.Field Notes"])
        capture("032-linked-draft")
        tap(app, "writer.link.Camp book")
        visible(app.alerts.buttons["Cancel"])
        capture("033-create-missing-link")
        app.alerts.buttons["Cancel"].tap()
        tap(app, "writer.link.Camp book")
        visible(app.alerts.buttons["Create"]).tap()
        let target = visible(app.textViews["writer.editor"])
        target.tap()
        target.typeText("Bring a sketchbook.")
        if app.buttons["writer.hideKeyboard"].exists { tap(app, "writer.hideKeyboard") }
        capture("034-new-target")
        tap(app, "writer.more")
        tap(app, "Rename")
        let name = visible(app.alerts.textFields.firstMatch)
        name.tap()
        let old = name.value as? String ?? ""
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count))
        name.typeText("Sketches.md")
        app.alerts.buttons["Save"].tap()
        visible(app.navigationBars.buttons.firstMatch).tap()
        visible(app.buttons["writer.link.Camp book"])
        capture("035-source-after-rename")
        tap(app, "writer.link.Camp book")
        XCTAssertEqual(visible(app.textViews["writer.editor"]).value as? String, "Bring a sketchbook.")
        XCTAssertTrue(visible(app.buttons["writer.outline"]).label.contains("Sketches"))
        capture("036-renamed-destination")
    }

    private func newFolder(_ app: XCUIApplication, title: String) {
        tap(app, "writer.libraryOptions")
        tap(app, "writer.newFolder")
        let input = visible(app.textFields["writer.folderName"])
        input.tap()
        input.typeText(title)
        tap(app, "writer.saveFolder")
        visible(app.navigationBars[title])
    }

    func testNestedFoldersAndCancelDelete() {
        let app = launch()
        newFolder(app, title: "Archive")
        newFolder(app, title: "Clouds")
        capture("037-empty-nested-folder")
        tap(app, "writer.new")
        let editor = visible(app.textViews["writer.editor"])
        editor.tap()
        editor.typeText("A ribbon of cirrus over the bay.")
        capture("038-new-nested-document")
        tap(app, "writer.hideKeyboard")
        tap(app, "writer.more")
        tap(app, "Rename")
        let name = visible(app.alerts.textFields.firstMatch)
        name.tap()
        let old = name.value as? String ?? ""
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count))
        name.typeText("Weather.md")
        app.alerts.buttons["Save"].tap()
        visible(app.navigationBars.buttons.firstMatch).tap()
        let row = visible(app.buttons["writer.file.Weather.md"])
        capture("039-renamed-in-folder")

        row.press(forDuration: 1)
        tap(app, "Move")
        visible(app.buttons["writer.move.Archive"])
        capture("040-move-hierarchy")
        tap(app, "writer.move.Archive")
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))
        visible(app.navigationBars.buttons.firstMatch).tap()
        visible(row).press(forDuration: 1)
        tap(app, "Favorite")
        capture("041-moved-favorite")
        visible(row).press(forDuration: 1)
        tap(app, "Remove Favorite")
        visible(row).press(forDuration: 1)
        tap(app, "Delete")
        visible(app.alerts.buttons["Cancel"])
        capture("042-confirm-delete")
        app.alerts.buttons["Cancel"].tap()
        visible(row).tap()
        XCTAssertEqual(visible(app.textViews["writer.editor"]).value as? String, "A ribbon of cirrus over the bay.")
        capture("043-kept-draft")
    }

    func testSearchLibraryByTitleAndContents() {
        let app = launch()
        let search = app.searchFields.firstMatch
        if !search.isHittable { app.swipeDown() }
        visible(search).tap()
        search.typeText("Field Notes")
        let row = visible(app.buttons["writer.file.Field Notes.md"])
        capture("044-title-search")
        search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: "Field Notes".count))
        search.typeText("Compare the editions")
        visible(row)
        capture("045-body-search")
        search.typeText(" never matches")
        visible(app.buttons["writer.clearSearch"])
        capture("046-search-empty")
        tap(app, "writer.clearSearch")
        visible(app.buttons["writer.list.Favorites"])
        capture("047-search-cleared")
    }

    func testSyntaxCategoriesAndWarnings() {
        let app = launch()
        workingDraft(app)
        let editor = visible(app.textViews["writer.editor"])
        editor.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.73)).tap()
        editor.typeText("\n\nThe train train stopped.")
        tap(app, "writer.hideKeyboard")
        let original = editor.value as? String ?? ""
        XCTAssertTrue(original.contains("train train"))
        capture("048-repeated-word")
        tap(app, "writer.focus")
        turnOn("writer.style", in: app)
        let configure = app.buttons["writer.writingTools"]
        if !configure.isHittable { app.swipeUp() }
        visible(configure).tap()
        tap(app, "writing.none")
        turnOn("writing.part.Nouns", in: app)
        turnOn("writing.part.Verbs", in: app)
        XCTAssertEqual(visible(app.staticTexts["writing.parts-count"]).label, "2 selected")
        capture("049-two-categories")
        func language(_ code: String, title: String) {
            tap(app, "writing.language")
            let entry = app.buttons["writing.language." + code]
            if entry.waitForExistence(timeout: 2) { entry.tap() }
            else { tap(app, title) }
        }
        language("eo", title: "Esperanto")
        XCTAssertTrue(visible(app.staticTexts["writing.availability"]).label.contains("No phrase list"))
        capture("050-language-unavailable")
        language("en", title: "English")
        XCTAssertTrue(visible(app.staticTexts["writing.availability"]).label.contains("Local phrase list"))
        app.swipeUp()
        let warning = visible(app.staticTexts["writing.repetitions"])
        XCTAssertEqual(warning.label, "1 repeated word")
        capture("051-style-summary")
        let finding = app.buttons["writing.finding.0"]
        if !finding.isHittable { app.swipeUp() }
        visible(finding).tap()
        XCTAssertEqual(visible(editor).value as? String, original)
        capture("052-review-in-editor")
        if app.buttons["writer.hideKeyboard"].exists { tap(app, "writer.hideKeyboard") }
        tap(app, "writer.focus")
        let style = visible(app.switches["writer.style"])
        style.coordinate(withNormalizedOffset: CGVector(dx: 0.91, dy: 0.5)).tap()
        XCTAssertEqual(style.value as? String, "0")
        tap(app, "writer.panelDone")
        XCTAssertEqual(visible(editor).value as? String, original)
        capture("053-style-hidden")
        app.terminate()
        app.launch()
        workingDraft(app)
        XCTAssertEqual(visible(editor).value as? String, original)
        capture("054-plain-text-preserved")
    }

    func testPrintLongArticleAndOpenSavedPDF() {
        let app = launch()
        tap(app, "writer.list.On My iPhone")
        tap(app, "writer.file.Walking the river.md")
        let editor = visible(app.textViews["writer.editor"])
        let original = editor.value as? String
        XCTAssertTrue(original?.contains("# Walking the river") == true)
        tap(app, "writer.preview")
        visible(app.staticTexts["Walking the river"].firstMatch)
        capture("055-long-article")
        app.swipeUp()
        capture("056-lists-and-quotes")
        tap(app, "writer.stats")
        visible(app.staticTexts["Words"])
        capture("057-visible-counts")
        tap(app, "writer.panelDone")
        tap(app, "writer.export")
        tap(app, "exports.pdf")
        let page = visible(app.staticTexts["print.page"])
        XCTAssertTrue(page.label.contains("Page 1 of"))
        XCTAssertTrue(visible(app.buttons["print.next"]).isEnabled)
        capture("058-letter-size")
        tap(app, "print.next")
        XCTAssertTrue(page.label.contains("Page 2 of"))
        capture("059-page-break")
        tap(app, "print.settings")
        visible(app.segmentedControls.buttons["Modern"]).tap()
        visible(app.segmentedControls.buttons["A5"]).tap()
        turnOn("print.numbers", in: app)
        turnOn("print.titlePage", in: app)
        turnOn("print.header", in: app)
        capture("060-print-setup")
        tap(app, "print.apply")
        XCTAssertTrue(visible(page).label.contains("Page 1 of"))
        let firstPage = page.label
        capture("061-title-page")
        tap(app, "print.next")
        capture("062-numbered-headings")
        tap(app, "print.links")
        visible(app.staticTexts["https://example.org/archive/river"])
        visible(app.staticTexts["https://example.org/archive/walks"])
        capture("063-pdf-destinations")
        tap(app, "print.linksDone")
        tap(app, "print.save")
        XCTAssertEqual(visible(app.staticTexts["print.result"]).label, "Saved Walking the river.pdf")
        visible(app.buttons["print.share"])
        capture("064-saved-pdf")
        app.terminate()
        app.launch()
        tap(app, "writer.list.Files")
        visible(app.buttons["exports.pdf.Walking the river.pdf"])
        capture("065-pdf-in-files")
        tap(app, "exports.pdf.Walking the river.pdf")
        XCTAssertEqual(visible(page).label, firstPage)
        tap(app, "print.next")
        visible(app.buttons["print.share"])
        capture("066-pdf-reopened")
        tap(app, "print.links")
        visible(app.staticTexts["https://example.org/archive/river"])
        visible(app.staticTexts["https://example.org/archive/walks"])
        capture("067-persisted-links")
        tap(app, "print.linksDone")
        app.terminate()
        app.launch()
        tap(app, "writer.list.On My iPhone")
        tap(app, "writer.file.Walking the river.md")
        XCTAssertEqual(visible(editor).value as? String, original)
        capture("068-unchanged-source")
    }

    func testDarkAppearance() {
        let app = launch()
        tap(app, "writer.settings")
        tap(app, "Dark")
        capture("019-settings")
        tap(app, "Done")
        workingDraft(app)
        capture("020-dark-draft")
    }
}
