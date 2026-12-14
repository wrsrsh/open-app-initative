"""Make and follow a lake pin on the shipped desktop and touch controls."""

import argparse
from hashlib import sha256
import json
from math import hypot
from pathlib import Path

from playwright.sync_api import sync_playwright

from first_lens import FirstLens
from scenarios import Scenarios
from play import APP, host


class Cartographer(Scenarios, FirstLens):
    def board(self):
        if self.mobile:
            self.button("pins")
        else:
            self.key("j")
        assert self.page.locator("#book[open] .pin-tools").is_visible()
        assert self.page.inner_text("#heading") == "Map pins"

    def name(self, text):
        self.page.locator('#pin-form input').fill(text)
        save = self.page.locator('#pin-form [type=submit]')
        if self.mobile:
            save.tap()
        else:
            save.click()
        self.step()
        assert self.page.inner_text(".pin-tools h3") == text
        assert self.page.evaluate("() => book.scrollWidth <= book.clientWidth+1")

    def pick(self, x, z, badge=False):
        self.page.locator("#map").scroll_into_view_if_needed()
        u, v = self.page.locator("#map").evaluate("""(c,[x,z])=>{
            const b=c.getBoundingClientRect();
            return [b.left+c.clientLeft+(x+.5)/144*c.clientWidth,
                    b.top+c.clientTop+(z+.5)/144*c.clientHeight];
        }""", [x,z-8 if badge else z])
        if self.mobile:
            self.page.touchscreen.tap(u,v)
        else:
            self.page.mouse.click(u,v)
        self.step()
        assert f"{x} E · {z} S" in self.page.inner_text(".pin-tools strong")

    def walk(self, x, z, label):
        assert self.shown("approach")
        p = self.page
        if self.mobile:
            box = p.locator("#approach").bounding_box()
            assert box
            self.contact("touchStart",box["x"]+box["width"]/2,box["y"]+box["height"]/2)
        else:
            p.keyboard.down("w")
        path = []
        try:
            for i in range(180):
                self.step(150)
                state = self.sample()
                if i % 4 == 0:
                    path.append([round(n,2) for n in state["position"]])
                if state["atTrailEnd"]:
                    break
            else:
                raise AssertionError(state)
            u,_,v = state["position"]
            assert hypot(u-x-.5,v-z-.5) < .25, state
            assert state["swimming"] == (z == 85)
            assert p.inner_text("#pin-distance") == "Here"
            assert "Arrived" in p.inner_text("#destination")
            self.still(label)
        finally:
            if self.mobile:
                self.contact("touchEnd")
            else:
                p.keyboard.up("w")
        self.step(80)
        assert not self.shown("guidance")
        return path

    def limits(self):
        p = self.page
        p.set_viewport_size({"width":320,"height":568})
        self.step()
        self.observe()
        self.button("enter")
        self.button("map")
        self.pick(70,35)
        self.name("High Bell roof")
        assert "No walking route" in p.inner_text(".pin-tools")
        assert p.locator('[data-action="pin-walk"]').is_disabled()
        def visible_card():
            assert p.evaluate("""() => {
            const r=book.getBoundingClientRect();
            return book.scrollTop===0 && document.querySelector(".pin-tools").getBoundingClientRect().bottom<=r.bottom;
            }"""),p.evaluate("() => [book.scrollTop,book.getBoundingClientRect().bottom,document.querySelector('.pin-tools').getBoundingClientRect().bottom]")
        visible_card()
        self.still("11-roof")
        self.pick(143,143)
        self.name("霜"*24)
        self.pick(0,0)
        self.name("Northwest")
        self.still("12-edges")
        for i,(x,z) in enumerate([(7,74),(30,77),(83,33),(55,22),(126,55)]):
            self.pick(x,z)
            self.name(f"Place {i+4}")
        assert p.locator(".pin-list button").count()==8
        self.pick(81,81)
        assert p.locator("#pin-form").count()==0
        assert "Remove a pin" in p.inner_text(".pin-tools")
        p.locator("#map").focus()
        self.key("ArrowRight")
        assert "82 E · 81 S" in p.inner_text(".pin-tools strong")
        self.still("13-limit")
        self.button("pin-select",7)
        visible_card()
        self.button("pin-select",1)
        self.button("pin-track")
        self.button("close")
        assert p.inner_text("#pin-title") == "霜"*24
        assert p.evaluate("()=>tracker.getBoundingClientRect().right < innerWidth/2")
        self.still("14-tracked")

    def run(self):
        p = self.page
        self.touch = p.context.new_cdp_session(p) if self.mobile else None
        self.observe()
        self.button("enter")
        if self.mobile:
            self.button("map")
        else:
            self.key("m")
        self.pick(72,85)
        self.still("01-preview")
        self.name("Fishing hole")
        self.still("02-place")
        self.button("pin-rename")
        self.name("Reed cove")
        self.button("pin-here")
        self.name("Base <camp> & hut")
        assert p.locator(".pin-tools camp").count() == 0
        self.button("pin-rename")
        self.name("Copper camp")
        self.pick(72,85,badge=True)
        assert p.inner_text(".pin-tools h3") == "Reed cove"
        self.still("03-places")
        self.button("pin-walk")
        assert p.inner_text("#pin-title") == "Reed cove"
        self.still("04-heading")
        start = self.sample()
        self.look_away()
        assert not self.shown("guidance")
        assert self.sample()["position"][::2] == start["position"][::2]
        self.board()
        self.button("pin-walk")
        out = self.walk(72,85,"05-swim")
        self.board()
        self.button("pin-select",1)
        self.button("pin-track")
        self.still("06-return")
        self.button("close")
        if self.mobile:
            self.button("pause")
        else:
            self.key("Escape")
        with p.expect_download() as download:
            self.button("export")
        backup = download.value.path().read_bytes()
        assert backup[:5] == b"DUSK\x03"
        p.reload()
        p.wait_for_selector("body[data-screen=title]")
        self.observe()
        self.button("enter")
        assert p.inner_text("#pin-title") == "Copper camp"
        self.still("07-reload")
        self.board()
        self.button("pin-walk")
        home = self.walk(72,112,"08-returned")
        self.board()
        self.button("pin-select",0)
        self.button("pin-remove")
        self.still("09-remove")
        self.button("pin-cancel")
        assert p.locator(".pin-list button").count() == 2
        self.button("pin-remove")
        self.button("pin-delete")
        assert p.locator(".pin-list button").count() == 1
        assert p.inner_text(".pin-tools h3") == "Copper camp"
        self.button("pin-hide")
        self.button("close")
        assert not self.shown("tracker")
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
        self.board()
        assert p.locator(".pin-list button").count() == 2
        assert p.inner_text(".pin-tools h3") == "Copper camp"
        self.button("pin-select",0)
        if self.mobile:
            p.set_viewport_size({"width":844,"height":390})
            self.step()
        self.still("10-import")
        if self.touch:
            self.touch.detach()
        return {"outward":out,"return":home,"sha256":sha256(backup).hexdigest()}


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openvoxel-pins"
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
                run=Cartographer(browser,url,path,touch,args.record)
                try:
                    results[name]=run.run()
                    results[name]["captures"]=run.finish("pins")
                except Exception:
                    run.still("failure")
                    print(run.errors,run.sample())
                    raise
            compact=out/"compact"
            compact.mkdir(exist_ok=True)
            extra=Cartographer(browser,url,compact,True,False)
            try:
                extra.limits()
                results["compact"]={"captures":extra.finish("pins")}
            except Exception:
                extra.still("failure")
                raise
            browser.close()
            (out/"journey.json").write_text(json.dumps(results,indent=2)+"\n")
        print("Both pin journeys passed.")
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
