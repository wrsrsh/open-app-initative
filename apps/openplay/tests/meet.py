"""Share one screen, pass a live replay and leave the solo profile intact."""

import argparse
from pathlib import Path

from playwright.sync_api import sync_playwright

from controller import PAD, Pilot
from play import APP, host
from routes import Routes
from scenarios import Scenarios


def profile(page):
    return page.evaluate("Object.fromEntries(Object.entries(localStorage).filter(([k])=>k.startsWith('kiteyard.')))")


class Local(Scenarios):
    def land(self):
        for _ in range(8):
            if self.page.locator("#dialog[open]").count():
                break
            self.step(180)
        assert self.mark()["complete"]
        assert self.page.inner_text("#dialog h2") == "Flight board"

    def run(self):
        p = self.page
        self.act("outfit")
        self.act("suit",3)
        self.make_crossing(False)
        self.glide()
        self.glide()
        self.finish_modal()
        self.act("home")
        baseline = profile(p)
        record = p.inner_text("#personal")
        assert record
        self.still("01-personal")
        self.act("party")
        p.locator("#party-count").select_option("3")
        p.locator("#party-rule").select_option("1")
        self.step()
        assert p.locator("#team div:visible").count() == 3
        assert "two seconds" in p.inner_text("#party-hint")
        self.still("02-setup")
        self.act("party-start")
        assert self.mark()["meet"] == {"round":1,"pilot":0,"leader":-1}
        assert self.mark()["outfit"] == 0
        self.glide()
        assert self.mark()["flags"] == 1
        self.glide()
        self.land()
        self.still("03-handoff")
        assert p.inner_text(".handoff strong") == "Pass to Mint"
        self.key("Escape")
        assert p.inner_text("#dialog h2") == "End this match?"
        self.act("close")
        self.act("next-pilot")
        assert self.mark()["meet"] == {"round":1,"pilot":1,"leader":0}
        assert self.mark()["outfit"] == 1
        assert self.mark()["flags"] == self.mark()["seconds"] == 0
        self.glide()
        assert "Flag 1" in p.inner_text("#toast")
        same = self.mark()["movingTriangles"]
        for _ in range(3):
            self.step(190)
        ghost = self.mark()["movingTriangles"]
        assert ghost > same+100, (same,ghost)
        self.still("04-ghost")
        self.glide()
        self.land()
        self.still("05-standings")
        assert p.inner_text(".handoff strong") == "Pass to Orchid"
        self.act("next-pilot")
        self.key("Escape")
        self.act("retire")
        self.act("close")
        assert "breather" in p.inner_text("#dialog h2")
        self.act("close")
        self.key("Shift+r")
        assert self.mark()["meet"]["pilot"] == 2
        self.key("Escape")
        self.act("retire")
        self.act("retire-pilot")
        self.still("06-podium")
        assert "Coral wins" in p.inner_text(".handoff strong")
        assert p.locator(".result-row").count()==3
        assert "Retired" in p.locator(".result-row").last.inner_text()
        self.act("another-round")
        assert self.mark()["meet"] == {"round":2,"pilot":1,"leader":-1}
        assert self.mark()["outfit"] == 1
        self.still("07-rematch")
        self.act("pause")
        self.act("leave-meet")
        self.act("home")
        assert self.mark()["outfit"] == 3 and self.mark()["meet"] is None
        assert profile(p) == baseline and p.inner_text("#personal") == record
        self.act("play")
        assert self.mark()["outfit"] == 3 and p.locator("#pilot-tag").is_hidden()
        self.act("pause")
        self.act("home")
        self.evidence.update({"party": "3 pilots on a custom course", "movingTriangles":[same,ghost],
                              "unchangedProfile":True,"personal":record})


class Friends(Routes):
    def after_flag(self,index,state):
        if state["flags"]==1 and index==0:
            self.contact("touchEnd")
            self.held = self.pressed = False
            for _ in range(6):
                self.step(145)
            return self.mark()
        if index==1:
            self.splits.append(self.page.inner_text("#toast"))
        return state

    def run(self):
        self.touch=self.page.context.new_cdp_session(self.page)
        self.splits=[]
        self.act("tour",1)
        self.still("0-01-wind")
        baseline=profile(self.page)
        self.act("party")
        self.still("0-02-setup")
        self.act("party-start")
        a=self.course(0,running=True)
        assert "Pass to Mint" in self.page.inner_text(".handoff strong")
        self.act("next-pilot")
        b=self.course(1,running=True)
        assert b["seconds"]<a["seconds"]
        assert "ahead" in self.splits[-1], self.splits
        assert "Mint wins" in self.page.inner_text(".handoff strong")
        self.act("home")
        assert self.mark()["outfit"]==0 and self.mark()["meet"] is None
        assert profile(self.page)==baseline
        assert not self.page.inner_text("#personal")
        self.evidence.update({"flights":[a,b],"unchangedProfile":True,"splits":self.splits})
        self.touch.detach()


class Compact(Pilot):
    def fit(self, selectors):
        problems=self.page.evaluate("""sels=>sels.flatMap(s=>{
            const e=document.querySelector(s), r=e.getBoundingClientRect();
            if(!r.width || r.left<0 || r.right>innerWidth+.5 || r.bottom>innerHeight+.5 || r.top<0 ||
               (e.matches("button") && !e.contains(document.elementFromPoint(r.left+r.width/2,r.top+r.height/2))) ||
               e.scrollWidth>e.clientWidth+1)return [s];
            return [];
        })""",selectors)
        assert not problems,problems

    def run(self):
        p=self.page
        self.act("settings")
        self.click("#contrast")
        self.act("close")
        for w,h in [(320,568),(375,667),(390,844),(768,1024),(568,320),(844,390),(1024,768)]:
            p.set_viewport_size({"width":w,"height":h})
            self.step()
            self.fit(["#party",'[data-act=play]','[data-act=remix]'])
        p.set_viewport_size({"width":320,"height":568})
        self.step()
        self.still("01-lobby")
        p.evaluate(PAD.read_text())
        self.tap(15)
        for _ in range(30):
            if p.evaluate("document.activeElement.id==='party'"):
                break
            self.tap(13)
        self.tap(0)
        assert p.inner_text("#dialog h2")=="Pass and play"
        p.locator("#party-count").select_option("4")
        p.locator("#party-rule").select_option("1")
        self.step()
        self.fit(['[data-act="party-start"]'])
        self.still("02-helmets")
        assert p.evaluate("dialog.scrollWidth<=dialog.clientWidth+1")
        self.act("party-start")
        for pilot in range(4):
            if pilot:
                self.act("next-pilot")
            assert self.mark()["outfit"]==pilot
            self.fit(["#pilot-tag","#route"])
            tag = p.locator("#pilot-tag").bounding_box()
            route = p.locator("#route").bounding_box()
            assert tag["x"]+tag["width"] <= route["x"], (pilot,tag,route)
            if pilot == 3:
                self.still("03-compact-flight")
            self.tap(9)
            self.paused()
            self.act("retire")
            self.act("retire-pilot")
        assert "No finishers" in p.inner_text(".handoff strong")
        self.still("03-board")
        assert p.evaluate("dialog.scrollWidth<=dialog.clientWidth+1")
        self.act("home")
        self.act("create")
        self.click("#new-form button[type=submit]")
        self.act("home")
        self.act("party")
        assert p.locator("#party-rule option").count()==1


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,default=APP.parents[1]/"checkpoints"/"openplay-meet")
    parser.add_argument("--record",action="store_true")
    args=parser.parse_args()
    server=host()
    try:
        with sync_playwright() as playwright:
            browser=playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url=f"http://127.0.0.1:{server.server_port}/"
            for device,journey in [("desktop",Local),("touch",Friends),("compact",Compact)]:
                folder=args.out.resolve()/device
                folder.mkdir(parents=True,exist_ok=True)
                run=journey(browser,url,device!="desktop",folder,args.record and device!="compact")
                try:
                    run.run()
                    run.finish()
                except Exception:
                    if not run.page.is_closed():
                        run.still("failure")
                    print(run.faults)
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Two touch flights, custom yard, profiles and four-player controls passed.")


if __name__=="__main__":
    main()
