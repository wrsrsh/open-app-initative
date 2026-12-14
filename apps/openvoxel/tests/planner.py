"""Build a Haven in Expedition, then construct a skylit room in Free build."""

import argparse
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, Walkthrough, host


class Builder(Walkthrough):
    def watch(self):
        self.page.evaluate("""() => {
            document.addEventListener('duskvale-frame', e => { window.valley = e.detail }, true);
        }""")

    def state(self):
        return self.page.evaluate("window.valley")

    def check(self, prefix):
        p = self.page
        assert not self.errors, self.errors
        status = p.inner_text("#site-status")
        assert status.startswith(prefix), (status, prefix, p.inner_text("#site-address"))
        assert p.locator("#construct").is_enabled() == prefix.startswith(("Ready", "Built"))
        assert p.evaluate("""() => [...document.querySelectorAll('#planner button')].every(el => {
            const box = el.getBoundingClientRect();
            return box.left >= 0 && box.top >= 0 && box.right <= innerWidth && box.bottom <= innerHeight;
        })""")

    def plan(self, command, key=None):
        if key and not self.mobile:
            return self.key(key)
        control = self.page.locator(f'[data-plan="{command}"]')
        assert control.is_enabled(), command
        if self.mobile:
            control.tap()
        else:
            control.click()
        self.step()

    def journal(self):
        if self.mobile:
            self.button("bag")
            self.button("plans")
        else:
            self.key("n")
        assert self.page.locator(".pattern").count() == 6
        assert self.page.evaluate("() => book.scrollWidth <= book.clientWidth + 1")

    def travel(self):
        if self.mobile:
            self.button("map")
        else:
            self.key("m")
        assert self.page.locator("[data-action=haven]").count() == 1
        assert "72 E · 108 S" in self.page.inner_text(".havens")
        self.button("haven")
        self.step(120)
        now = self.state()
        assert now["grounded"] and not now["swimming"]
        assert now["position"][::2] == [72.5, 108.5], now

    def arch(self):
        p = self.page
        self.watch()
        self.button("enter")
        before = self.state()
        assert before["seed"] == 7031
        self.journal()
        assert p.locator(".pattern:disabled").count() == 2
        self.still("01-patterns")
        self.button("design", 0)
        self.check("Ready")
        self.still("02-preview")
        self.plan("turn", "r")
        assert "72 E · 108 S" in p.inner_text("#site-address")
        self.plan("center")
        for _ in range(4):
            self.plan("down", "ArrowDown")
        self.check("Move the plan away")
        self.still("03-blocked")
        self.plan("center")
        self.check("Ready")
        self.plan("next", "e")
        self.plan("confirm", "Enter")
        self.check("Built · haven")
        self.still("04-orbit")
        self.plan("undo", "Backspace")
        self.check("Ready")
        self.plan("close", "Escape")
        assert p.locator(".pattern").count() == 6
        self.button("close")
        assert self.state()["items"] == before["items"]
        assert self.state()["built"] == before["built"]
        self.journal()
        self.button("design", 0)
        self.plan("confirm", "Enter")
        self.check("Built · haven")
        self.plan("confirm", "Enter")
        after = self.state()
        delta = {i: a - b for i, (a, b) in enumerate(zip(before["items"], after["items"])) if a != b}
        assert delta == {3: 2, 4: 4, 7: 1, 8: 2, 9: 1, 11: 3}, delta
        assert after["built"] == before["built"] + 13
        self.still("05-arch")
        self.journal()
        self.button("design", 0)
        self.check("Missing materials")
        self.still("05-stock")
        self.plan("close", "Escape")
        self.button("map")
        self.still("06-map")
        self.button("close")
        self.travel()
        self.still("07-arrival")
        if self.mobile:
            self.button("pause")
        else:
            self.key("Escape")
        p.reload()
        p.wait_for_selector("body[data-screen=title]")
        self.watch()
        self.button("enter")
        assert self.state()["items"] == after["items"]
        self.travel()
        return {"arch_cost": delta, "haven": self.state()["position"]}

    def observatory(self):
        p = self.page
        self.button("pause")
        self.button("title")
        self.button("worlds")
        self.button("new", 1)
        p.locator('input[name="name"]').fill("Lookout Point")
        p.locator('select[name="mode"]').select_option("Free build")
        p.locator('input[name="seed"]').fill("7031")
        p.locator("button[type=submit]").tap()
        self.step()
        self.button("track")
        assert p.locator(".pattern:enabled").count() == 6
        self.button("design", 3)
        self.check("Ready")
        self.plan("confirm")
        self.check("Built · haven")
        self.still("08-cabin")
        self.plan("undo")
        self.plan("close")
        self.button("design", 4)
        self.check("Ready")
        self.still("09-skylight")
        session = p.context.new_cdp_session(p)
        for kind, points in [
            ("touchStart", [(105, 390)]),
            ("touchMove", [(185, 338)]),
            ("touchMove", [(253, 274)]),
            ("touchEnd", []),
        ]:
            session.send("Input.dispatchTouchEvent", {
                "type": kind, "touchPoints": [{"x": x, "y": y} for x, y in points]
            })
            self.step()
        self.plan("confirm")
        self.check("Built · haven")
        self.still("10-roof")
        self.plan("confirm")
        now = self.state()
        assert now["built"] == 98
        self.button("map")
        assert p.locator("[data-action=haven]").count() == 1
        self.button("haven")
        self.still("11-gallery")
        self.button("track")
        self.button("design", 2)
        p.set_viewport_size({"width": 844, "height": 390})
        self.step()
        self.check("Ready")
        self.still("12-landscape")
        self.plan("close")
        p.set_viewport_size({"width": 320, "height": 568})
        self.step()
        assert p.evaluate("() => book.scrollWidth <= book.clientWidth + 1")
        self.button("design", 1)
        self.check("Ready")
        self.still("13-compact")
        return {"observatory": now["built"]}


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openvoxel-planner"
    parser.add_argument("--out", type=Path, default=default)
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(exist_ok=True, parents=True)
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/?metrics"
            results = {}
            for name, touch in [("desktop", False), ("touch", True)]:
                path = out / name
                path.mkdir(exist_ok=True)
                run = Builder(browser, url, path, touch, args.record)
                result = run.arch()
                if touch:
                    result.update(run.observatory())
                result["captures"] = run.finish("plans")
                results[name] = result
            browser.close()
            (out / "journey.json").write_text(json.dumps(results, indent=2) + "\n")
        print(f"Construction, undo, travel, reload and Free build passed in {out}.")
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
