"""Bring a sun lens and a haven to camp using standard browser pad samples."""

import argparse
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from first_lens import FirstLens
from scenarios import Scenarios
from play import APP, host

PAD = APP.parents[1] / "scripts" / "games" / "test-pad.js"
FORWARD = [0,-1,0,0]


class Ranger(Scenarios,FirstLens):
    def send(self,held=(),axes=(),steps=1,ms=125,disconnect=False):
        self.page.evaluate("v=>controllerSample(v)", {
            "held":list(held), "axes":list(axes), "disconnect":disconnect,
        })
        for _ in range(steps):
            self.step(ms)
        return self.sample()

    def tap(self,button):
        self.send([button],ms=36)
        self.send(ms=36)

    def choose(self,selector):
        for _ in range(48):
            if self.page.evaluate("s=>document.activeElement.matches(s)",selector):
                self.tap(0)
                return
            self.tap(13)
        raise AssertionError((selector,self.page.inner_text("#book")))

    def approach(self):
        self.tap(2)
        self.send(steps=2)
        for _ in range(80):
            if self.shown("take"):
                break
            assert self.shown("approach")
            self.send(axes=FORWARD)
        self.send()
        assert self.shown("take")
        return self.sample()

    def gather(self):
        p = self.page
        first = self.approach()
        assert first["target"] == 10
        self.still("03-amber")
        self.tap(7)
        self.tap(7)
        assert self.send(steps=12)["revision"] == first["revision"]
        self.tap(7)
        self.send(axes=[0,0,.82,.25])
        assert not self.shown("guidance")
        assert self.send(steps=10)["revision"] == first["revision"]
        self.approach()
        self.tap(7)
        self.tap(9)
        self.send(steps=3)
        self.tap(1)
        assert self.send(steps=10)["revision"] == first["revision"]
        self.approach()
        # Leave the trigger held far longer than a single block takes.
        end = self.send([7],steps=24)
        assert end["mined"] == 1 and end["items"][10] == 2,end
        self.send()
        for n in range(2):
            target = self.approach()
            assert target["target"] == 6
            if not n:
                self.still("04-sand")
                if self.mobile:
                    p.locator("#take").tap()
                else:
                    p.keyboard.press("q")
            else:
                self.tap(7)
            end = self.send(steps=12)
            assert end["mined"] == n+2 and end["items"][6] == n+1,end
        self.tap(2)
        assert p.inner_text("#tabs .active") == "Workshop"
        self.choose('button[data-action="make"][data-value="0"]')
        assert "Sun lenses · 1" in p.inner_text("#book")
        self.still("05-lens")
        self.tap(1)

    def build(self):
        p = self.page
        self.tap(15)
        self.choose('button[data-action="travel"][data-value="0"]')
        self.send()
        self.tap(12)
        assert p.inner_text("#tabs .active") == "Plans"
        self.choose('button[data-action="design"][data-value="0"]')
        self.tap(2)
        self.tap(11)
        self.tap(5)
        assert "Ready" in p.inner_text("#site-status")
        self.tap(0)
        assert "Built" in p.inner_text("#site-status")
        self.tap(3)
        assert "Ready" in p.inner_text("#site-status")
        self.tap(0)
        self.still("06-arch")
        self.tap(0)
        self.tap(15)
        self.choose('button[data-action="haven"]')
        self.send()
        assert self.sample()["shelter"] == 2
        self.tap(13)
        assert p.locator(".watch:enabled").count() == 5
        self.still("07-shelter")
        self.tap(1)

    def run(self):
        p = self.page
        self.observe()
        p.evaluate(PAD.read_text())
        self.button("settings")
        for id in ["tapGather","contrast"]:
            if self.mobile:
                p.locator("#"+id).tap()
            else:
                p.locator("#"+id).click()
        self.still("01-access")
        self.button("close")
        self.tap(9)
        assert p.locator("#focus-button").is_hidden()
        assert p.locator("#quest kbd").text_content()=="X"
        self.still("02-camp")
        first = self.sample()["selected"]
        self.tap(5)
        assert self.sample()["selected"] != first
        self.tap(4)
        assert self.sample()["selected"] == first
        self.tap(3)
        assert p.inner_text("#tabs .active") == "Satchel"
        self.tap(5)
        assert p.inner_text("#tabs .active") == "Workshop"
        self.tap(1)
        self.gather()
        self.build()
        self.tap(9)
        self.choose('button[data-action="camera"]')
        assert p.locator("#studio").is_visible()
        initial=p.get_attribute("#grid","aria-pressed")
        self.tap(2)
        assert p.get_attribute("#grid","aria-pressed")!=initial
        self.send(axes=[0,0,.84,-.52],steps=2)
        self.still("07-camera")
        self.tap(1)
        self.tap(1)
        self.send(axes=FORWARD)
        self.send([9],FORWARD)
        self.send([9],FORWARD,steps=4)
        assert p.inner_text("#heading") == "Paused"
        self.send()
        self.send([1],FORWARD)
        stopped = self.send(axes=FORWARD,steps=6)
        assert self.send(axes=FORWARD,steps=3)["position"] == stopped["position"]
        self.send()
        assert self.send(axes=FORWARD)["position"] != stopped["position"]
        self.send(disconnect=True)
        assert p.inner_text("#heading") == "Paused"
        assert p.locator("dialog[open]").count()==1
        assert "Controller disconnected" in p.inner_text("#warning")
        self.still("08-disconnect")
        p.reload()
        p.wait_for_selector("body[data-screen=title]")
        assert p.evaluate("document.body.matches('.contrast.tap-gather')")
        self.button("enter")
        self.still("09-return")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1] / "checkpoints" / "openvoxel-pad")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            results = {"controller":"Synthetic standard mapping in browser slot 1, not physical hardware"}
            for name, mobile in [("desktop",False),("touch",True)]:
                out = args.out.resolve() / name
                out.mkdir(exist_ok=True, parents=True)
                session = Ranger(browser, f"http://127.0.0.1:{server.server_port}/?metrics", out, mobile, args.record)
                try:
                    session.run()
                    results[name] = session.finish("controller")
                except Exception:
                    session.still("failure")
                    print(session.errors,session.sample())
                    raise
            browser.close()
            (args.out / "journey.json").write_text(json.dumps(results,indent=2)+"\n")
    finally:
        server.shutdown()
        server.server_close()
    print("Both controller expeditions passed.")


if __name__ == "__main__":
    main()
