"""Reach the first checkpoint with one control at a time in the portable game."""

import argparse
from hashlib import sha256
import json
from math import dist
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

from playwright.sync_api import sync_playwright

from controller import FORWARD, PAD, Pilot
from lab import Lab
from play import APP

sys.path.insert(0, str(APP.parents[1] / "scripts" / "games"))
from check import Offline
from package import GAMES, standalone
sys.path.pop(0)


class Hopper(Lab, Pilot):
    def setup(self, controller):
        self.pad = controller
        p = self.page
        if self.pad:
            p.evaluate(PAD.read_text())
            p.emulate_media(reduced_motion="no-preference")
        if self.mobile:
            self.touch = p.context.new_cdp_session(p)
            self.resize(320, 568)
        self.evidence["controls"] = ("standard controller samples" if self.pad else
                                    "one touch at a time" if self.mobile else "one key at a time")
        assert not self.mark()["edgeStops"]
        self.tap(9) if self.pad else self.act("play")
        self.controls()

    def resize(self, width, height):
        viewport = {"width": width, "height": height}
        self.page.set_viewport_size(viewport)
        self.evidence["viewport"] = viewport
        self.step()
        if self.mark()["mode"] == 1:
            self.controls()

    def forward(self):
        if self.pad:
            self.sample(axes=FORWARD, ms=64)
        else:
            self.hold()

    def let_go(self):
        if self.pad:
            self.sample(ms=64)
        else:
            self.release()
            self.step(64)

    def cue(self):
        p = self.page
        assert p.locator("#edge-cue").is_visible()
        assert not p.locator("#onboard").is_visible()
        assert p.evaluate("""() => {
            const r = document.getElementById("edge-cue").getBoundingClientRect();
            if (r.left<0 || r.right>innerWidth || r.top<0 || r.bottom>innerHeight) return false;
            return ["joystick","jump","route","lap","air","tide"].every(id => {
                const v = document.getElementById(id).getBoundingClientRect();
                return !v.width || v.bottom<=r.top || r.bottom<=v.top || v.right<=r.left || r.right<=v.left;
            });
        }"""), p.inner_text("#edge-cue")
        if p.locator("#try-stops").is_visible():
            assert p.locator("#try-stops").evaluate("""el=>{
                const r=el.getBoundingClientRect();
                return r.height>=44 && r.width>=44 &&
                    el.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2));
            }""")

    def miss(self, passed):
        p = self.page
        initial = self.mark()
        self.forward()
        for _ in range(36):
            self.step(123)
            if self.mark()["falls"] > initial["falls"]:
                break
        self.let_go()
        state = self.mark()
        assert state["recovery"] == 1 and state["flags"] == passed, state
        assert state["ground"] == state["safe"]
        assert state["speed"] == [0, 0, 0]
        notice = "Back at flag 1" if passed else "Back at the start"
        assert p.inner_text("#toast") == notice
        assert p.locator("#flash").is_visible() == self.pad
        label = "Return to flag 1" if passed else "Return to start"
        assert p.get_attribute('#race [data-act="reset"]', "aria-label") == label
        self.cue()
        self.still("08-back-at-flag" if passed else "01-back-at-start")
        self.step(2200)
        assert state["position"] == self.mark()["position"]
        assert self.mark()["recovery"] == 1
        self.evidence[notice] = {
            "position": state["position"], "safe": state["safe"], "hint": p.inner_text("#edge-step")
        }

    def enable(self):
        if self.pad:
            self.tap(10)
        elif self.mobile:
            self.act("try-stops")
        else:
            self.key("b")
        self.cue()
        assert self.page.inner_text("#edge-title") == "Edge stops on"
        assert self.mark()["edgeStops"]
        self.still("02-enabled")

    def wait_at_edge(self):
        old = self.mark()
        self.forward()
        for _ in range(22):
            self.step(120)
            if self.mark()["edgeYaw"] is not None:
                break
        state = self.mark()
        assert state["edgeYaw"] is not None, state
        assert state["ground"] == old["ground"] and state["recovery"] == 0
        for _ in range(6):
            self.step(120)
            assert self.mark()["position"] == state["position"]
            now = self.mark()["edgeYaw"]
            assert now is not None and abs(now-state["edgeYaw"]) < .0001, (now, state["edgeYaw"])
        assert "Then tap" in self.page.inner_text("#edge-step")
        if not self.evidence.get("held_seen"):
            self.still("03-release")
            self.evidence["held_seen"] = True
            if not self.mobile and not self.pad:
                self.key("Escape")
                self.paused()
                paused = self.mark()["seconds"]
                self.step(600)
                assert self.mark()["seconds"] == paused
                self.act("close")
                self.step(150)
                assert self.mark()["position"] == state["position"]
        self.let_go()
        self.cue()
        assert "hop" in self.page.inner_text("#edge-title")
        assert self.mark()["seconds"] > state["seconds"] + .7
        assert self.mark()["falls"] == old["falls"]

    def hop(self, goal):
        p = self.page
        before = self.mark()
        assert before["speed"] == [0, 0, 0]
        if self.pad:
            self.tap(0)
        elif self.mobile:
            p.locator("#jump").tap()
            self.step(36)
        else:
            self.key("Space")
        self.step(140)
        assert self.mark()["ground"] == -1 and self.mark()["edgeYaw"] is None
        assert p.locator("#edge-cue").is_hidden()
        if goal == 1:
            self.still("04-hop")
        for _ in range(24):
            self.step(120)
            if self.mark()["ground"] >= 0:
                break
        after = self.mark()
        assert after["ground"] == goal and after["falls"] == before["falls"], after
        assert dist(after["position"], before["position"]) > 3
        self.evidence.setdefault("hops", []).append({
            "from": before["ground"], "to": after["ground"],
            "start": before["position"], "end": after["position"], "time": after["seconds"],
        })
        if goal == 1:
            self.still("05-first-deck")
        if goal == 3:
            assert after["flags"] == 1 and after["safe"] == 3
            self.still("07-first-flag")

    def face_flag(self):
        if self.pad:
            self.tap(2)
        elif self.mobile:
            self.act("face")
        else:
            self.key("f")

    def journey(self, controller):
        p = self.page
        self.setup(controller)
        self.miss(0)
        self.enable()
        for goal in (1, 2, 3):
            if goal > 1:
                self.face_flag()
            self.wait_at_edge()
            if goal == 1:
                self.still("03-edge-stop")
            if goal == 2:
                if self.mobile:
                    self.resize(568, 320)
                    self.cue()
                self.still("06-aim")
                if self.mobile:
                    self.resize(320, 568)
            self.hop(goal)

        self.act("pause")
        self.act("settings")
        assert p.locator("#edgeStops").is_checked()
        self.click("#edgeStops")
        self.act("close")
        self.act("close")
        assert not self.mark()["edgeStops"]
        self.miss(1)
        self.act("reset")
        assert self.mark()["recovery"] == 0 and self.mark()["ground"] == 3
        assert p.locator("#edge-cue").is_hidden()
        self.act("pause")
        self.act("settings")
        for field in ("edgeStops", "tapGlide", "contrast"):
            self.click("#" + field)
        p.locator("#edgeStops").scroll_into_view_if_needed()
        self.still("09-preferences")

        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.step()
        assert self.mark()["edgeStops"] and p.evaluate("document.body.matches('.contrast')")
        if self.pad:
            p.evaluate(PAD.read_text())
            self.tap(9)
        else:
            self.act("play")
        self.controls()
        self.wait_at_edge()
        self.still("10-reloaded")
        # With Glide after a tap on, one jump press must reach the same deck.
        self.hop_after_reload()
        if self.mobile:
            self.side_miss(True)
            self.act("pause")
            self.act("settings")
            self.click("#tapGlide")
            self.act("close")
            self.act("close")
            self.side_miss(False)

    def side_miss(self, glide):
        # Aim away from the entire course. A hop never selects a destination.
        self.act("reset")
        self.controls()
        self.steer(1, 0, False)
        for _ in range(10):
            self.step(115)
            if self.mark()["edgeYaw"] is not None:
                break
        self.let_go()
        assert 1.56 < self.mark()["edgeYaw"] < 1.58
        before = self.mark()["falls"]
        self.page.locator("#jump").tap()
        for _ in range(30):
            self.step(120)
            if self.mark()["falls"] > before:
                break
        assert self.mark()["recovery"] == (3 if glide else 2)
        expected = "Aim for the landing" if glide else "Open your wings"
        assert self.page.inner_text("#edge-title") == expected
        self.cue()
        self.still("12-aim-hint" if glide else "13-wings-hint")

    def hop_after_reload(self):
        p = self.page
        if self.pad:
            self.tap(0)
        elif self.mobile:
            p.locator("#jump").tap()
        else:
            self.key("Space")
        glided = False
        for _ in range(22):
            self.step(100)
            state = self.mark()
            glided |= state["gliding"]
            if state["ground"] == 1:
                break
        assert state["ground"] == 1 and not state["falls"] and glided
        self.evidence["glide_after_reload"] = state["position"]
        self.still("11-glide-landing")
        # No intervening idle tick. The wings were still latched on the
        # previous frame, but the player deliberately tapped Jump again.
        if self.pad:
            self.tap(0)
        elif self.mobile:
            self.click("#jump")
        else:
            self.key("Space")
        state = self.mark()
        assert state["ground"] < 0 and state["speed"][1] > 0, state
        self.still("11-immediate-jump")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--standalone", type=Path, help="Test an existing Kiteyard.html")
    parser.add_argument("--out", type=Path, default=APP.parents[1]/"checkpoints"/"openplay-edges")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    data = args.standalone.read_bytes() if args.standalone else standalone("Kiteyard", *GAMES["Kiteyard"])
    with TemporaryDirectory(dir=out) as stage, sync_playwright() as playwright:
        document = Path(stage)/"Kiteyard.html"
        document.write_bytes(data)
        chromium = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
        browser = Offline(chromium)
        report = {"build": sha256(data).hexdigest(), "runs": {}}
        try:
            for device in ("touch", "desktop", "controller"):
                shots = out/device
                shots.mkdir(exist_ok=True)
                game = Hopper(browser, document.as_uri(), device=="touch", shots, args.record)
                game.page.set_default_timeout(8000)
                try:
                    game.journey(device=="controller")
                    game.finish()
                except Exception:
                    if not game.page.is_closed():
                        game.page.screenshot(path=shots/"failure.png")
                    print(game.faults)
                    raise
                report["runs"][device] = game.evidence
            assert not browser.unexpected, browser.unexpected
            report["unexpected_requests"] = browser.unexpected
            (out/"journey.json").write_text(json.dumps(report, indent=2)+"\n")
            print("One-control hops, first flags, recoveries and offline settings passed.")
        finally:
            chromium.close()


if __name__ == "__main__":
    main()
