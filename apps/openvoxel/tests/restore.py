"""Restore all three towers from camp, using only regular player controls."""

import argparse
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from first_lens import FirstLens
from play import APP, host


class Restoration(FirstLens):
    def observe(self):
        self.page.evaluate("""() => {
            document.addEventListener("duskvale-frame", event => {
                window.valley = event.detail;
            }, true);
        }""")

    def sample(self):
        return self.page.evaluate("window.valley")

    def step(self, duration=48):
        super().step(duration)
        state = self.sample()
        if state:
            self.ticks += 1
            if state["swimming"]:
                self.wet += 1
                if self.wet == 3:
                    self.still("05-swimming")
            if self.ticks % 5 == 0:
                self.positions.append([round(v, 3) for v in state["position"]])

    def gather(self, kind):
        old = self.sample()
        self.track()
        self.step(150)
        self.step(150)
        if self.shown("approach"):
            self.hold_until_hidden("approach", "w", limit=260)
        assert self.shown("take"), self.sample()
        assert self.sample()["target"] == kind, self.sample()
        self.hold_until_hidden("take", "q")
        self.step(160)
        state = self.sample()
        assert state["items"][kind] == old["items"][kind]+1, state
        assert state["mined"] == old["mined"]+1, state
        assert not self.shown("guidance")

    def restore(self, n):
        for kind in (10, 6):
            while self.sample()["items"][kind] < 2:
                self.gather(kind)
        self.track()
        assert self.page.inner_text("#book[open] #tabs .active") == "Workshop"
        self.button("make", 0)
        self.button("close")
        state = self.sample()
        assert state["items"][21] == 1 and state["items"][6] == state["items"][10] == 0
        if n == 1:
            self.still("03-lens")
        self.track()
        self.step(155)
        if n == 1:
            self.still("04-route")
        if self.shown("approach"):
            self.hold_until_hidden("approach", "w", limit=330)
        self.step(160)
        before = self.sample()
        site = before["near"]
        assert site >= 0 and not before["signals"] & (1 << site), before
        assert before["target"] == 18, before
        assert self.page.locator('#interact [data-action="relight"]').is_visible()
        self.still(f"{n+5:02d}-cradle")
        if self.mobile:
            self.button("relight")
        else:
            self.key("e")
        self.step(190)
        self.step(190)
        state = self.sample()
        assert state["signals"] == (before["signals"] | (1 << site))
        assert state["items"][21] == 0 and state["target"] == 19, state
        self.sites.append(site)
        self.still(f"{n+5:02d}-lit")

    def northern_lights(self):
        self.button("map")
        assert "aurora" in self.page.inner_text("#book")
        self.button("travel", 0)
        for _ in range(4):
            hour = self.sample()["hour"]
            if hour >= 19 or hour < 5:
                break
            self.button("map")
            self.button("rest")
        else:
            raise AssertionError("Could not reach nightfall")

        self.button("pause")
        self.button("settings")
        self.page.locator("#quality").select_option("2")
        self.button("close")
        self.button("close")
        if self.touch:
            self.contact("touchStart", 170, 400)
            self.contact("touchMove", 170, 320)
            self.contact("touchEnd")
            self.step()
        else:
            self.hold("ArrowUp", 1)
        state = self.sample()
        assert abs(state["yaw"]) < .01 and .08 < state["pitch"] < .4, state
        assert state["signals"] == 7
        self.still("12-aurora")
        if self.touch:
            self.page.set_viewport_size({"width": 844, "height": 390})
            self.step(140)
            self.still("13-valley")
        return {"hour": hour, "direction": [state["yaw"], state["pitch"]]}

    def run(self):
        self.ticks = self.wet = 0
        self.positions, self.sites = [], []
        self.touch = self.page.context.new_cdp_session(self.page) if self.mobile else None
        self.observe()
        self.button("enter")
        self.still("01-camp")
        assert self.sample()["seed"] == 7031 and self.sample()["signals"] == 0
        self.button("bag")
        self.button("craft")
        assert self.page.locator('[data-action="make"][data-value="0"]').is_disabled()
        self.still("02-need-materials")
        self.button("close")
        for n in range(1,4):
            self.restore(n)
            if n in (1, 3):
                self.button("bag")
                self.button("plans")
                assert self.page.locator(".pattern:disabled").count() == (1 if n == 1 else 0)
                assert self.page.locator('[data-action="design"][data-value="3"]').is_enabled()
                self.still(f"{n+5:02d}-plans")
                self.button("close")
        state = self.sample()
        assert state["mined"] == 11 and state["signals"] == 7, state
        assert not state["flying"] and self.wet > 0 and sorted(self.sites) == [0,1,2]
        self.button("map")
        self.still("09-all-stops")
        self.button("travel", 0)
        self.step(100)
        assert self.sample()["near"] == -1 and self.sample()["grounded"]
        self.still("10-camp-return")
        self.button("pause")
        self.page.reload()
        self.page.wait_for_selector("body[data-screen=title]")
        self.observe()
        self.button("enter")
        assert self.sample()["signals"] == 7
        arrivals = []
        for visit in self.sites + self.sites[:1]:
            self.button("map")
            self.button("travel", visit+1)
            self.step(130)
            state = self.sample()
            assert state["near"] == visit and state["grounded"]
            assert not state["swimming"] and not state["flying"]
            arrivals.append(state["position"])
        assert arrivals[0] == arrivals[3]
        self.still("11-return-after-reload")
        lights = self.northern_lights()
        if self.touch:
            self.touch.detach()
        return {
            "seed": 7031, "towers": self.sites, "mined": state["mined"],
            "lit_mask": state["signals"], "arrivals": arrivals, "aurora": lights,
            "swimming_samples": self.wet, "every_fifth_sample": self.positions
        }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1]/"checkpoints"/"openvoxel-restore")
    parser.add_argument("--record", action="store_true")
    parser.add_argument("--desktop", action="store_true")
    args = parser.parse_args()
    if not (APP/"dist"/"duskvale.wasm").is_file():
        raise SystemExit("Run make build first.")
    folder = args.out.resolve()/("desktop" if args.desktop else "touch")
    folder.mkdir(exist_ok=True, parents=True)
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/?metrics"
            run = Restoration(browser, url, folder, not args.desktop, args.record, reduced=False)
            try:
                report = run.run()
                report["frames"] = run.finish("restoration")
                (folder/"journey.json").write_text(json.dumps(report, indent=2)+"\n")
            except Exception:
                run.still("failure")
                print(run.sample())
                raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("All three towers restored and safely revisited.")


if __name__ == "__main__":
    main()
