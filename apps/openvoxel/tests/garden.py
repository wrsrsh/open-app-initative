"""Play the optional garden loop with ordinary field controls, saves and trails."""

import argparse
from hashlib import sha256
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from camera import Photos
from controller import PAD, Ranger
from play import APP, host


class Gardener(Ranger, Photos):
    def garden(self):
        if self.mobile:
            self.button("map")
            self.button("garden")
        else:
            self.key("u")
        self.journal()

    def journal(self):
        p=self.page
        assert p.inner_text("#heading")=="Weather garden"
        assert p.locator(".medallion").count()==3
        assert p.evaluate("book.scrollWidth<=book.clientWidth+1")
        assert not self.errors,self.errors

    def build(self, index):
        self.button("design",index)
        assert "Ready" in self.page.inner_text("#site-status")
        self.control("#construct")
        assert "Built" in self.page.inner_text("#site-status")
        if index==5:
            self.still("02-built")
        self.control("#construct")
        self.journal()

    def resume(self, number):
        p=self.page
        p.reload()
        p.wait_for_selector("body[data-screen=title]")
        self.observe()
        self.button("enter")
        self.garden()
        assert p.locator(".medallion.picked").count()==number

    def check(self, kind, stage):
        self.journal()
        assert kind in self.page.inner_text(".garden-card")
        assert stage in self.page.inner_text(".garden-card")

    def trail(self, label):
        self.button("bed-walk")
        self.step(75)
        if self.shown("approach"):
            self.hold_until_hidden("approach","w")
        self.step()
        assert self.shown("trail-bed")
        assert self.sample()["atTrailEnd"]
        if self.mobile:
            self.check_touch()
        self.still(label)
        if self.mobile:
            self.control("#trail-bed")
        else:
            self.key("g")
        self.journal()

    def check_touch(self):
        assert self.page.evaluate("""() => {
            const cursor=document.getElementById('trail-bed');
            const box=cursor.getBoundingClientRect();
            const cover=document.getElementById("guidance").getBoundingClientRect();
            const clear=b=>b.right<cover.left || b.left>cover.right || b.bottom<cover.top || b.top>cover.bottom;
            return cursor.contains(document.elementFromPoint(box.x+box.width/2,box.y+box.height/2)) &&
                ["stick","touch-buttons"].every(id=>clear(document.getElementById(id).getBoundingClientRect()));
        }"""), self.page.viewport_size

    def wake(self):
        if self.page.locator('[data-action="garden-haven"]:visible').count():
            self.button("garden-haven")
        assert self.sample()["shelter"]==2
        self.button("garden-rest")
        assert self.page.locator("#book").is_hidden()
        self.step(180)
        return self.sample()

    def run(self):
        p=self.page
        self.touch=p.context.new_cdp_session(p) if self.mobile else None
        self.observe()
        self.button("enter")
        self.garden()
        self.still("01-intro")
        self.build(5)
        assert p.locator(".seed").count()==3
        self.still("03-choose")
        self.button("plant",0)
        self.check("Amber poppy","Sprout")
        self.still("04-planted")
        self.build(0)
        assert self.sample()["built"]==23
        picked=[]
        for i,(kind,item,amount) in enumerate([
            ("Amber poppy",10,2),("Glass bells",8,4),("Timber lily",4,3)
        ]):
            if i:
                self.button("plant",i)
                self.check(kind,"Sprout")
            initial=self.sample()["items"]
            storm=self.wake()
            assert storm["rain"]>.94 and storm["day"]==i+1
            if i<2:
                self.still("05-rain" if i==0 else "10-snow")
            self.garden()
            self.check(kind,"Bud")
            assert ("Snow" if i==1 else "Rain") in p.inner_text(".garden-card")
            if i==0:
                self.still("06-bud")
                self.resume(0)
                self.check(kind,"Bud")
            sunrise=self.wake()
            assert 6.5<=sunrise["hour"]<6.55 and sunrise["day"]==i+2
            self.garden()
            self.check(kind,"In bloom")
            self.trail(["07-poppy","11-bells","13-lily"][i])
            self.check(kind,"In bloom")
            if i==0:
                self.still("08-harvest")
            self.button("harvest")
            self.journal()
            assert p.locator(".medallion.picked").count()==i+1
            expected=initial.copy()
            expected[item]+=amount
            assert self.sample()["items"]==expected
            picked.append(p.inner_text(".garden-receipt"))
            self.still(["09-amber","12-glass","14-bees"][i])
        assert "Honeybees" in p.inner_text(".bee-book")
        self.button("plant",2)
        # An early shower on Day 4 can water a new seed immediately.
        if "Sprout" in p.inner_text(".garden-card"):
            self.wake()
            self.garden()
        self.check("Timber lily","Bud")
        self.wake()
        self.garden()
        self.check("Timber lily","In bloom")
        assert "Fir × 4" in p.inner_text(".garden-card")
        self.trail("15-pollinator")
        self.button("close")
        if self.mobile:
            self.button("pause")
        else:
            self.key("Escape")
        with p.expect_download() as capture:
            self.button("export")
        backup=capture.value.path().read_bytes()
        assert backup[:5]==b"DUSK\x05"
        self.resume(3)
        self.check("Timber lily","In bloom")
        self.still("16-saved")
        self.button("close")
        if self.mobile:
            self.button("pause")
        else:
            self.key("Escape")
        self.button("title")
        self.button("worlds")
        self.button("new",1)
        self.import_file(backup)
        p.wait_for_selector("body[data-screen=play]")
        self.step()
        self.garden()
        self.check("Timber lily","In bloom")
        before=self.sample()["items"][4]
        self.button("harvest")
        assert self.sample()["items"][4]==before+4
        self.still("17-bonus")
        if self.touch:
            self.touch.detach()
        return {"rewards":picked,"bonusFir":4,"backup":sha256(backup).hexdigest(),"bytes":len(backup)}

    def compact(self):
        p=self.page
        self.observe()
        self.create(0,7031,"Honey hill",True)
        p.set_viewport_size({"width":320,"height":568})
        p.evaluate(PAD.read_text())
        self.send()
        self.tap(15)
        self.choose('[data-action="garden"]')
        self.choose('[data-action="design"][data-value="5"]')
        self.tap(0)
        self.tap(0)
        self.journal()
        self.still("01-phone")
        self.choose('[data-action="plant"][data-value="1"]')
        self.check("Glass bells","Sprout")
        self.choose('[data-action="garden-rest"]')
        self.tap(15)
        self.choose('[data-action="garden"]')
        self.check("Glass bells","Bud")
        self.choose('[data-action="garden-rest"]')
        self.garden()
        self.check("Glass bells","In bloom")
        self.still("02-bloom")
        self.touch=p.context.new_cdp_session(p)
        self.button("bed-walk")
        self.step()
        if self.shown("approach"):
            self.hold_until_hidden("approach","w")
        for w,h in [(320,568),(375,667),(390,844),(412,915),(768,1024),(568,320),(844,390)]:
            p.set_viewport_size({"width":w,"height":h})
            self.step()
            self.check_touch()
        self.touch.detach()
        self.control("#trail-bed")
        self.button("design",5)
        self.control("#construct")
        self.control("#construct")
        self.button("plant",2)
        self.check("Timber lily","Sprout")
        assert p.locator("#bed-site option").count()==2
        first,=p.locator('#bed-site option:has-text("Glass bells")').evaluate_all("xs=>xs.map(x=>x.value)")
        p.locator("#bed-site").select_option(first)
        self.check("Glass bells","In bloom")
        for w,h in [(320,568),(390,844),(768,1024),(568,320),(844,390)]:
            p.set_viewport_size({"width":w,"height":h})
            self.step()
            self.journal()
            target=p.locator('[data-action="harvest"]')
            target.scroll_into_view_if_needed()
            assert target.evaluate("""b=>{
                const r=b.getBoundingClientRect();
                return r.height>=38&&b.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2))
            }""")
            self.still(f"03-{w}-{h}")
        self.button("harvest")
        self.journal()
        assert "Glass bells harvested" in p.inner_text(".garden-receipt")


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,default=APP.parents[1]/"checkpoints"/"openvoxel-garden")
    parser.add_argument("--record",action="store_true")
    parser.add_argument("--only",choices=("desktop","touch","compact"))
    args=parser.parse_args()
    out=args.out.resolve()
    server=host()
    try:
        with sync_playwright() as pw:
            browser=pw.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url=f"http://127.0.0.1:{server.server_port}/?metrics"
            result={}
            for label in ("desktop","touch","compact"):
                if args.only and label!=args.only:
                    continue
                root=out/label
                root.mkdir(parents=True,exist_ok=True)
                session=Gardener(browser,url,root,label!="desktop",args.record and label!="compact")
                session.page.set_default_timeout(6500)
                try:
                    if label=="compact":
                        session.compact()
                        result[label]={}
                    else:
                        result[label]=session.run()
                    result[label]["captures"]=session.finish("garden")
                except Exception:
                    session.page.screenshot(path=root/"failure.png")
                    print(session.errors,session.sample())
                    raise
            browser.close()
            (out/"journey.json").write_text(json.dumps(result,indent=2)+"\n")
            print("Selected garden journeys passed.")
    finally:
        server.shutdown()
        server.server_close()


if __name__=="__main__":
    main()
