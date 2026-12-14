"""Build and cross a wind hoop on a keyboard and with two touch contacts."""

import argparse
from hashlib import sha256
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, host
from school import School
from scenarios import Scenarios


class Wind(School, Scenarios):
    def run(self):
        if self.mobile:
            self.touch = self.page.context.new_cdp_session(self.page)
        self.new_yard("First wind")
        if self.mobile:
            self.act("browse")
            assert self.page.eval_on_selector("#palette", "p=>p.scrollLeft+p.clientWidth+2>=p.scrollWidth")
            self.act("kit", 12)
        else:
            self.key("j")
        self.still("01-choice")
        self.point(0, 0, height=3)
        hoop = self.mark()["selection"]
        assert [hoop[k] for k in ("kind","x","h","z","w","d","turn","ribbon")] == [12,0,6,0,6,2,0,True], hoop
        self.act("tool", "select")
        self.point(0, 0, height=3)
        assert self.mark()["selection"] == hoop
        self.still("02-placed")
        if self.mobile:
            self.act("props")
        self.act("rotate")
        self.act("dimension", "d+")
        self.act("paint", 4)
        turned = self.mark()["selection"]
        assert [turned[k] for k in ("w","d","turn","ink")] == [2,7,1,4]
        self.still("03-rotate")
        if self.mobile:
            self.act("props")
        for _ in range(3):
            self.act("undo")
        assert self.mark()["selection"] == hoop
        source = self.export()
        self.act("test")
        self.still("04-takeoff")
        self.walk()
        self.step(150)
        self.step(150)
        self.jump(True)
        gust = None
        for i in range(12):
            self.step(100)
            if i == 4:
                self.still("05-through")
            state = self.mark()
            if state["event"] == 13:
                gust = state
                break
        self.release()
        assert gust and gust["ribbons"] == 1 and gust["speed"][1] > 0, self.mark()
        assert "wings refilled" in self.page.inner_text("#toast")
        self.step(125)
        self.still("06-wind")
        for _ in range(21):
            self.step(120)
            if self.mark()["complete"]:
                break
        state = self.mark()
        assert state["complete"] and state["falls"] == 0 and state["ribbons"] == 1, state
        self.travel(10)
        self.still("07-finish")
        self.act("back-edit")
        self.act("home")
        self.page.reload()
        self.page.wait_for_selector("body[data-screen=lobby]")
        self.act("library")
        self.act("edit-world")
        assert self.mark()["count"] == 3
        assert self.export() == source
        self.still("08-reopened")
        self.evidence.update({
            "hoop": hoop,
            "input": "two touch contacts" if self.mobile else "W and Space",
            "gust": {k: gust[k] for k in ("position", "speed", "event", "ribbons")},
            "landing": {k: state[k] for k in ("position", "seconds", "complete", "falls")},
            "saved_sha256": sha256(source).hexdigest(),
        })
        if self.mobile:
            self.touch.detach()


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openplay-hoops"
    parser.add_argument("--out", type=Path, default=default)
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/"
            for name, mobile in [("desktop", False), ("touch", True)]:
                out = args.out.resolve() / name
                out.mkdir(exist_ok=True, parents=True)
                run = Wind(browser, url, mobile, out, args.record)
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
    print("Hoops work in both editor and flight.")


if __name__ == "__main__":
    main()
