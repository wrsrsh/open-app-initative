"""Inspect and edit an airborne piece without covering it on a small phone."""

import argparse
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, host
from scenarios import Scenarios


class Phone(Scenarios):
    def unobstructed(self):
        panel = self.page.locator("#inspector")
        bounds = panel.bounding_box()
        width, height = self.page.viewport_size.values()
        assert 0 < bounds["x"] and 0 < bounds["y"] < height
        assert bounds["x"] + bounds["width"] < width
        assert bounds["y"] + bounds["height"] < height
        assert panel.evaluate("p => p.scrollWidth <= p.clientWidth + 1")
        state = self.mark()
        p = state["selection"]
        view = state["view"]
        delta = [v - eye for v, eye in zip([p["x"], p["h"]/2, p["z"]], view["eye"])]
        def project(axis):
            return sum(v * d for v, d in zip(view[axis], delta))
        x = (1 + project("across") * view["lens"][0] / project("ahead")) * width / 2
        y = (1 - project("above") * view["lens"][1] / project("ahead")) * height / 2
        if width > height:
            assert 60 < x < bounds["x"]-60 and 108 < y < height-85, (x,y,bounds)
        else:
            assert 75 < x < width-40 and 99 < y < bounds["y"]-55, (x, y, bounds)
        assert self.page.evaluate("([x,y])=>document.elementFromPoint(x,y).id==='sky'", [x,y])
        return {"position": [x,y], "size": [width,height], "panel": bounds}

    def run(self):
        self.new_yard("Pocket park")
        self.act("kit", 12)
        self.point(0, 0, height=3)
        self.act("tool", "select")
        self.point(0, 0, height=3)
        original = self.mark()
        assert original["selection"]["kind"] == 12
        self.still("01-overview")
        self.act("props")
        self.evidence["portrait"] = self.unobstructed()
        self.still("02-properties")
        self.point(0, 0, height=3)
        assert self.mark()["selection"] == original["selection"]
        self.act("rotate")
        self.act("dimension", "d+")
        self.act("dimension", "h+")
        self.act("paint", 3)
        self.click("#ribbon")
        item = self.mark()["selection"]
        assert [item[k] for k in ("w","d","h","turn","ink","ribbon")] == [2,7,7,1,3,False]
        self.evidence["edited"] = self.unobstructed()
        self.still("03-edited")
        self.act("props")
        assert self.mark()["view"] == original["view"]
        self.still("04-original-view")
        self.act("props")
        for label, width, height in [("05-small",320,568), ("06-tall",430,932)]:
            self.page.set_viewport_size({"width": width, "height": height})
            self.step()
            self.evidence[label] = self.unobstructed()
            self.still(label)
        self.page.set_viewport_size({"width": 844, "height": 390})
        self.step()
        self.evidence["landscape"] = self.unobstructed()
        self.still("07-landscape")
        self.page.set_viewport_size({"width": 390, "height": 844})
        self.step()
        self.unobstructed()
        self.act("props")
        assert self.mark()["view"] == original["view"]
        assert self.mark()["selection"] == item


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openplay-inspector"
    parser.add_argument("--out", type=Path, default=default)
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve() / "touch"
    out.mkdir(exist_ok=True, parents=True)
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/"
            run = Phone(browser, url, True, out, args.record)
            try:
                run.run()
                run.finish()
            except Exception:
                run.still("failure")
                print(run.mark())
                raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("All phone inspector layouts passed.")


if __name__ == "__main__":
    main()
