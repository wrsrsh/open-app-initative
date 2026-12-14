import XCTest

extension OpenAppleBooksUITests {
    func testStaffReadingGuides() {
        start()
        let month = showPick("New This Month")
        snap(8, "monthly-card")
        month.tap()
        snap(169, "monthly-issue", "shelf.Staff Picks")
        position("shelf.Staff Picks", near: 0.16)
        expect("month.Staff Picks.book.styles")
        expect("month.Staff Picks.get.styles")
        snap(170, "monthly-shelves", "shelf.Mysteries & Thrillers")
        tap("shelf.Staff Picks")
        snap(171, "staff-intro", "staff.firsts")
        position("staff.firsts", near: 0.155)
        snap(172, "staff-choices", "editorial.book.styles")
        tap("staff.firsts")
        snap(173, "first-novels", "row.frankenstein")
        XCTAssertEqual(expect("action.frankenstein").label, "Read Frankenstein")
        position("firsts.note.frankenstein", near: 0.55)
        snap(174, "first-novel-note", "firsts.note.frankenstein")
        let styles = reach("action.styles")
        let title = "The Mysterious Affair at Styles"
        XCTAssertEqual(styles.label, "Get " + title)
        styles.tap()
        XCTAssertTrue(styles.wait(for: \.label, toEqual: "Read " + title, timeout: 5))
        reach("row.styles").tap()
        expect("books.author")
        XCTAssertEqual(expect("books.get").label, "Read")
        bookBack()
        XCTAssertEqual(expect("action.styles").label, "Read " + title)
    }

    func testReadingClub() {
        start()
        let club = showPick("The Classics Club")
        snap(9, "club-card")
        club.tap()
        snap(175, "reading-club", "club.save")
        let bookmark = expect("club.save")
        let original = bookmark.label
        let actions = ["Want to Read", "Remove from Want to Read"]
        XCTAssertTrue(actions.contains(original))
        let inverse = actions.first { $0 != original }!
        for action in [inverse, original] {
            bookmark.tap()
            XCTAssertTrue(bookmark.wait(for: \.label, toEqual: action, timeout: 5))
            let notice = element("reader.notice")
            if notice.exists { _ = notice.waitForNonExistence(timeout: 4) }
        }
        position("row.pride", near: 0.30)
        snap(176, "club-pick", "club.prompt")
        position("club.explore")
        snap(177, "club-more", "shelf.Listen to Previous Picks")
        position("club.group")
        snap(178, "club-all", "shelf.Read All the Picks")
        tap("club.next")
        expect("firsts.note.frankenstein")
        bookBack()
        tap("shelf.Read All the Picks")
        expect("row.pride")
    }
}
