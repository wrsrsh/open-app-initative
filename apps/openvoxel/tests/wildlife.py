"""Reach four lookouts through the visible controls and save an expedition log."""

import argparse
from hashlib import sha256
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from camera import Photos
from controller import FORWARD, PAD, Ranger
from play import APP, host


class Observer(Ranger, Photos):
    def journal(self):
        if self.mobile:
            self.button("map")
            self.button("wildlife")
        else:
            self.key("l")
        self.check_cards()

    def check_cards(self):
        p = self.page
        assert p.inner_text("#heading") == "Wildlife"
        assert p.locator(".animal-card").count() == 4
        assert p.evaluate("() => book.scrollWidth <= book.clientWidth+1")

    def accessible(self, selector):
        assert self.page.locator(selector).evaluate("""e => {
            const r=e.getBoundingClientRect();
            return r.height>=38 && r.left>=0 && r.right<=innerWidth && r.top>=0 && r.bottom<=innerHeight
                && e.contains(document.elementFromPoint(r.left+r.width/2,r.top+r.height/2));
        }"""), selector

    def trail(self, which, label):
        self.button("wild-walk",which)
        self.step()
        if self.shown("approach"):
            self.hold_until_hidden("approach","w",140)
        self.step()
        assert self.shown("trail-camera")
        assert self.sample()["atTrailEnd"]
        self.still(label)
        if self.mobile:
            self.accessible("#trail-camera")
            self.control("#trail-camera")
        else:
            self.key("g")
        self.accessible("#sighting")

    def photo(self, which, title):
        p = self.page
        label = f"{which*3+2:02}-{title}"
        assert p.inner_text(".sightings") == f"{which} / 4"
        name = p.locator(".animal-card b").nth(which).text_content()
        self.trail(which,label+"-trail")
        log = p.locator("#sighting")
        assert log.text_content() == "Log " + name
        if which == 0:
            self.drag()
            if log.is_visible():
                self.drag()
            assert log.is_hidden()
            self.control("#realign")
            assert log.is_visible()
        self.still(f"{which*3+3:02}-{title}-finder")
        shape,size = ("portrait",(1440,1800)) if self.mobile else ("wide",(1920,1080))
        shot = self.export(shape,size,f"{which*3+4:02}-{title}")
        assert log.text_content() == "Log " + name
        if self.mobile:
            self.control("#sighting")
        else:
            self.key("l")
        assert "Journal" in log.text_content() and name in log.text_content()
        if which == 0:
            self.control("#grid")
            assert self.export(shape,size) == shot
            self.control("#grid")
            self.control("#sighting")
        elif self.mobile:
            self.control("#leave-studio")
        else:
            self.key("Escape")
        self.check_cards()
        assert p.inner_text(".sightings") == f"{which+1} / 4"
        assert "Day 1" in p.locator(".animal-card small").nth(which).text_content()

    def run(self):
        p = self.page
        self.shots = {}
        self.touch = p.context.new_cdp_session(p) if self.mobile else None
        self.observe()
        if self.mobile:
            self.button("enter")
        else:
            self.create(0,7031,"Foxglove",True)
        self.journal()
        self.still("01-notebook")
        for i,name in enumerate(["moth","teal","fox","owl"]):
            self.photo(i,name)
        assert "Fireflies" in p.inner_text("#book")
        self.still("14-complete")
        notes = p.locator(".animal-card small").all_text_contents()
        self.button("wild-walk",0)
        assert self.sample()["observed"] == 15
        if not self.mobile:
            self.key("t")
            self.button("wake",3)
            for _ in range(8):
                self.step(190)
            assert self.sample()["hour"] >= 20
            self.still("15-fireflies")
        else:
            self.still("15-revisit")
        if self.mobile:
            self.button("pause")
        else:
            self.key("Escape")
        with p.expect_download() as download:
            self.button("export")
        data = download.value.path().read_bytes()
        assert data[:5] == b"DUSK\x04"
        p.reload()
        p.wait_for_selector("body[data-screen=title]")
        self.observe()
        self.button("enter")
        assert self.sample()["observed"] == 15
        self.journal()
        assert p.locator(".animal-card small").all_text_contents() == notes
        self.button("wild-walk",2)
        assert self.sample()["observed"] == 15
        self.still("16-fox-visit")
        if self.mobile:
            self.button("pause")
        else:
            self.key("Escape")
        self.button("title")
        self.button("worlds")
        self.button("new",1)
        self.import_file(data)
        p.wait_for_selector("body[data-screen=play]")
        self.step()
        self.journal()
        assert p.locator(".animal-card small").all_text_contents() == notes
        self.button("wild-walk",3)
        self.still("17-owl-visit")
        if self.touch:
            self.touch.detach()
        return {"photos":self.shots,"observations":notes,"save":sha256(data).hexdigest()}

    def compact(self):
        p = self.page
        self.observe()
        p.set_viewport_size({"width":320,"height":568})
        p.evaluate(PAD.read_text())
        self.tap(9)
        self.tap(9)
        self.choose('[data-action="wildlife"]')
        self.check_cards()
        self.still("01-compact-journal")
        self.choose('[data-action="wild-walk"][data-value="1"]')
        for _ in range(120):
            if self.shown("trail-camera"):
                break
            self.send(axes=FORWARD)
        self.send()
        assert self.shown("trail-camera")
        self.tap(2)
        for w,h in [(320,568),(390,844),(768,1024),(844,390),(568,320)]:
            p.set_viewport_size({"width":w,"height":h})
            self.step()
            self.step()
            frame = p.locator("#framing").bounding_box()
            canvas = p.locator("#valley").bounding_box()
            assert max(abs(frame[k]-canvas[k]) for k in frame) < 1, (w,h,frame,canvas)
            self.accessible("#sighting")
            self.accessible("#save-shot")
            self.accessible("#leave-studio")
            self.still(f"02-{w}-{h}")
        self.tap(3)
        assert "Journal" in p.inner_text("#sighting")
        self.tap(1)
        self.check_cards()
        assert p.inner_text(".sightings") == "1 / 4"


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openvoxel-wildlife"
    parser.add_argument("--out", type=Path, default=default)
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser=playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url=f"http://127.0.0.1:{server.server_port}/?metrics"
            results={}
            for name, touch in [("desktop",False),("touch",True)]:
                path=out/name
                path.mkdir(exist_ok=True,parents=True)
                run=Observer(browser,url,path,touch,args.record)
                try:
                    results[name]=run.run()
                    results[name]["captures"]=run.finish("wildlife")
                except Exception:
                    run.still("failure")
                    print(run.errors,run.sample())
                    raise
            compact=out/"compact"
            compact.mkdir(exist_ok=True)
            extra=Observer(browser,url,compact,True,False)
            try:
                extra.compact()
                results["compact"]={"captures":extra.finish("wildlife")}
            except Exception:
                extra.still("failure")
                raise
            browser.close()
            (out/"journey.json").write_text(json.dumps(results,indent=2)+"\n")
        print("Two wildlife journals and compact controller controls passed.")
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
