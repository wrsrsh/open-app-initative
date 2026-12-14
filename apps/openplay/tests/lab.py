"""Find a crossing, fly it, adjust the landing and check local course data."""

import argparse
from pathlib import Path

from playwright.sync_api import sync_playwright

from controller import PAD, Pilot
from meet import profile
from play import APP, host
from routes import Routes


class Lab(Routes):
    def select(self, field, value):
        self.page.locator("#lab-" + field).select_option(str(value))
        self.step()
        return self.mark()["lab"]

    def controls(self):
        self.pressed = self.held = False
        if not self.mobile:
            return
        p = self.page
        stick = p.locator("#joystick").bounding_box()
        button = p.locator("#jump").bounding_box()
        self.x = stick["x"] + stick["width"] / 2
        self.y = stick["y"] + stick["height"] / 2
        self.radius = stick["width"] * .30
        self.jump = {
            "id": 2, "x": button["x"] + button["width"] / 2,
            "y": button["y"] + button["height"] / 2,
        }

    def hold(self, jump=False):
        if self.mobile:
            self.steer(0, -1, jump)
        else:
            self.page.keyboard.down("w")
            if jump:
                self.page.keyboard.down("Space")

    def release(self):
        if self.mobile:
            self.contact("touchEnd")
        else:
            self.page.keyboard.up("Space")
            self.page.keyboard.up("w")
        self.pressed = self.held = False

    def finish_trial(self):
        for _ in range(10):
            if self.page.locator("dialog[open]").count():
                break
            self.step(135)
        assert "Target reached!" in self.page.inner_text("#dialog-title")

    def run(self):
        p = self.page
        if self.mobile:
            self.touch = p.context.new_cdp_session(p)
        p.emulate_media(reduced_motion="no-preference")
        self.act("create")
        p.locator('input[name="name"]').fill("Bluebell Crossing")
        self.click("#new-form button[type=submit]")
        original = profile(p)
        self.still("01-yard")
        if self.mobile:
            self.act("lab")
        else:
            self.key("l")
        assert self.mark()["lab"]["arrived"]
        miss = self.select("method", 1)
        assert not miss["arrived"] and 5.4 < miss["closest"] < 5.6
        for _ in range(6):
            self.step(130)
        self.still("02-miss")
        best = self.select("method", 0)
        assert best["arrived"] and best["line"] == 6 and best["slow"]
        for _ in range(6):
            self.step(136)
        self.still("03-glide")
        self.select("view", 1)
        self.still("04-above")
        self.select("view", 2)
        self.still("05-behind")
        self.evidence["jump"] = miss
        self.evidence["recommended"] = best
        self.act("lab-fly")
        self.controls()
        assert self.mark()["safe"] == 0 and self.mark()["mode"] == 1
        assert self.page.locator("#time").inner_text()=="½ speed"
        self.hold()
        self.step(140)
        assert .06 <= self.mark()["seconds"] <= .08
        self.release()
        self.act("pause")
        self.act("lab-speed")
        self.act("reset")
        assert self.mark()["seconds"] == 0 and self.mark()["falls"] == 1
        self.hold()
        self.step(140)
        assert .13 <= self.mark()["seconds"] <= .15
        for _ in range(14):
            self.step(100)
            if self.mark()["falls"] == 2:
                break
        self.release()
        assert self.mark()["falls"] == 2 and self.mark()["safe"] == 0
        assert self.mark()["seconds"] == 0
        self.act("pause")
        self.act("lab-speed")
        self.act("reset")
        for _ in range(10):
            self.step(190)
        assert self.mark()["seconds"] == 0
        assert float(p.locator("#flash").evaluate("e=>e.style.opacity"))==0
        self.still("06-takeoff")
        self.hold()
        for _ in range(5):
            self.step(140)
        assert "now" in p.inner_text("#onboard")
        self.still("07-cue")
        self.hold(True)
        for _ in range(9):
            self.step(140)
        assert self.mark()["gliding"], self.mark()
        self.still("08-flight")
        for _ in range(14):
            self.step(140)
            if self.mark()["complete"]:
                break
        self.release()
        landed = self.mark()
        assert landed["complete"] and landed["ground"] == 1, landed
        assert abs(landed["seconds"] - best["seconds"]) < .05
        self.evidence["manual"] = landed["seconds"]
        self.finish_trial()
        self.still("09-target")
        self.act("back-edit")
        assert self.mark()["lab"]["view"] == 2
        self.act("lab-move")
        assert self.mark()["selection"]["kind"] == 8 and self.mark()["revision"] == 0
        assert profile(p) == original
        self.act("dimension", "h+")
        self.act("dimension", "h+")
        self.still("10-raised")
        if self.mobile:
            self.act("props")
        self.act("lab")
        assert self.mark()["lab"]["to"] == 1
        assert not self.mark()["lab"]["arrived"]
        self.select("view", 0)
        self.still("11-high")
        self.act("close")
        self.act("undo")
        self.act("undo")
        assert self.mark()["selection"]["h"]==0
        assert profile(p) == original
        self.act("tool", "select")
        self.act("kit", 12)
        self.point(0,0,3)
        self.act("tool","select")
        self.point(0,0,3)
        self.act("lab")
        ring = self.mark()["lab"]
        assert ring["to"] == 2 and ring["arrived"]
        self.evidence["hoop"] = ring
        self.still("12-hoop")
        self.act("lab-fly")
        self.controls()
        self.hold(True)
        for _ in range(18):
            self.step(140)
            if self.mark()["complete"]:
                break
        self.release()
        assert self.mark()["complete"] and self.mark()["ground"] < 0
        self.finish_trial()
        self.still("13-hoop-hit")
        self.act("lab-done")
        self.act("test")
        assert self.mark()["lab"] is None and self.mark()["seconds"]==0
        assert p.locator("#route").inner_text()=="Face finish"
        self.still("14-full")
        self.act("back-edit")
        self.act("home")
        assert p.inner_text("#personal")==""
        self.evidence["record"] = "No record from gap practice or full tests"


class Compact(Pilot):
    def focus(self, selector):
        for _ in range(12):
            if self.page.evaluate("(q)=>document.activeElement.matches(q)",selector):
                return
            self.tap(13)
        raise AssertionError(self.page.evaluate("document.activeElement.outerHTML"))

    def run(self):
        p = self.page
        p.set_viewport_size({"width":320,"height":568})
        self.act("settings")
        self.click("#contrast")
        self.act("close")
        self.act("remix")
        p.evaluate(PAD.read_text())
        self.sample()
        self.tap(9)
        self.focus('[data-act="lab"]')
        self.tap(0)
        assert self.mark()["lab"]["to"]==1
        self.focus("#lab-method")
        self.tap(15)
        assert self.mark()["lab"]["method"]==1
        self.tap(14)
        self.focus("#lab-from")
        for _ in range(4):
            self.tap(15)
        assert self.mark()["lab"]["lift"]
        self.focus("#lab-to")
        for _ in range(10):
            if self.mark()["lab"]["to"]==5:
                break
            self.tap(15)
        assert p.locator("#lab-method option").count()==3
        assert self.mark()["lab"]["from"]==4 and self.mark()["lab"]["to"]==5
        self.still("01-spring")
        self.evidence["layout"]=[]
        for width,height in [(320,568),(390,844),(412,915),(568,320),(844,390),(768,1024),(1024,768)]:
            p.set_viewport_size({"width":width,"height":height})
            self.step()
            panel=p.locator("#dialog").bounding_box()
            assert p.evaluate("""()=>{
              const {scrollWidth,clientWidth}=dialog;
              const a=document.querySelector('#dialog-title').getBoundingClientRect();
              const b=document.getElementById('lab-speed').getBoundingClientRect();
              return scrollWidth<=clientWidth+1 && a.right<=b.left && b.top>=0;
            }"""), panel
            for mode in range(3):
                p.locator("#lab-view").select_option(str(mode))
                self.step()
                view=self.mark()["view"]
                for x,y,z in [(1,1,-7),(0,4,-15)]:
                    d=[a-b for a,b in zip([x,y,z], view["eye"])]
                    def dot(axis):
                        return sum(a*b for a,b in zip(view[axis],d))
                    u=(1+dot("across")*view["lens"][0]/dot("ahead"))*width/2
                    v=(1-dot("above")*view["lens"][1]/dot("ahead"))*height/2
                    assert 0<u<width and 0<v<height, (u,v,width,height)
                    assert u<panel["x"] or v<panel["y"], (u,v,panel)
            self.evidence["layout"].append([width,height,3])
        p.set_viewport_size({"width":390,"height":844})
        self.focus('[data-act="lab-fly"]')
        self.tap(0)
        assert self.mark()["mode"] == 1 and self.mark()["safe"] == 4
        self.sample(axes=[0,-1,0,0],steps=4)
        self.still("02-launch")
        self.tap(9)
        self.paused()
        self.tap(1)
        self.sample()
        self.tap(3)
        assert self.mark()["falls"]==1 and self.mark()["seconds"]==0
        self.tap(9)
        self.focus('[data-act="lab-done"]')
        self.tap(0)
        assert self.mark()["lab"] is None
        self.act("home")
        self.act("club")
        self.act("job",0)
        self.key("l")
        assert self.mark()["lab"] is None and self.mark()["repair"]["id"]==0
        assert p.locator('[data-act="lab"]:visible').count()==0
        self.evidence["controller"]="Simulated standard mapping in slot 1"


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,default=APP.parents[1]/"checkpoints"/"openplay-lab")
    parser.add_argument("--record",action="store_true")
    args=parser.parse_args()
    server=host()
    try:
        with sync_playwright() as playwright:
            browser=playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url=f"http://127.0.0.1:{server.server_port}/"
            for device,journey in [("desktop",Lab),("touch",Lab),("compact",Compact)]:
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
    print("Both lab flights, camera views, target edits and controller practice passed.")


if __name__=="__main__":
    main()
