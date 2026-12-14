"""Use one deliberate press per trail in the standalone game, fully offline."""

import argparse
from hashlib import sha256
import json
from math import dist, hypot
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

from playwright.sync_api import sync_playwright

from controller import FORWARD, PAD, Ranger
from pins import Cartographer
from play import APP

sys.path.insert(0, str(APP.parents[1] / "scripts" / "games"))
from check import Offline
from package import GAMES, standalone
sys.path.pop(0)


class Hiker(Ranger):
    def setup(self, controller):
        p = self.page
        self.pad = controller
        self.log = []
        self.observe()
        if self.mobile:
            p.set_viewport_size({"width": 320, "height": 568})
            self.touch = p.context.new_cdp_session(p)
        if controller:
            p.evaluate(PAD.read_text())
        self.button("settings")
        for field in ("tapGather", "contrast"):
            control = p.locator("#" + field)
            control.tap() if self.mobile else control.click()
        self.button("close")
        self.tap(9) if self.pad else self.button("enter")
        self.step(120)
        assert p.evaluate("document.body.matches('.contrast.tap-gather')")
        assert not self.shown("stride")

    def route(self):
        self.tap(2) if self.pad else self.track()
        self.step(140)
        if self.shown("stride"):
            self.check_meter()
            assert self.shown("approach")

    def check_meter(self):
        p = self.page
        state = self.sample()
        assert state["trailLength"] > state["trailStep"]
        done = int(p.get_attribute("#trail-progress", "aria-valuenow"))
        total = int(p.get_attribute("#trail-progress", "aria-valuemax"))
        assert done == max(0, state["trailStep"]-1)
        assert total-done == state["trailLength"]-state["trailStep"]
        if self.mobile:
            self.accessible("#stride")
            assert p.evaluate("""() => {
                const r = document.getElementById("guidance").getBoundingClientRect();
                return ["stick","touch-buttons"].every(id => {
                    const v = document.getElementById(id).getBoundingClientRect();
                    return v.bottom<=r.top || r.bottom<=v.top || v.right<=r.left || r.right<=v.left;
                });
            }"""), "The trail card overlaps a movement control"
            if self.shown("approach"):
                self.accessible("#approach")
        else:
            assert ("L3" if self.pad else "Y") in p.inner_text("#guide-key")

    def accessible(self, selector):
        assert self.page.locator(selector).evaluate("""el => {
            const r = el.getBoundingClientRect();
            return r.height>=43 && r.width>=44 && r.x>=0 && r.right<=innerWidth &&
                r.y>=0 && r.bottom<=innerHeight &&
                el.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2));
        }"""), selector

    def press_walk(self):
        self.check_meter()
        if self.pad:
            self.tap(10)
        elif self.mobile:
            self.button("stride")
        else:
            self.key("y")

    def finish_walk(self, label, *, water=False):
        state = self.sample()
        length = state["trailLength"]
        steps = []
        wet = False
        for _ in range(360):
            if state["atTrailEnd"]:
                break
            assert state["walk"] == 1 and state["trailLength"] == length, state
            if not steps or steps[-1] != state["trailStep"]:
                self.check_meter()
                steps.append(state["trailStep"])
            if water and state["swimming"] and not wet:
                wet = True
                self.still("08-swimming")
            self.step(135)
            state = self.sample()
        assert state["walk"] == 0 and state["atTrailEnd"], state
        assert state["trailStep"] == length and not self.shown("stride")
        assert sorted(set(steps)) == steps
        assert not water or wet
        self.log.append({"goal": label, "length": length, "steps": steps})

    def gather_one(self, index, material):
        self.route()
        if index == 0:
            self.still("01-directions")
        if self.shown("stride"):
            self.press_walk()
        self.finish_walk("Amber" if not index else "Sand")
        self.step(160)
        assert self.shown("take")
        assert self.sample()["target"] == material and self.sample()["mined"] == index
        if index == 0:
            self.still("02-choose-gather")
        if self.pad:
            self.tap(7)
        elif self.mobile:
            self.page.locator("#take").tap()
        else:
            self.key("q")
        for _ in range(9):
            self.step(135)
        assert self.sample()["mined"] == index + 1 and not self.shown("guidance")

    def stopped(self):
        for _ in range(6):
            self.step(145)
        state = self.sample()
        assert state["walk"] == 0 and dist(state["speed"], (0, 0, 0)) < .02, state
        self.step(160)
        assert dist(self.sample()["position"], state["position"]) < .01

    def cancel(self):
        p = self.page
        if self.pad:
            self.send(axes=FORWARD)
            self.send()
        elif self.mobile:
            self.look_away()
            assert not self.shown("guidance")
        else:
            self.key("p")
            assert not self.shown("guidance")
            self.key("p")
        self.stopped()
        if self.shown("guidance"):
            self.tap(2)
        self.route()
        self.press_walk()
        assert self.sample()["walk"] == 1
        if self.pad:
            self.send(disconnect=True)
            assert "Controller disconnected" in p.inner_text("#warning")
        elif self.mobile:
            self.button("pause")
        else:
            # A trusted blur is possible even when the headless shell keeps
            # every top-level document focused.
            p.evaluate("""() => {
                const sink = document.createElement("iframe");
                document.body.appendChild(sink);
                sink.contentWindow.focus();
                sink.remove();
            }""")
            assert p.evaluate("window.trustedBlur === true")
        assert p.inner_text("#book[open] #heading") == "Paused"
        self.button("close")
        assert not self.shown("guidance")
        self.stopped()

    def tower(self):
        p = self.page
        for index, material in enumerate([10, 6, 6]):
            self.gather_one(index, material)
        self.tap(2) if self.pad else self.track()
        self.button("make", 0)
        self.button("close")
        self.route()
        self.press_walk()
        for _ in range(6):
            self.step(145)
        assert self.sample()["walk"] == 1
        self.still("03-west-arch")
        self.press_walk()
        self.stopped()
        self.still("04-paused-walk")
        self.press_walk()
        self.cancel()
        if self.mobile:
            p.set_viewport_size({"width": 568, "height": 320})
        self.route()
        self.press_walk()
        self.step(145)
        self.still("05-resumed")
        if self.mobile:
            p.set_viewport_size({"width": 320, "height": 568})
        self.finish_walk("The West Arch")
        self.stopped()
        state = self.sample()
        assert state["near"] >= 0 and state["signals"] == 0
        assert state["items"][21] == 1 and state["mined"] == 3
        self.still("06-light-prompt")
        self.tap(2) if self.pad else self.track()
        assert self.sample()["signals"] == 1 << state["near"]
        self.still("07-lit")

    def water(self):
        p = self.page
        self.button("map") if self.mobile else self.key("m")
        self.button("travel", 0)
        self.step(140)
        self.button("map") if self.mobile else self.key("m")
        Cartographer.pick(self, 72, 85)
        Cartographer.name(self, "Reed cove")
        self.button("pin-walk")
        self.press_walk()
        self.finish_walk("Reed cove", water=True)
        x, _, z = self.sample()["position"]
        assert hypot(x-72.5, z-85.5) < .25
        self.step(160)
        assert "Arrived" in p.inner_text("#toast")
        assert p.inner_text("#pin-distance") == "Here"
        assert p.evaluate("""() => {
            const r = document.getElementById("toast").getBoundingClientRect();
            const v = document.getElementById("tracker").getBoundingClientRect();
            return v.bottom<=r.top || r.bottom<=v.top || v.right<=r.left || r.right<=v.left;
        }"""), "The arrival message overlaps the tracker"
        self.still("09-cove")
        self.button("map") if self.mobile else self.key("m")
        self.button("wildlife")
        self.button("wild-walk", 2)
        self.step(140)
        if self.shown("stride"):
            self.press_walk()
        self.finish_walk("Wildlife lookout")
        assert self.shown("trail-camera")
        assert self.sample()["observed"] == 0
        self.still("10-frame-prompt")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--standalone", type=Path, help="Test an existing Duskvale.html")
    parser.add_argument("--record", action="store_true")
    parser.add_argument("--out", type=Path, default=APP.parents[1]/"checkpoints"/"openvoxel-walk")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    data = args.standalone.read_bytes() if args.standalone else standalone("Duskvale", *GAMES["Duskvale"])
    with TemporaryDirectory(dir=out) as stage, sync_playwright() as playwright:
        document = Path(stage)/"Duskvale.html"
        document.write_bytes(data)
        chromium = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
        browser = Offline(chromium)
        report = {"build": sha256(data).hexdigest(), "runs": {}}
        try:
            for device in ("touch", "desktop", "controller"):
                shots = out/device
                shots.mkdir(exist_ok=True)
                game = Hiker(browser, document.as_uri()+"?metrics", shots, device=="touch", args.record)
                game.page.set_default_timeout(8000)
                try:
                    game.setup(device == "controller")
                    game.tower()
                    if device != "controller":
                        game.water()
                    frames = game.finish("play")
                except Exception:
                    if not game.page.is_closed():
                        game.page.screenshot(path=shots/"failure.png")
                    print(game.errors)
                    raise
                report["runs"][device] = {"trails": game.log, "frames": frames}
            assert not browser.unexpected, browser.unexpected
            report["unexpected_requests"] = browser.unexpected
            (out/"journey.json").write_text(json.dumps(report, indent=2)+"\n")
            print("Offline walking, pausing, deliberate actions and cancellations passed.")
        finally:
            chromium.close()


if __name__ == "__main__":
    main()
