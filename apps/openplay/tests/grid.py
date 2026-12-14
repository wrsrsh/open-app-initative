"""Build and revise a playable bridge with the keyboard and a virtual gamepad."""

import argparse
from pathlib import Path

from playwright.sync_api import sync_playwright

from controller import PAD, Pilot
from play import APP, host


class Grid(Pilot):
    def start(self):
        self.act("create")
        self.page.locator('input[name="name"]').fill("Cloud Wharf")
        self.click("#new-form button[type=submit]")
        assert self.mark()["count"] == 2

    def preview(self, kind, x, z, blocked=False):
        hint = self.page.locator("#hint")
        text = hint.inner_text()
        assert kind in text and f"X {x} · Z {z}" in text, text
        assert hint.get_attribute("data-grid") == ("blocked" if blocked else "ready")
        assert hint.is_visible()
        assert self.page.evaluate("""()=>{
          const b=hint.getBoundingClientRect();
          return b.left>=0 && b.right<=innerWidth && b.bottom<tray.getBoundingClientRect().top;
        }""")

    def selected(self, kind, x, z, **checks):
        state = self.mark()
        pad = state["selection"]
        assert pad, state
        expected = {"kind":kind,"x":x,"z":z,**checks}
        assert all(pad[key] == value for key,value in expected.items()), (expected,pad)
        return pad

    def keyboard(self):
        self.start()
        self.key("4")
        self.preview("Flag",0,0)
        self.still("01-flag")
        self.key("]")
        self.key("r")
        self.key("e")
        self.key("Enter")
        self.selected(3,0,0,h=1,d=5,w=4,turn=1)
        self.still("02-resized")
        self.key("2")
        self.preview("Spring",0,0,True)
        revision = self.mark()["revision"]
        self.key("Enter")
        assert self.mark()["revision"] == revision
        self.preview("Spring",0,0,True)
        self.still("03-overlap")
        self.key("Shift+ArrowRight")
        self.key("ArrowRight")
        self.key("ArrowRight")
        self.preview("Spring",6,0)
        self.key("Enter")
        self.selected(1,6,0)
        self.key("PageUp")
        self.selected(3,0,0)
        self.key("PageDown")
        self.selected(1,6,0)
        self.key("Control+z")
        assert self.mark()["count"] == 3
        self.key("Control+y")
        self.selected(1,6,0)
        self.still("04-redo")
        self.key("Space")
        state = self.mark()
        assert state["mode"] == 1 and state["count"] == 4
        self.still("05-flight")

    def controller(self):
        self.start()
        p = self.page
        p.evaluate(PAD.read_text())
        self.sample()
        self.tap(0)
        self.preview("Deck",0,0)
        self.still("01-deck")
        self.tap(5)
        self.preview("Spring",0,0)
        self.tap(0)
        self.selected(1,0,0)
        self.tap(5)
        self.preview("Shuttle",0,0,True)
        self.tap(5)
        self.preview("Flag",0,0,True)
        self.still("02-collision")
        before = self.mark()["revision"]
        self.sample([0],steps=3)
        self.sample()
        assert self.mark()["revision"] == before
        self.sample(axes=[1,0,0,0],steps=7)
        self.sample()
        for _ in range(6):
            if "X 6 ·" in p.inner_text("#hint"):
                break
            self.tap(15)
        self.preview("Flag",6,0)
        self.tap(7)
        self.tap(2)
        self.tap(0)
        self.selected(3,6,0,h=1,turn=1)
        self.tap(10)
        self.selected(1,0,0)
        self.tap(11)
        self.selected(3,6,0)
        self.tap(15)
        self.selected(3,7,0)
        self.tap(8)
        self.selected(3,6,0)
        self.still("03-recovered")
        camera = self.mark()["view"]["ahead"]
        self.sample(axes=[0,0,.8,.75], steps=2)
        self.sample()
        assert self.mark()["view"]["ahead"] != camera
        self.still("04-orbit")
        self.tap(9)
        assert p.locator("dialog[open]").count() == 1
        self.tap(1)
        self.tap(3)
        assert self.mark()["mode"] == 1 and self.mark()["count"] == 4
        self.still("05-test")
        self.evidence["controller"] = "Synthetic standard mapping in slot 1"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1] / "checkpoints" / "openplay-grid")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            for name, mobile in [("keyboard", False), ("controller", True)]:
                out = args.out.resolve() / name
                out.mkdir(exist_ok=True, parents=True)
                session = Grid(browser, f"http://127.0.0.1:{server.server_port}/", mobile, out, args.record)
                try:
                    getattr(session,name)()
                    session.finish()
                except Exception:
                    session.still("failure")
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Grid placement, collision, precision edits and tests passed.")


if __name__ == "__main__":
    main()
