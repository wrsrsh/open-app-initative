import XCTest

extension OpenPhotosUITests {
    func setMemoryPlaying(_ play: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let toggle = require("slideshow.play", file: file, line: line)
        let expected = play ? "Pause" : "Play"
        if toggle.label != expected { toggle.tap() }
        XCTAssertTrue(toggle.wait(for: \.label, toEqual: expected, timeout: 4), file: file, line: line)
    }

    func expectSlide(_ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let slide = require("slide." + id, file: file, line: line)
        XCTAssertTrue(slide.wait(for: \.isSelected, toEqual: true, timeout: 5),
                      "The slideshow did not select \(id)", file: file, line: line)
    }

    func addArtworkToSlideshow() {
        setMemoryPlaying(false)
        tap("slideshow.manage")
        tap("slides.add")
        tap("picker.Ribbon")
        tap("picker.Noon")
        tap("picker.save")
        XCTAssertTrue(require("slides.item.Ribbon").label.hasPrefix("Slide 2,"))
        XCTAssertTrue(require("slides.item.Noon").label.hasPrefix("Slide 3,"))
        tap("slides.save")
        expectSlide("Portrait")
        require("slide.Noon")
    }

    private func reopenMemory(_ title: String) {
        app.terminate()
        open(reset: false, portrait: true, memory: true)
        tab("Collections")
        tap("memory." + title)
        setMemoryPlaying(false)
        XCTAssertEqual(require("slideshow.title").label, title)
    }

    func testSavedMemorySurvivesEditsAndDeletionKeepsPhotos() {
        open(portrait: true, memory: true)
        tap("photo.Portrait")
        tap("viewer.more")
        tap("Start Slideshow")
        addArtworkToSlideshow()
        tap("slideshow.manage")
        require("slides.item.Ribbon").press(forDuration: 1.2)
        tap("Move to Beginning")
        XCTAssertTrue(require("slides.item.Ribbon").label.hasPrefix("Slide 1,"))
        tap("slides.save")
        expectSlide("Portrait")
        tap("slide.Ribbon")
        expectSlide("Ribbon")
        tap("slideshow.music")
        tap("mix.page.2")
        tap("mix.save")
        XCTAssertEqual(require("slideshow.mute").label, "Mute")
        tap("slideshow.more")
        tap("Loop")
        XCTAssertTrue(element("Loop").waitForNonExistence(timeout: 5))
        tap("slideshow.more")
        tap("Save Memory")
        let prompt = app.alerts.firstMatch
        let name = prompt.textFields.firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText(" Horizon")
        prompt.buttons["Save"].tap()
        let saved = require("slideshow.title").label
        XCTAssertTrue(saved.contains("Horizon"))
        reopenMemory(saved)
        expectSlide("Ribbon")
        XCTAssertEqual(require("slideshow.more").value as? String, "Loop On")
        XCTAssertEqual(require("slideshow.mute").label, "Mute")
        tap("slideshow.music")
        XCTAssertTrue(require("mix.page.2").isSelected)
        tap("mix.looks")
        XCTAssertTrue(require("look.Dramatic").isSelected)
        tap("look.cancel")
        tap("mix.cancel")
        tap("slideshow.manage")
        tap("slides.select")
        tap("slides.item.Noon")
        tap("slides.remove")
        tap("slides.save")
        tap("slideshow.mute")
        tap("slideshow.more")
        tap("Update Memory")
        XCTAssertTrue(prompt.waitForExistence(timeout: 6))
        prompt.buttons["Save"].tap()
        XCTAssertTrue(prompt.waitForNonExistence(timeout: 5))
        reopenMemory(saved)
        XCTAssertEqual(require("slideshow.mute").label, "Unmute")
        require("slide.Portrait")
        XCTAssertFalse(element("slide.Noon").exists)
        tap("slideshow.more")
        tap("Delete Memory")
        require("All the photos and videos will stay in your library.")
        app.buttons["Delete Memory"].firstMatch.tap()
        require("No Memories Available")
        XCTAssertFalse(element("memory." + saved).exists)
        tab("Library")
        for id in ["Portrait", "Noon", "Ribbon"] { require("photo." + id) }
    }
}
