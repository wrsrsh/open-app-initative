"""Fly a synthetic controller lesson, test neutral gating and optional tap glide."""

import argparse
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, Session, host

PAD = APP.parents[1] / "scripts" / "games" / "test-pad.js"
FORWARD = [0,-1,0,0]


class Pilot(Session):
    def sample(self, held=(), axes=(), steps=1, ms=120, disconnect=False):
        self.page.evaluate("v=>controllerSample(v)", {
            "held": list(held), "axes": list(axes), "disconnect": disconnect,
        })
        for _ in range(steps):
            self.step(ms)
        return self.mark()

    def tap(self, button):
        self.sample([button],ms=36)
        self.sample(ms=36)

    def paused(self):
        assert "breather" in self.page.inner_text("#dialog h2")
        assert self.page.locator("#dialog").is_visible()

    def exercise(self):
        p = self.page
        p.evaluate(PAD.read_text())
        self.evidence["controller"] = "Synthetic standard mapping in slot 1, not physical hardware"
        self.sample(axes=[.03,-.12,.04,.08])
        assert not p.evaluate("document.body.hasAttribute('data-pad')")
        self.tap(3)
        assert self.mark()["learning"]
        assert "left stick" in p.inner_text("#lesson-step")
        self.still("01-school")
        first = self.sample(axes=FORWARD,steps=15)
        assert first["ground"] == 1 and first["ribbons"] == 1, first
        self.sample([0],FORWARD)
        self.sample(axes=FORWARD,steps=14)
        assert self.mark()["flags"] == 1
        assert "Hold A" in p.inner_text("#lesson-step")
        self.still("02-flag")
        glide = self.sample([0],FORWARD,steps=6)
        assert glide["gliding"]
        self.still("03-glide")
        self.sample([0],FORWARD,steps=6)
        assert self.mark()["complete"] and self.mark()["falls"] == 0
        self.sample(steps=9)
        assert "Ready to race" in p.inner_text("#dialog h2")
        self.still("04-wings")
        # A new game can be started with Menu, without a pointer.
        self.tap(9)
        self.tap(9)
        assert self.mark()["mode"] == 1 and not self.mark()["learning"]
        assert "Left stick" in p.inner_text("#onboard")
        start = self.mark()
        self.sample(axes=[0,0,.8,.45], steps=2)
        assert start["view"]["ahead"] != self.mark()["view"]["ahead"]
        self.tap(2)
        self.sample(axes=FORWARD, steps=2)
        before = self.mark()
        assert before["position"] != start["position"] and before["seconds"] > 0
        self.sample([9],FORWARD)
        self.paused()
        self.sample([9],FORWARD,steps=3)
        self.paused()
        assert self.mark()["seconds"] == before["seconds"]
        self.sample()
        self.sample([9],FORWARD)
        assert p.locator("dialog[open]").count() == 0
        coast = self.sample(axes=FORWARD,steps=6)
        frozen = self.sample(axes=FORWARD,steps=3)
        assert frozen["position"] == coast["position"], (frozen,coast)
        self.sample()
        assert self.sample(axes=FORWARD)["position"] != frozen["position"]
        self.sample(disconnect=True)
        self.paused()
        self.still("05-disconnect")
        self.sample()
        self.tap(1)
        self.sample(axes=FORWARD)
        p.evaluate("window.dispatchEvent(new Event('blur'))")
        self.paused()
        p.evaluate("window.dispatchEvent(new Event('focus'))")
        self.sample(axes=FORWARD)
        self.paused()
        self.sample()
        self.tap(1)
        self.tap(3)
        assert self.mark()["falls"] == 1
        self.tap(9)
        self.paused()
        self.act("home")
        self.evidence["lesson"] = {"ribbons":glide["ribbons"], "flags":glide["flags"], "falls":0}
        self.evidence["neutral_after_resume"] = True
        self.evidence["paused_on_disconnect_and_blur"] = True

    def access(self):
        p = self.page
        self.act("settings")
        self.click("#tapGlide")
        self.click("#contrast")
        assert p.evaluate('document.body.classList.contains("contrast")')
        self.still("06-assists")
        self.act("close")
        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.step()
        assert p.evaluate('document.body.classList.contains("contrast")')
        self.still("07-gallery")
        self.act("play")
        assert "Tap" in p.inner_text("#onboard")
        p.keyboard.press("Space")
        for _ in range(6):
            self.step(120)
        assert self.mark()["gliding"], self.mark()
        self.still("08-tap-glide")
        self.key("Space")
        assert not self.mark()["gliding"]
        for _ in range(6):
            self.step(120)
        assert self.mark()["ground"] == 0
        p.keyboard.press("Space")
        for _ in range(6):
            self.step(120)
        assert self.mark()["gliding"]
        self.key("Escape")
        self.act("close")
        assert not self.mark()["gliding"]
        for _ in range(12):
            self.key("Tab")
            if p.evaluate('document.activeElement?.dataset.act === "pause"'):
                break
        assert p.evaluate('document.activeElement?.dataset.act === "pause"')
        self.key("Enter")
        self.paused()
        self.evidence["tap_release_and_resume"] = True


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1] / "checkpoints" / "openplay-pad")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            for name, mobile in [("desktop", False), ("touch", True)]:
                out = args.out.resolve() / name
                out.mkdir(exist_ok=True, parents=True)
                session = Pilot(browser, f"http://127.0.0.1:{server.server_port}/", mobile, out, args.record)
                try:
                    session.exercise()
                    session.access()
                    session.finish()
                except Exception:
                    session.still("failure")
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Both controller and access journeys passed.")


if __name__ == "__main__":
    main()
