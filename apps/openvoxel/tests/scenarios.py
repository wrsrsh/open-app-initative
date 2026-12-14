"""Real browser checks for terrain, lighting, input, and portable saves."""

import argparse
from hashlib import sha256
import json
from math import dist
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, Walkthrough, host


class Scenarios(Walkthrough):
    def observe(self):
        self.page.evaluate("""() => {
            window.blurs = 0;
            addEventListener("blur", e => {window.blurs++; window.trustedBlur = e.isTrusted;});
            document.addEventListener("duskvale-frame", event => {
                window.valley = event.detail;
            }, true);
        }""")

    def sample(self):
        return self.page.evaluate("window.valley")

    def capture(self, label):
        self.still(label)
        state = self.sample()
        self.log.append({"name": label, "state": state})
        return state

    def create(self, slot, seed, name, free=False):
        self.button("worlds")
        self.button("new", slot)
        self.page.locator('[name="name"]').fill(name)
        self.page.locator('[name="seed"]').fill(str(seed))
        if free:
            self.page.locator('[name="mode"]').select_option("Free build")
        self.page.locator('button[type="submit"]').click()
        self.step()
        self.step(100)
        state = self.sample()
        assert state["seed"] == seed, state
        assert state["grounded"] and not state["swimming"]
        assert dist(state["position"], [72.5,19.6,112.5]) < 0.01
        return state

    def title(self):
        self.key("Escape")
        self.button("title")

    def until(self, check, limit=65, duration=100):
        for _ in range(limit):
            self.step(duration)
            state = self.sample()
            if check(state):
                return state
        raise AssertionError(state)

    def press_for(self, key, duration):
        self.page.keyboard.down(key)
        self.step(duration)
        self.page.keyboard.up(key)
        self.step()

    def map_digest(self):
        # Same viewport, yaw, camera, icons, and marker. Include every terrain pixel.
        url = self.page.eval_on_selector("#map", "c => c.toDataURL()")
        return sha256(url.encode()).hexdigest()

    def survey(self):
        hashes = []
        for i, (seed, title) in enumerate([
            (7031, "Briarwater"), (7031, "Twin shore"), (42, "Frost lake")
        ]):
            self.create(i, seed, title)
            self.capture(f"0{2*i+1}-camp-{seed}")
            self.key("m")
            hashes.append(self.map_digest())
            self.capture(f"0{2*i+2}-map-{seed}")
            self.button("close")
            if i < 2:
                self.title()
        assert hashes[0] == hashes[1] and hashes[0] != hashes[2], hashes
        self.title()
        self.button("worlds")
        self.button("open", 0)
        self.hold("ArrowLeft", 2)
        state = self.capture("07-shoreline-arch")
        assert state["seed"] == 7031 and state["grounded"]
        return {"map_hashes": hashes, "seeds": [7031,7031,42]}

    def light(self):
        start = self.create(0, 7031, "Briarwater", free=True)
        for i, (hour, name) in enumerate([
            (16,"evening"), (22,"night"), (4,"predawn"), (10,"morning")
        ]):
            if i:
                self.key("m")
                self.button("rest")
                self.step(3000)
            state = self.capture(f"0{i+1}-{name}")
            assert int(state["hour"]) == hour and state["position"] == start["position"]
            assert state["yaw"] == start["yaw"] and state["pitch"] == start["pitch"]
        self.hold("ArrowUp", 6)
        assert self.capture("05-zenith")["pitch"] > 1.5
        self.hold("ArrowDown", 11)
        assert self.capture("06-underfoot")["pitch"] < -1.5
        self.key("f")
        self.hold("Space", 16)
        self.hold("ArrowUp", 3)
        self.key("p")
        state = self.capture("07-lake-from-above")
        assert state["position"][1] > 40 and state["flying"]
        self.hold("ArrowLeft", 2)
        self.capture("08-west-ridge")
        self.key("p")
        self.key("f")
        self.until(lambda s: s["grounded"])
        self.capture("09-landed")
        return {"seed": 7031, "view_hours": [16,22,4,10]}

    def shore(self):
        keys = self.page.keyboard
        self.button("settings")
        self.page.locator("#quality").select_option("2")
        self.button("close")
        self.button("enter")
        self.press_for("ArrowRight", 38)
        self.capture("01-jetty")
        keys.down("Shift")
        keys.down("w")
        self.until(lambda s: s["swimming"])
        self.capture("02-swimming")
        keys.down("x")
        for _ in range(12):
            self.step(100)
        keys.up("w")
        keys.up("Shift")
        self.until(lambda s: s["underwater"] and s["grounded"])
        # Back away from the sand step so the whole lantern is visible.
        self.hold("s", 4)
        self.press_for("ArrowDown", 48)
        floor = self.capture("03-lakebed")
        assert floor["target"] in range(1,16) and floor["swimming"], floor
        self.key("6")
        self.key("v")
        built = self.capture("04-underwater-lantern")
        assert built["target"] == 9 and built["items"][9] == floor["items"][9]-1, built
        assert built["built"] == 1 and built["focus"][1] < 12
        self.hold("q", 2)
        removed = self.capture("05-recovered-lantern")
        assert removed["focus"] == floor["focus"] and removed["mined"] == 1
        assert removed["items"] == floor["items"] and removed["underwater"]
        assert removed["changed"] == built["focus"] and removed["cellAfterEdit"] == 20
        keys.up("x")
        keys.down("Space")
        keys.down("Shift")
        keys.down("w")
        self.press_for("ArrowUp", 48)
        self.until(lambda s: not s["underwater"] and s["position"][1] > 13)
        self.capture("06-resurfaced")
        self.until(lambda s: s["grounded"] and not s["swimming"] and s["position"][1] > 13)
        for key in ["Space","Shift","w"]:
            keys.up(key)
        self.step(150)
        landed = self.capture("07-island")
        assert landed["position"][2] < 83 and landed["grounded"] and not landed["underwater"]
        return {"seed": 7031, "edited_cell": built["focus"], "before_and_after": floor["focus"]}

    def focus(self):
        p = self.page
        self.button("enter")
        self.hold("ArrowDown", 2)
        self.key("v")
        assert self.sample()["items"][7] == 15
        self.capture("01-keyboard-placement")
        self.hold("q", 2)
        assert self.sample()["items"][7] == 16
        self.capture("02-keyboard-gather")
        self.key("b")
        self.button("slot", 6)
        self.button("equip", 10)
        self.capture("03-swapped-slot")
        self.button("close")
        self.key("1")
        self.key("r")
        self.step(150)
        p.keyboard.down("w")
        for _ in range(2):
            self.step(180)
        before = self.capture("04-key-held")
        assert before["speed"][2] < -4, before
        other = p.context.browser.new_page()
        other.bring_to_front()
        p.bring_to_front()
        other.close()
        cause = "focus moved to a second tab"
        if p.evaluate("window.blurs") == 0:
            # The headless shell can keep every tab focused. Transfer real
            # focus to a temporary blank child document in that case.
            p.evaluate("""() => {
                const sink = document.createElement("iframe");
                document.body.appendChild(sink);
                sink.contentWindow.focus();
                sink.remove();
            }""")
            cause = "focus moved to a blank child document"
        assert p.evaluate("window.trustedBlur === true")
        self.step(100)
        assert p.inner_text("#book[open] #heading") == "Paused"
        paused = self.capture("05-paused")
        self.step(3000)
        assert self.sample()["position"] == paused["position"]
        assert self.sample()["hour"] == paused["hour"]
        self.button("close")
        for _ in range(5):
            self.step(180)
        after = self.capture("06-key-still-held")
        assert dist(before["position"], after["position"]) < 0.55, [before,after]
        assert dist(after["speed"], [0,0,0]) < 0.02
        p.keyboard.up("w")
        self.hold("w", 3)
        resumed = self.capture("07-new-keypress")
        assert dist(after["position"], resumed["position"]) > 2
        return {"seed": 7031, "focus_test": cause, "blur_events": p.evaluate("window.blurs")}

    def import_file(self, data):
        with self.page.expect_file_chooser() as chooser:
            self.button("import")
        chooser.value.set_files({
            "name": "Two shores.dusk", "mimeType": "application/octet-stream", "buffer": data
        })
        self.step(150)

    def storage(self):
        p = self.page
        self.button("enter")
        self.key("r")
        self.hold("ArrowDown", 2)
        self.key("v")
        home = self.capture("01-plank-at-camp")
        assert home["target"] == 7 and home["items"][7] == 15, home
        self.key("r")
        p.keyboard.down("Shift")
        p.keyboard.down("w")
        self.until(lambda s: s["swimming"], duration=180)
        self.capture("02-across-lake")
        p.keyboard.down("Space")
        self.until(lambda s: s["position"][2] < 46, limit=100, duration=180)
        for key in ["w","Shift","Space"]:
            p.keyboard.up(key)
        self.until(lambda s: s["grounded"] and not s["swimming"])
        self.step(200)
        self.step(200)
        self.hold("ArrowDown", 2)
        self.key("6")
        self.key("v")
        far = self.capture("03-northern-lantern")
        assert far["target"] == 9 and far["items"][9] == 1 and far["built"] == 2, far
        separation = dist(home["focus"],far["focus"])
        assert separation > 60
        self.key("b")
        self.button("slot",6)
        self.button("equip",10)
        self.capture("04-inventory")
        self.button("close")
        self.step()
        before = self.sample()
        assert before["selected"] == 10
        self.key("Escape")
        with p.expect_download() as download:
            self.button("export")
        raw = download.value.path().read_bytes()
        assert raw[:5] == b"DUSK\x02"
        p.reload()
        p.wait_for_selector("body[data-screen=title]")
        self.observe()
        self.button("enter")

        def verify(state):
            for field in ("focus","target","items","belt","selected","built","seed"):
                assert state[field] == before[field], (field,state,before)
            assert dist(state["position"],before["position"]) < 0.01

        verify(self.capture("05-far-edit-reloaded"))
        self.title()
        self.button("worlds")
        self.button("new", 1)
        damaged = bytearray(raw)
        damaged[len(damaged)//2] ^= 0x40
        self.import_file(bytes(damaged))
        p.wait_for_selector("#warning:not(:empty)")
        assert "unchanged" in p.inner_text("#warning")
        self.capture("06-corrupt-copy-rejected")
        self.button("close")
        self.button("open",0)
        original = self.capture("07-original-intact")
        verify(original)
        self.title()
        self.button("worlds")
        self.button("new",1)
        self.import_file(raw)
        p.wait_for_selector("body[data-screen=play]")
        self.step(150)
        verify(self.capture("08-clean-import"))
        assert p.inner_text("#location") == "Two shores"
        self.key("r")
        self.hold("ArrowDown", 2)
        returned = self.capture("09-both-edits-intact")
        assert returned["target"] == 7 and home["focus"] == returned["focus"]
        assert returned["items"] == far["items"]
        return {
            "seed": 7031, "edited_cells": [home["focus"],far["focus"]], "distance": separation,
            "original_sha256": sha256(raw).hexdigest(), "damaged_sha256": sha256(damaged).hexdigest()
        }


def main():
    names = ("survey", "light", "shore", "focus", "storage")
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1]/"checkpoints"/"openvoxel-scenarios")
    parser.add_argument("--record", action="store_true")
    parser.add_argument("--cases", nargs="+", choices=names, default=names)
    args = parser.parse_args()
    if not (APP/"dist"/"duskvale.wasm").is_file():
        raise SystemExit("Run make build first.")
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/?metrics"
            for name in args.cases:
                folder = args.out.resolve()/name
                folder.mkdir(exist_ok=True, parents=True)
                run = Scenarios(browser, url, folder, False, args.record)
                run.log = []
                run.observe()
                try:
                    results = getattr(run, name)()
                    results["observations"] = run.log
                    results["frames"] = run.finish(name)
                    (folder/"journey.json").write_text(json.dumps(results, indent=2)+"\n")
                    print(f"Passed {name}", flush=True)
                except Exception:
                    run.still("failure")
                    print(run.sample())
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
