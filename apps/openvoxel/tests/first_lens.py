"""Reach a first sun lens via the released keyboard and touch controls."""

import argparse
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, Walkthrough, host


class FirstLens(Walkthrough):
    """Touch actions include real holds. No internal player or inventory writes."""

    def run(self):
        self.touch = self.page.context.new_cdp_session(self.page) if self.mobile else None
        self.button("enter")
        self.still("01-camp")
        assert "Amber 1/2" in self.page.inner_text("#quest")
        self.track()
        self.look_away()
        assert not self.shown("guidance")
        for index, name in enumerate(["Amber", "Sand", "Sand"]):
            self.track()
            self.step(130)
            self.step(130)
            if self.shown("approach"):
                self.still(f"0{index+2}-path")
                self.hold_until_hidden("approach", "w")
                self.step(130)
            assert self.shown("take"), self.page.inner_text("#destination")
            assert name in self.page.inner_text("#inspect")
            self.still(f"0{index+2}-{name.lower()}")
            self.hold_until_hidden("take", "q")
            self.step(160)
            assert not self.shown("guidance")
        assert "Sun lens" in self.page.inner_text("#quest")
        self.track()
        assert self.page.inner_text("#book[open] #tabs .active") == "Workshop"
        assert self.page.locator('[data-action="make"][data-value="0"]').is_enabled()
        self.still("05-materials")
        self.button("make", 0)
        assert "Sun lenses · 1" in self.page.inner_text("#book")
        self.still("06-first-lens")
        self.button("close")
        self.track()
        self.step(140)
        assert "Towers 0/3" in self.page.inner_text("#quest")
        assert self.shown("approach")
        self.still("07-tower")
        if self.mobile:
            self.button("pause")
        else:
            self.key("Escape")
        self.page.reload()
        self.page.wait_for_selector("body[data-screen=title]")
        self.button("enter")
        assert "Towers 0/3" in self.page.inner_text("#quest")
        assert not self.shown("guidance")
        self.still("08-reloaded")
        if self.touch:
            self.touch.detach()

    def shown(self, name):
        return self.page.evaluate("id => !document.getElementById(id).hidden", name)

    def track(self):
        if self.mobile:
            self.button("track")
        else:
            self.key("g")

    def contact(self, action, x=None, y=None):
        points = [] if x is None else [{"x": x, "y": y, "id": 1}]
        self.touch.send("Input.dispatchTouchEvent", {"type": action, "touchPoints": points})

    def look_away(self):
        if self.mobile:
            self.contact("touchStart", 100, 320)
            self.contact("touchMove", 150, 315)
            self.contact("touchEnd")
            self.step()
        else:
            self.hold("ArrowRight", 1)

    def hold_until_hidden(self, name, key, limit=60):
        assert self.shown(name)
        if self.mobile:
            box = self.page.locator("#" + name).bounding_box()
            assert box
            self.contact("touchStart", box["x"] + box["width"]/2, box["y"] + box["height"]/2)
        else:
            self.page.keyboard.down(key)
        try:
            for _ in range(limit):
                self.step(135)
                if not self.shown(name):
                    return
            raise AssertionError(f"Could not finish {name} using the visible controls")
        finally:
            if self.mobile:
                self.contact("touchEnd")
            else:
                self.page.keyboard.up(key)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1]/"checkpoints"/"openvoxel-lens")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    if not (APP/"dist"/"duskvale.wasm").is_file():
        raise SystemExit("Run make build first.")
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            for name, mobile in [("touch", True), ("desktop", False)]:
                folder = args.out.resolve()/name
                folder.mkdir(exist_ok=True, parents=True)
                url = f"http://127.0.0.1:{server.server_port}/"
                run = FirstLens(browser, url, folder, mobile, args.record, reduced=not mobile)
                try:
                    run.run()
                    hashes = run.finish("first-lens")
                    (folder/"checksums.json").write_text(json.dumps(hashes, indent=2)+"\n")
                except Exception:
                    run.still("failure")
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Both first-lens journeys passed.")


if __name__ == "__main__":
    main()
