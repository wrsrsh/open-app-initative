"""A moving deck, a high arch and an ordinary race with no state injection."""

import argparse
from hashlib import sha256
from pathlib import Path

from playwright.sync_api import sync_playwright

from controller import PAD, Pilot
from lab import Lab
from play import APP, host


class Tide(Lab):
    def build(self):
        p = self.page
        self.act("create")
        p.locator('input[name="name"]').fill("Rising waters")
        self.click("#new-form button[type=submit]")
        if self.mobile:
            self.browse_to(13)
            self.still("01-kit")
            self.act("kit",13)
            self.point(0,0)
            self.act("tool","select")
            self.point(0,0)
            self.act("props")
        else:
            self.key("t")
            self.still("01-kit")
            self.key("Enter")
        self.act("rotate")
        assert "Starts rising." in p.inner_text("#inspector")
        self.still("02-phase")
        self.act("rotate")
        self.click("#ribbon")
        piece=self.mark()["selection"]
        assert piece["kind"]==13 and piece["turn"]==2 and piece["ribbon"]
        assert "Starts high." in p.inner_text("#inspector")
        self.still("03-high")
        if self.mobile:
            self.act("props")
            self.point(0,-8)
            self.act("props")
        else:
            self.key("PageUp")
        for _ in range(6):
            self.act("dimension","h+")
        assert self.mark()["selection"]["h"]==6
        if self.mobile:
            self.act("props")
        self.still("04-arch")
        self.act("lab")
        line=self.mark()["lab"]
        assert (line["from"],line["to"])==(2,1),line
        assert line["arrived"],line
        self.evidence["preview"]=line
        self.still("05-plan")
        self.select("from",0)
        line=self.select("to",2)
        assert line["arrived"],line
        self.still("06-boarding")
        self.act("close")
        self.act("file")
        with p.expect_download() as item:
            self.act("download")
        self.backup=item.value.path().read_bytes()
        self.evidence["file"]=sha256(self.backup).hexdigest()
        self.act("close")
        self.act("home")

    def sail(self):
        p=self.page
        self.act("play")
        assert self.mark()["lab"] is None
        self.controls()
        self.still("07-start")
        self.hold(True)
        for _ in range(11):
            self.step(86)
        # Let go of movement while keeping jump held until the landing.
        if self.mobile:
            self.steer(0,0,True)
        else:
            p.keyboard.up("w")
        for _ in range(14):
            self.step(86)
        self.release()
        low=self.mark()
        assert low["ground"]==2 and low["ribbons"]==1,low
        assert low["lift"]["level"]<.04 and low["lift"]["rising"]
        assert "Low tide" in p.inner_text("#tide")
        self.still("08-low")
        self.act("pause")
        paused=self.mark()
        for _ in range(6):
            self.step(165)
        assert self.mark()["lift"]==paused["lift"]
        assert self.mark()["position"]==paused["position"]
        self.act("close")
        for _ in range(5):
            self.step(86)
        self.still("09-rising")
        for _ in range(7):
            self.step(86)
        high=self.mark()
        assert high["lift"]["level"]>.55 and high["lift"]["rising"],high
        assert "Jump higher!" in p.inner_text("#tide")
        self.still("10-cue")
        self.evidence["ride"]={k:s["position"] for k,s in [("low",low),("high",high)]}
        self.evidence["pause"]=paused["seconds"]
        self.hold(True)
        for _ in range(7):
            self.step(86)
        assert self.mark()["lift"] is None and self.mark()["position"][1]>4.
        self.still("11-surge")
        for _ in range(12):
            self.step(86)
            if self.mark()["complete"]:
                break
        self.release()
        result=self.mark()
        assert result["complete"] and result["falls"]==0 and result["ground"]==1,result
        self.evidence["finish"]=result["seconds"]
        for _ in range(8):
            self.step(150)
        assert "Course complete!" in p.inner_text("#dialog h2")
        self.still("12-arrived")
        self.act("home")
        self.record=p.inner_text("#personal")
        assert self.record

    def retrieve(self):
        p=self.page
        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.step()
        self.act("library")
        p.locator("#upload").set_input_files({
            "name":"Rising waters.kite","mimeType":"application/octet-stream","buffer":self.backup,
        })
        p.wait_for_selector("body[data-screen=builder]")
        self.step()
        self.act("tool","select")
        self.point(0,0)
        assert self.mark()["selection"]["turn"]==2
        self.act("file")
        with p.expect_download() as item:
            self.act("download")
        assert item.value.path().read_bytes()==self.backup
        self.act("close")
        self.still("13-imported")
        self.act("home")
        assert p.inner_text("#personal")==self.record
        self.still("14-record")

    def run(self):
        if self.mobile:
            self.touch=self.page.context.new_cdp_session(self.page)
        self.build()
        self.sail()
        self.retrieve()


class Compact(Pilot):
    def run(self):
        p=self.page
        p.set_viewport_size({"width":320,"height":568})
        self.act("settings")
        self.click("#contrast")
        self.act("close")
        self.act("create")
        self.click("#new-form button[type=submit]")
        p.evaluate(PAD.read_text())
        self.sample()
        self.tap(0)
        for _ in range(8):
            self.tap(5)
        assert "Tide lift low" in p.inner_text("#hint")
        self.still("01-preview")
        self.tap(2)
        self.tap(2)
        self.tap(0)
        assert self.mark()["selection"]["kind"]==13
        assert self.mark()["selection"]["turn"]==2
        self.tap(3)
        self.sample([0],[0,-1,0,0],steps=11,ms=86)
        self.sample([0],steps=13,ms=86)
        assert self.mark()["ground"]==2
        self.still("02-low")
        self.evidence["screens"]=[]
        for width,height in [(320,568),(390,844),(568,320),(844,390),(768,1024),(1024,768)]:
            p.set_viewport_size({"width":width,"height":height})
            self.sample(steps=4,ms=145)
            assert self.mark()["ground"]==2
            assert p.evaluate("""()=>{
              const b=tide.getBoundingClientRect();
              if(!b.height||b.left<=0||b.right>=innerWidth||b.bottom>=innerHeight)return false;
              return ['jump','joystick'].every(id=>{
                const q=document.getElementById(id).getBoundingClientRect();
                return q.left>b.right||q.top>b.bottom||q.bottom<b.top||q.right<b.left;
              });
            }"""),(width,height)
            self.evidence["screens"].append([width,height])
            if width==568:
                self.still("03-landscape")
        self.evidence["controller"]="Simulated standard mapping, slot 1"


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,default=APP.parents[1]/"checkpoints"/"openplay-tide")
    parser.add_argument("--record",action="store_true")
    args=parser.parse_args()
    server=host()
    try:
        with sync_playwright() as playwright:
            browser=playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url=f"http://127.0.0.1:{server.server_port}/"
            for device,journey in [("desktop",Tide),("touch",Tide),("compact",Compact)]:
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
    print("Timed rides, pause, import, close-ups and compact controller placement passed.")


if __name__=="__main__":
    main()
