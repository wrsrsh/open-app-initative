import XCTest

/// Each run targets an independently encrypted sample vault. No production account, notification,
/// payment method, Health sample or private journal is accessed by this suite.
@MainActor
final class OpenFloUITests:XCTestCase {
    lazy var app = XCUIApplication()

    func launch(sample:Bool=true,reset:Bool=true,mid:Bool=false,period:Bool=false,extra:[String]=[]){
        continueAfterFailure=false
        app.launchArguments=["-flo-study","-AppleLanguages","(en)","-AppleLocale","en_US"]+extra
        // Passing reset:false must never replace an existing journal with fixtures.
        if sample && reset {app.launchArguments.append("-sample")}
        if reset {app.launchArguments.append("-reset")}
        if mid {app.launchArguments.append("-mid")}
        if period {app.launchArguments.append("-period")}
        app.launch()
        if sample {_ = need("profile")}
    }
    func find(_ id:String)->XCUIElement {
        app.descendants(matching:.any).matching(identifier:id).firstMatch
    }
    @discardableResult
    func need(_ id:String,file:StaticString = #filePath,line:UInt = #line)->XCUIElement {
        let element=find(id)
        XCTAssertTrue(element.exists || element.waitForExistence(timeout:7),"Missing \(id)",file:file,line:line)
        return element
    }
    @discardableResult
    func visible(_ id:String,file:StaticString = #filePath,line:UInt = #line)->XCUIElement {
        let element=find(id)
        if !element.exists && !element.waitForExistence(timeout:2) {app.swipeUp()}
        for _ in 0..<6 {
            if element.exists {
                let f=element.frame
                if f.intersects(app.frame) && element.isHittable {return element}
                if f.midY<app.frame.midY {app.swipeDown(velocity:.slow)}
                else {app.swipeUp(velocity:.slow)}
            } else {app.swipeUp(velocity:.fast)}
        }
        XCTAssertTrue(element.exists && element.frame.intersects(app.frame) && element.isHittable,
                      "Cannot reach \(id)",file:file,line:line)
        return element
    }
    func tap(_ id:String,file:StaticString = #filePath,line:UInt = #line){
        let target=visible(id,file:file,line:line)
        XCTAssertTrue(target.isEnabled,"Disabled \(id)",file:file,line:line)
        target.tap()
    }
    func toggle(_ id:String,file:StaticString = #filePath,line:UInt = #line){
        visible(id,file:file,line:line).coordinate(withNormalizedOffset:CGVector(dx:0.92,dy:0.5)).tap()
    }
    func enter(_ id:String,_ content:String,file:StaticString = #filePath,line:UInt = #line){
        let target=visible(id,file:file,line:line)
        target.tap()
        target.typeText(content)
    }
    func back(){
        let button=app.navigationBars.buttons.firstMatch
        XCTAssertTrue(button.waitForExistence(timeout:4))
        button.tap()
    }
    func proof(_ name:String,waiting id:String?=nil,file:StaticString = #filePath,line:UInt = #line) {
        if let id {need(id,file:file,line:line)}
        let screenshot=XCUIScreen.main.screenshot()
        let attachment=XCTAttachment(screenshot:screenshot)
        attachment.name="flo-\(name)--at-\(Int64(Date().timeIntervalSince1970*1000))"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
    func shot(_ number:Int,_ name:String,_ id:String?=nil,file:StaticString = #filePath,line:UInt = #line) {
        if let id { need(id,file:file,line:line) }
        // Existence precedes the final composited frame of a sheet, wheel or tab.
        // Keep the intentionally brief loading and intermediate states observable.
        let transient: Set<Int> = [76,77,83,99,100,138,139,140,156,165,190,222,246,257,286,288,332,340,354]
        if !transient.contains(number) {
            let delay = [12,37,249,272,274,279,282].contains(number) ? 0.82 : 0.5
            RunLoop.current.run(until: Date(timeIntervalSinceNow: delay))
        }
        proof(String(format:"%03d-",number)+name,file:file,line:line)
    }
    func chooseWheel(_ wheel:XCUIElement,_ value:String,file:StaticString = #filePath,line:UInt = #line) {
        wheel.adjust(toPickerWheelValue:value)
        let until=Date().addingTimeInterval(4)
        while Date() < until && wheel.value as? String != value {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertEqual(wheel.value as? String,value,file:file,line:line)
    }
    func settings(_ id:String=""){
        tap("profile")
        if !id.isEmpty {tap("settings-"+id)}
    }
    func intro(){
        launch(sample:false)
        tap("intro-1")
        tap("intro-2")
        tap("intro-3")
    }
    func testFirstWelcomeAndGoals(){
        launch(sample:false)
        shot(1,"splash","intro-1");tap("intro-1")
        shot(2,"welcome","intro-2");tap("intro-2")
        shot(3,"mission","intro-3");tap("intro-3")
        shot(4,"consent","consent-0")
        XCTAssertFalse(need("setup-next").isEnabled)
        visible("consent-all");shot(5,"consent-list")
        tap("consent-all");shot(6,"accepted")
        tap("consent-0")
        XCTAssertFalse(need("setup-next").isEnabled)
        tap("consent-0");tap("setup-next")
        shot(7,"name","setup-name");enter("setup-name","Sam");shot(8,"named")
        tap("setup-next");shot(9,"hello","greeting");tap("greeting")
        shot(10,"user","setup-self");tap("setup-self")
        shot(11,"year","birth-year")
        chooseWheel(app.pickerWheels.firstMatch,"1995")
        shot(12,"birth-year");tap("setup-next")
        shot(13,"quote");tap("setup-next")
        shot(14,"goals","interest-2");tap("interest-2");tap("interest-3");shot(15,"chosen")
        tap("setup-back");tap("setup-next")
        XCTAssertTrue(need("interest-2").isSelected)
        XCTAssertTrue(need("interest-3").isSelected)
        tap("setup-next")
        shot(16,"battery");tap("setup-next");shot(17,"signals");tap("setup-next");shot(18,"ready")
        tap("setup-next");shot(19,"reasons","reason-0");tap("reason-0");shot(20,"reasons-selected")
        tap("setup-next");shot(21,"patterns");tap("setup-next");shot(22,"feelings","attitude-0")
        tap("attitude-0");shot(23,"feelings-selected");tap("setup-next");shot(24,"example")
        tap("setup-next");shot(25,"quotes");tap("setup-next");shot(26,"journey")
        tap("setup-next");shot(27,"history","setup-dates");tap("setup-dates")
        shot(28,"choose-day","setup-previous-month");tap("setup-previous-month")
        shot(29,"previous-month","date-2026-09-09");tap("date-2026-09-09")
        shot(30,"review","setup-confirm");tap("date-2026-09-13");tap("date-2026-09-13")
        tap("setup-confirm");shot(31,"summary");tap("setup-next");shot(32,"analysis");tap("setup-next")
        shot(33,"symptoms","top-tag-Fatigue");tap("top-tag-Fatigue");shot(34,"symptoms-selected")
        tap("setup-next");shot(35,"partner","setup-invite");tap("setup-no-invite")
        shot(36,"height","height-inches")
        chooseWheel(app.pickerWheels.element(boundBy:1),"6 in")
        shot(37,"height-picked");tap("setup-next");shot(38,"night");tap("setup-next")
        shot(39,"sleep","sleep-choice-2");tap("sleep-choice-2");shot(40,"sleep-summary","sleep-summary-range")
        XCTAssertTrue(need("sleep-summary-range").label.contains("7–9"))
        tap("setup-next");shot(41,"progress");tap("setup-next");shot(42,"comparison");tap("setup-next")
        shot(43,"pledge","setup-seal")
        visible("setup-seal").press(forDuration:0.2)
        XCTAssertFalse(find("plan-list").exists)
        visible("setup-seal").press(forDuration:1.6)
        shot(44,"plans","plan-list")
        tap("plan-limited");tap("offline-journal")
        need("profile")
        app.terminate()
        launch(sample:false,reset:false)
        need("profile")
        XCTAssertFalse(find("intro-1").exists)
    }
    func testReturnAndRecovery(){
        intro()
        tap("consent-all");tap("setup-next");tap("setup-skip")
        tap("setup-self");tap("setup-skip");tap("setup-next")
        shot(14,"return-start","interest-2")
        tap("setup-login")
        shot(350,"return","example-address")
        tap("example-address");shot(351,"return-address")
        tap("account-next");shot(352,"return-passphrase","example-passphrase")
        tap("example-address");XCTAssertFalse(find("example-passphrase").exists)
        tap("example-address");tap("account-next")
        tap("account-fail");proof("failed-account",waiting:"account-failed")
        tap("account-recovery");tap("Reset example")
        tap("example-address");tap("account-next");tap("example-passphrase");shot(353,"return-ready")
        tap("account-next");shot(354,"return-opening","account-opening")
        shot(65,"return-home","battery-open")
    }
    func testExamplePartnerAndPlan(){
        intro()
        tap("consent-all");tap("setup-next")
        enter("setup-name","Temporary");tap("setup-skip")
        tap("setup-partner-code");tap("pair-fill");tap("pair-review");tap("pair-complete")
        tap("setup-skip");tap("setup-next");tap("setup-skip")
        for _ in 0..<3 {tap("setup-next")}
        tap("setup-skip");tap("setup-next");tap("setup-skip")
        for _ in 0..<3 {tap("setup-next")}
        tap("setup-dates");tap("setup-previous-month");tap("date-2026-09-12")
        tap("setup-confirm");tap("setup-next");tap("setup-next");tap("setup-skip")
        shot(35,"invitation-start","setup-invite")
        tap("setup-invite");shot(45,"invitation","setup-invite-send");tap("setup-invite-send")
        shot(46,"invitation-sent","setup-invite-finish");tap("setup-invite-finish")
        tap("setup-skip");tap("setup-next");tap("setup-skip");tap("setup-next");tap("setup-next");tap("pledge-alternate")
        shot(44,"subscription-start","plan-list")
        tap("plan-list");shot(47,"plan-list","offer-0");tap("offer-0");shot(48,"trial")
        tap("plan-back");tap("plan-continue");shot(49,"pending","plan-cancel")
        tap("plan-cancel");tap("plan-continue");tap("plan-fail")
        proof("plan-failed",waiting:"plan-retry");tap("plan-retry");tap("plan-approve")
        shot(50,"success","plan-next");tap("plan-next");shot(51,"gift");tap("plan-next")
        shot(52,"offer");tap("plan-next");shot(53,"welcome-tour");tap("plan-next")
        shot(54,"tour");tap("plan-next");toggle("plan-reminder");shot(55,"reminder");tap("plan-next")
        shot(56,"additional","conversation-sample")
        tap("conversation-sample")
        let first = need("conversation-question").label
        tap("conversation-next")
        XCTAssertNotEqual(need("conversation-question").label,first)
        tap("conversation-back")
        XCTAssertEqual(need("conversation-question").label,first)
        tap("conversation-done")
        tap("plan-next")
        shot(57,"lesson")
        tap("plan-next")
        shot(58,"register","signup-email");tap("signup-email");shot(59,"account","example-address")
        tap("example-address");shot(60,"example-address");tap("account-next")
        shot(61,"rules","example-passphrase");tap("example-passphrase");shot(62,"passphrase")
        tap("account-next");shot(63,"registered-today","cycle-info")
    }
}
