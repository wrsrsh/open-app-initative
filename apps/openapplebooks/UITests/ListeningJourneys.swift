import XCTest

extension OpenAppleBooksUITests {
    func testAudiobookContinue() {
        start()
        XCTAssertTrue(tab("Audiobooks"))
        tap("feature.prideAudio")
        XCTAssertEqual(expect("books.get").label, "Listen")
        snap(132, "listen-now")
        tap("books.get")
        XCTAssertEqual(expect("audio.toggle").label, "Play")
        snap(133, "aligned-player")
        tap("audio.toggle")
        XCTAssertEqual(expect("audio.toggle").label, "Pause")
        snap(134, "listening")
        tap("audio.toggle")
        XCTAssertEqual(expect("audio.toggle").label, "Play")
        capture("books-135-paused")
        let before = expect("audio.position").value as? String
        tap("audio.forward")
        snap(136, "jump-ahead", delay: 0.18)
        let advanced = expect("audio.position").value as? String
        XCTAssertNotNil(advanced)
        XCTAssertNotEqual(advanced, before)
        tap("audio.minimize")
        XCTAssertEqual(expect("audio.miniToggle").label, "Play")
        capture("audio-mini-paused")
        tap("audio.miniBack")
        tap("audio.miniToggle")
        XCTAssertEqual(expect("audio.miniToggle").label, "Pause")
        capture("audio-mini-playing")
        tap("audio.mini")
        XCTAssertEqual(expect("audio.toggle").label, "Pause")
        XCTAssertNotEqual(expect("audio.position").value as? String, advanced)
        capture("audio-return-to-player")
        tap("audio.toggle")
    }
}
