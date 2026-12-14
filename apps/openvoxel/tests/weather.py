"""Build an arch, sleep through a shower and watch the snow reach the jetty."""

import argparse
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from planner import Builder
from play import APP, host


class Watch(Builder):
    def input(self, action, key):
        if self.mobile:
            self.button(action)
        else:
            self.key(key)

    def check_watches(self, enabled):
        assert self.page.locator(".watch").count() == 5
        assert self.page.locator(".watch:enabled").count() == (5 if enabled else 0)
        assert self.page.evaluate("() => book.scrollWidth <= book.clientWidth + 1")
        if enabled:
            assert self.page.evaluate("""()=>[...book.querySelectorAll('.watch')].every(row=>
                row.getBoundingClientRect().bottom <= book.getBoundingClientRect().bottom)""")

    def sky(self, name):
        self.step(2700)
        for _ in range(9):
            self.step(110)
        self.still(name)
        state = self.state()
        return {k:state[k] for k in ("day","hour","rain","clouds","snowline","shelter","position")}

    def watch_the_weather(self):
        self.watch()
        self.button("enter")
        if self.mobile:
            self.button("pause")
            self.button("weather")
        else:
            self.key("t")
        self.check_watches(False)
        self.still("01-outside")
        self.button("plans")
        self.button("design", 0)
        self.plan("confirm", "Enter")
        self.check("Built · haven")
        self.still("02-arch")
        self.plan("confirm", "Enter")
        self.travel()
        assert self.state()["shelter"] == 2
        if self.mobile:
            self.button("weather")
        else:
            self.key("t")
        self.check_watches(True)
        self.still("03-lantern")
        self.button("wake", 4)
        rain = self.sky("04-rain")
        assert rain["day"] == 1 and rain["rain"] == 1
        assert rain["snowline"] > rain["position"][1]
        if not self.mobile:
            self.key("p")
            self.hold("w", 6)
            self.still("05-jetty")
            self.key("p")
            self.travel()
        self.input("map", "m")
        self.button("weather")
        self.check_watches(True)
        self.still("06-forecast")
        self.button("wake", 4)
        snow = self.sky("07-snow")
        assert snow["day"] == 2 and snow["rain"] == 1
        assert snow["snowline"] < snow["position"][1]
        if not self.mobile:
            self.key("p")
            self.hold("w", 6)
            self.still("08-snowfall")
            self.key("p")
            self.travel()
        self.input("pause", "Escape")
        self.page.reload()
        self.page.wait_for_selector("body[data-screen=title]")
        self.watch()
        self.button("enter")
        after = self.state()
        for key in ("day","rain","snowline","shelter"):
            assert after[key] == snow[key], (key, after, snow)
        self.input("weather", "t")
        self.check_watches(True)
        self.still("09-restored")
        self.button("wake", 3)
        night = self.sky("10-starlight")
        assert night["rain"] == night["clouds"] == 0
        assert night["day"] == 2 and 22 <= night["hour"] < 22.2
        if self.mobile:
            for w,h in [(320,568),(568,320),(844,390),(768,1024)]:
                self.page.set_viewport_size({"width":w, "height":h})
                self.step()
                self.button("weather")
                self.check_watches(True)
                self.still(f"11-{w}")
                self.button("close")
        return {"rain":rain, "snow":snow, "night":night}


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openvoxel-weather"
    parser.add_argument("--out", type=Path, default=default)
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/?metrics"
            results = {}
            for name, touch in [("desktop", False), ("touch", True)]:
                path = out / name
                path.mkdir(exist_ok=True, parents=True)
                run = Watch(browser, url, path, touch, args.record)
                try:
                    results[name] = run.watch_the_weather()
                    results[name]["captures"] = run.finish("weather")
                except Exception:
                    run.still("failure")
                    print(run.errors,run.state())
                    raise
            browser.close()
            (out / "journey.json").write_text(json.dumps(results, indent=2)+"\n")
        print("Both shelter and forecast journeys passed.")
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
