import XCTest

extension OpenPhotosUITests {
    func scrollTo(_ id:String,limit:Int=7,file:StaticString = #filePath,line:UInt = #line)->XCUIElement {
        let target=element(id)
        for _ in 0..<limit {
            if target.exists && target.isHittable {return target}
            if target.exists && target.frame.midY<app.frame.minY+80 {app.swipeDown(velocity:.slow)}
            else {app.swipeUp(velocity:.slow)}
        }
        XCTAssertTrue(target.exists && target.isHittable,"Couldn’t scroll to \(id)",file:file,line:line)
        return target
    }
    func testPhotoLibraryGrowthAndRemoval(){
        open(empty:true)
        snap(1,"no-media","library.examples")
        XCTAssertFalse(element("library.showScreenshots").exists)
        XCTAssertTrue(require("import.photos").isHittable)
        tap("library.examples")
        snap(2,"three-items",pier)
        tab("Collections");tap("profile")
        tap("profile.examples");tap("profile.close");tab("Library")
        snap(3,"more-items",pier)
        app.terminate()
        open(reset:false)
        require("photo.IMG_6382")
        require(pier)
    }

    func testPhotoStudioRemovalAndRelaunch() {
        open(portrait: true, studio: true)
        require("photo.Study18")
        tap("library.start")
        let selected = ["photo.Portrait", "photo.Ribbon", "photo.Noon"]
        func assertExposed(_ cell: String, below control: String) {
            let tile = require(cell)
            XCTAssertTrue(tile.isHittable)
            XCTAssertGreaterThanOrEqual(tile.frame.minY, require(control).frame.maxY)
        }
        assertExposed(selected[0], below: "grid.select")
        snap(3,"studio-before-removal","grid.select")
        tap("grid.select")
        XCTAssertFalse(require("selection.show").isEnabled)
        for cell in selected { assertExposed(cell, below: "selection.cancel") }
        snap(85,"start-removal","selection.show")
        for cell in selected {
            tap(cell)
            XCTAssertTrue(require(cell).isSelected)
        }
        XCTAssertEqual(require("selection.show").label, "3 Photos Selected")
        snap(86,"selected-items")
        tap("action.delete")
        snap(87,"confirm-removal","Delete 3 Photos")
        tap("Delete 3 Photos")
        assertExposed("photo.Study04", below: "grid.select")
        snap(88,"removed-items")
        for cell in selected { XCTAssertFalse(element(cell).exists) }
        app.terminate()
        open(reset: false)
        require("photo.Study18")
        app.swipeDown()
        require("photo.Study04")
        for cell in selected { XCTAssertFalse(element(cell).exists) }
        // The later studies share all three source files. The final proof is
        // a separately exported image with its own file on disk.
        require("photo.Study05")
        require("photo.Study06")
        tap("photo.Study04")
        require("viewer.back")
        tap("viewer.back")
        require("photo.Study04")
    }
    func testPhotoGridOptions(){
        portrait()
        tap("viewer.favorite");tap("viewer.back")
        snap(2,"pre-filter","photo.Portrait")
        tap("sortFilterButton")
        snap(77,"sort-options","Favorites")
        tap("Favorites")
        snap(78,"filter-active")
        point(0.025,0.85).tap()
        snap(79,"only-favorites","photo.Portrait")
        XCTAssertFalse(element(pier).exists)
        tap("sortFilterButton");tap("Remove Filter")
        point(0.025,0.85).tap()
        require(pier)
    }

    /// A fresh library with three subjects and 15 tall screenshot studies.
    /// The separate favorite-filter journey retains its three-item library.
    func testPhotoGridZoomAndScreenshots() {
        open(portrait: true, grid: true)
        require("photo.Study18")
        app.swipeDown()
        let portrait = require("photo.Portrait")
        XCTAssertTrue(portrait.isHittable)
        let initial = portrait.frame.width
        let position = portrait.frame.midY

        func showOptions() {
            if !element("Zoom In").exists {
                if !element("View Options").exists { tap("sortFilterButton") }
                tap("View Options")
            }
        }
        func closeOptions() {
            if element("Zoom In").exists || element("View Options").exists { point(0.025,0.84).tap() }
        }

        tap("sortFilterButton")
        snap(77,"before-zoom","View Options")
        showOptions()
        snap(80,"grid-options","Zoom In")
        tap("Zoom In")
        showOptions()
        tap("Zoom In")
        closeOptions()
        snap(81,"zoom-in","photo.Portrait")
        XCTAssertTrue(portrait.isHittable)
        XCTAssertGreaterThan(portrait.frame.width,initial * 2.8)
        XCTAssertGreaterThan(portrait.frame.midY,position)
        for _ in 0..<3 { showOptions(); tap("Zoom Out") }
        closeOptions()
        snap(82,"zoom-out","photo.Study18")
        XCTAssertLessThan(portrait.frame.width,initial * 0.7)
        XCTAssertTrue(portrait.isHittable)
        showOptions()
        tap("Zoom In")
        showOptions()
        tap("Aspect Ratio Grid")
        closeOptions()
        snap(83,"fit-grid","photo.Study04")
        XCTAssertEqual(portrait.frame.width,initial,accuracy:2)
        showOptions()
        tap("Screenshots")
        closeOptions()
        snap(84,"show-screenshots-off","photo.Portrait")
        for original in ["Portrait","Ribbon","Noon"] { XCTAssertTrue(require("photo."+original).isHittable) }
        for index in 4...18 { XCTAssertFalse(element(String(format:"photo.Study%02d",index)).exists) }
        app.terminate()
        open(reset: false)
        require("photo.Noon")
        XCTAssertFalse(element("photo.Study04").exists)
        showOptions()
        require("Square Photo Grid")
        tap("Screenshots")
        closeOptions()
        _ = scrollTo("photo.Study18")
        XCTAssertTrue(element("photo.Study18").isHittable)
    }

    /// The saved View Options switch must not strand a library of screenshots
    /// after the last regular photos are moved to Recently Deleted.
    func testPhotoScreenshotOnlyLibraryRecovery() {
        let originals = ["photo.Portrait", "photo.Ribbon", "photo.Noon"]
        let restore = "library.showScreenshots"

        func assertScreenshotsOff() {
            let button = require(restore)
            XCTAssertTrue(button.wait(for: \.isHittable, toEqual: true, timeout: 5))
            XCTAssertEqual(button.label, "Show Screenshots")
            XCTAssertTrue(require("sortFilterButton").isHittable)
            XCTAssertTrue(require("import.photos").isHittable)
            XCTAssertFalse(element("library.examples").exists)
            XCTAssertFalse(element("photo.Study04").exists)
            XCTAssertFalse(element("photo.Study18").exists)
        }
        func assertScreenshotsRestored() {
            require("photo.Study18")
            require("15 Photos")
            tap("library.start")
            XCTAssertTrue(require("photo.Study04").wait(for: \.isHittable, toEqual: true, timeout: 5))
            XCTAssertFalse(element(restore).exists)
            for original in originals { XCTAssertFalse(element(original).exists) }
        }

        open(portrait: true, grid: true)
        require("photo.Study18")
        tap("sortFilterButton")
        tap("View Options")
        tap("Screenshots")
        if element("Zoom In").exists || element("View Options").exists { point(0.025, 0.84).tap() }
        require("3 Photos")
        XCTAssertFalse(element("photo.Study18").exists)
        tap("grid.select")
        for original in originals {
            tap(original)
            XCTAssertTrue(require(original).isSelected)
        }
        tap("action.delete")
        tap("Delete 3 Photos")
        assertScreenshotsOff()
        app.terminate()
        open(reset: false)
        assertScreenshotsOff()
        record("screenshots-off-after-relaunch")
        tap(restore)
        assertScreenshotsRestored()
        app.terminate()
        open(reset: false)
        assertScreenshotsRestored()
        record("screenshots-restored-after-relaunch")
        tap("photo.Study04")
        require("viewer.back")
    }

    func createPortraitAlbum(){
        tap("viewer.more");tap("Add to Album");tap("album.first")
        let name=require("album.name")
        name.tap()
        name.typeText("Portrait")
        tap("album.save")
        require("viewer.back")
    }
    func testPhotoAddToAlbum(){
        portrait()
        tap("viewer.more")
        snap(60,"album-actions","Add to Album")
        tap("Add to Album")
        snap(73,"pick-album","album.first")
        tap("album.first")
        let name=require("album.name")
        name.tap()
        snap(75,"untitled-album")
        name.typeText("Portrait")
        snap(76,"portrait-album")
        tap("album.save");require("viewer.info")
        tap("viewer.more");tap("Add to Album")
        snap(74,"existing-album","album.add.Portrait")
        let chosen = require("album.add.Portrait")
        XCTAssertTrue(chosen.isSelected)
        XCTAssertGreaterThan(chosen.frame.width, app.frame.width * 0.65)
        chosen.tap()
        XCTAssertTrue(chosen.waitForNonExistence(timeout:5))
        let back = require("viewer.back")
        XCTAssertTrue(back.wait(for: \.isHittable, toEqual: true, timeout: 5))
        snap(5,"after-album","viewer.info")
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout:5))
        tab("Collections");scrollTo("collection.Albums").tap()
        tap("albums.item.Portrait")
        require("photo.Portrait")
        XCTAssertEqual(app.descendants(matching:.any).matching(identifier:"photo.Portrait").count,1)
    }
    func testPhotoSharedAlbumDraft(){
        portrait()
        createPortraitAlbum()
        tap("viewer.back");tab("Collections")
        snap(89,"before-albums","collection.Albums")
        tap("collection.Albums")
        snap(97,"personal","albums.item.Portrait")
        tap("Shared");snap(98,"shared-empty","albums.begin")
        tap("albums.begin");let field=require("shared.name")
        snap(101,"shared-draft","shared.people")
        XCTAssertFalse(require("shared.save").isEnabled)
        field.tap();field.typeText("Studio notes")
        snap(102,"shared-title")
        tap("shared.people")
        let address=require("participant.query")
        address.tap()
        snap(104,"participants")
        address.typeText("sam@example.invalid")
        snap(105,"person-query")
        tap("participant.add")
        snap(106,"chosen-person","participant.done")
        tap("participant.done")
        snap(107,"review-person","shared.save")
        tap("shared.save")
        snap(99,"saved-draft","albums.item.Studio notes")
        tap("Activity")
        snap(100,"activity","You created “Studio notes”")
        app.terminate()
        open(reset:false,portrait:true,small:true)
        tab("Collections")
        scrollTo("collection.Shared Albums").tap()
        tap("albums.item.Studio notes");tap("album.more");tap("Edit Album")
        require("sam@example.invalid")
        tap("shared.cancel");tap("album.back")
    }
    func testPhotoSharedCollection(){
        open(portrait:true,small:true)
        tab("Collections");tap("collection.Albums")
        tap("Shared")
        snap(98,"before-new-collection","albums.begin")
        tap("albums.begin")
        let field=require("shared.name")
        XCTAssertFalse(require("shared.save").isEnabled)
        snap(101,"empty-collection","shared.people")
        field.tap();field.typeText("Hills")
        snap(102,"ready-to-create")
        tap("shared.save")
        require("albums.item.Hills")
        app.navigationBars.buttons.firstMatch.tap()
        _=scrollTo("collection.Shared Albums")
        snap(103,"shared-collection")
    }
    func testPhotoCollectionsTour(){
        open(portrait:true,small:true)
        snap(2,"before-collections","photo.Portrait")
        tap("photo.Portrait")
        tap("viewer.favorite")
        XCTAssertEqual(require("viewer.favorite").label, "Unfavorite")
        tap("viewer.more")
        tap("Add to Album")
        tap("album.first")
        let name = require("album.name")
        name.tap()
        name.typeText("Portrait")
        tap("album.save")
        let back = require("viewer.back")
        XCTAssertTrue(back.wait(for: \.isHittable, toEqual: true, timeout: 5))
        back.tap()
        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
        tab("Collections")
        require("Portrait")
        tap("pin.Favorites")
        require("photo.Portrait")
        tap("album.back")
        snap(89,"all-collections","pins.edit")
        let row = require("pin.Map").frame.midY / app.frame.height
        point(0.88,row).press(forDuration: 0.06, thenDragTo: point(0.11,row),
                              withVelocity: .fast, thenHoldForDuration: 0.06)
        XCTAssertTrue(require("pin.Recently Deleted").wait(for: \.isHittable, toEqual: true, timeout: 5))
        snap(90,"more-pins")
        app.swipeUp(velocity:.slow)
        _ = scrollTo("featured.cover")
        _ = scrollTo("collection.Shared Albums")
        snap(91,"featured","collection.Shared Albums")
        let hidden = scrollTo("folder.Hidden")
        XCTAssertEqual(hidden.value as? String, "Locked")
        XCTAssertEqual(require("folder.Recently Deleted").value as? String, "Locked")
        snap(92,"tools","profile")
        app.swipeUp(velocity: .slow)
        snap(93,"reorder-end","Reorder")
        tap("Reorder")
        snap(110,"order","order.Pinned")
        let first=require("order.Memories")
        let second=require("order.Pinned")
        let x=app.frame.maxX-39
        let from=point(0,0).withOffset(CGVector(dx:x,dy:second.frame.midY))
        let to=point(0,0).withOffset(CGVector(dx:x,dy:first.frame.minY+3))
        record("reorder-ready")
        from.press(forDuration:0.68,thenDragTo:to,withVelocity:.slow,thenHoldForDuration:0.7)
        XCTAssertLessThan(second.frame.midY,first.frame.midY)
        snap(112,"new-order")
        tap("order.save")
        app.terminate();open(reset:false)
        tab("Collections")
        snap(113,"pinned-first","pins.edit")
        let standardWidth = require("pin.Favorites").frame.width
        tap("collections.more")
        // In an iOS menu, the system exposes the compact grid by its symbol description.
        let compact=app.buttons.matching(NSPredicate(format:"identifier == %@ OR label IN %@",
            "layout.Compact",["Small Grid","Compact"])).firstMatch
        XCTAssertTrue(compact.waitForExistence(timeout:5))
        snap(114,"layout")
        compact.tap()
        snap(115,"compact","pins.edit")
        XCTAssertLessThan(require("pin.Favorites").frame.width,standardWidth)
    }
    func testPhotoPinManagement(){
        open(portrait:true,small:true)
        tab("Collections")
        snap(89,"prior-to-pin","pins.edit")
        tap("pins.edit")
        snap(94,"pinned-list","pins.close")
        scrollTo("suggest.Featured Photos").tap()
        let target=require("pinned.Featured Photos")
        XCTAssertTrue(target.wait(for: \.isHittable,toEqual:true,timeout:5))
        snap(95,"pin-added")
        // The system edit control is a 22-point circle centered 28 points from
        // the leading edge on the study device. Prefer its VoiceOver action.
        let removal = app.buttons["Delete Featured Photos"].firstMatch
        if removal.exists && removal.isHittable { removal.tap() }
        else {
            point(0,0).withOffset(CGVector(dx:28,dy:target.frame.midY-app.frame.minY)).tap()
        }
        snap(96,"unpin","Delete")
        tap("Delete")
        snap(94,"pin-removed","pins.close")
        XCTAssertTrue(target.waitForNonExistence(timeout:5))
        scrollTo("suggest.Featured Photos").tap()
        require("pinned.Featured Photos")
        tap("pins.close")
        open(reset:false)
        tab("Collections")
        tap("pins.edit")
        require("pinned.Featured Photos")
        XCTAssertFalse(element("suggest.Featured Photos").exists)
        record("pins-after-relaunch")
        tap("pins.close")
    }
    func testPhotoSearchCategories(){
        portrait()
        tap("viewer.favorite")
        createPortraitAlbum()
        tap("viewer.back")
        snap(2,"before-search","photo.Portrait")
        tab("Search")
        let field=require("library.search")
        field.tap()
        snap(123,"find")
        field.typeText("Favorit")
        snap(124,"matching-photos","photo.Portrait")
        field.typeText("es\n")
        snap(125,"favorites","photo.Portrait")
        tap("Clear search")
        field.typeText("Portrait\n")
        let collection=app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@", "Collections (")).firstMatch
        XCTAssertTrue(collection.waitForExistence(timeout:4))
        collection.tap()
        snap(126,"album-matches")
    }
    func testPhotoVoiceSearchExample(){
        portrait();tap("viewer.back");tab("Search")
        let field=require("library.search")
        field.tap()
        snap(123,"voice-start")
        tap("search.voice")
        snap(127,"voice-example","search.listening",settle:0.22)
        XCTAssertTrue(element("search.listening").waitForNonExistence(timeout:5))
        snap(128,"transcript-example","photo.Portrait")
        XCTAssertEqual(field.value as? String,"Portrait")
    }
    func testPhotoPauseAndResumeExampleCopy() {
        open()
        tab("Collections")
        snap(89,"before-copy","profile")
        tap("profile")
        snap(116,"device-copy","copy.start")
        tap("copy.start");tap("Use Example Folder")
        snap(117,"copying","copy.pause")
        tap("copy.pause")
        snap(119,"pause-prompt","Pause Copy")
        tap("Pause Copy")
        snap(120,"paused","copy.resume")
        app.terminate()
        open(reset:false)
        tab("Collections");tap("profile")
        tap("copy.resume")
        let done=element("copy.verified")
        XCTAssertTrue(done.waitForExistence(timeout:40))
        XCTAssertTrue(done.label.hasPrefix("36 copied"),"Unexpected copy count \(done.label)")
        record("copy-relaunch-and-verify")
        tap("copy.done")
        require("copy.start")
        _=scrollTo("profile.resetFeatured")
        snap(118,"all-preferences")
    }
}
