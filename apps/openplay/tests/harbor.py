"""Repair the Harbor routes, reload a draft and fly every crossing by touch."""

import argparse
from hashlib import sha256
from pathlib import Path

from playwright.sync_api import sync_playwright

from controller import PAD, Pilot
from lab import Lab
from play import APP, host
from repairs import storage
from routes import route_input


class Harbor(Lab):
    def launch(self, job, kit):
        p = self.page
        self.act("trial")
        self.controls()
        self.still(f"{job}-03-takeoff")
        state = self.mark()
        assert state["repair"]["id"] == job
        route = state["pads"]
        targets = sorted(
            [i for i, pad in enumerate(route) if pad["kind"] not in (7, 9, 10, 11)],
            key=lambda i: route[i]["z"],
        )
        used = 0
        lifts = []
        for frame in range(180):
            aim = targets[-1]
            if state["lift"]:
                lift = state["lift"]
                if not self.held and lift["rising"] and lift["level"] > .615:
                    # The cue is visible. Aim at the high deck and take off.
                    assert p.locator("#tide").get_attribute("data-launch") == "true"
                    lifts.append(round(lift["level"], 3))
                    self.still(f"{job}-05-gold-{len(lifts)}")
                    dx, dz, _ = route_input(state, aim, False)
                    self.steer(dx, dz, True)
                else:
                    # Move back to the middle while riding the deck.
                    self.steer(*route_input(state, state["ground"], False))
            else:
                self.steer(*route_input(state, aim, self.held))
            self.step(135)
            state = self.mark()
            assert not state["falls"], (job, aim, state)
            if state["repair"]["used"] > used:
                used += 1
                self.still(f"{job}-04-install-{used}")
            if state["complete"]:
                break
            if state["ground"] == aim or state["event"] == 13:
                targets.pop()
        self.release()
        assert state["complete"] and state["repair"]["certified"], state
        assert state["flags"] == (2 if job == 7 else 1)
        assert used == len(kit) and len(lifts) == kit.count(13)
        for _ in range(6):
            self.step(180)
        assert "restored" in p.inner_text("dialog")
        self.still(f"{job}-06-certified")
        report = dict(job=job, frames=frame + 1, lift_levels=lifts, used=used,
                      **{k: state[k] for k in ("seconds", "ribbons", "falls", "flags")})
        print(report, flush=True)
        return report

    def run(self):
        p = self.page
        self.touch = p.context.new_cdp_session(p)
        self.act("club")
        assert "Clockwork" in p.inner_text("dialog")
        self.act("chapter", 1)
        assert "Beacon" in p.inner_text("dialog")
        self.still("0-01-harbor")
        trips = []
        # Install the second part first on Seaglass Bend and reverse the
        # three-part freight kit. Paper works in place of the solid deck.
        for job, kit in [(4, [13]), (5, [13, 2]), (6, [13, 13]), (7, [12, 13, 4])]:
            self.act("job", job)
            assert self.mark()["repair"]["installed"] == 0
            for i, kind in enumerate(kit):
                self.act("kit", kind)
                self.act("suggest")
                self.still(f"{job}-01-preview-{i+1}")
                self.act("install")
                installed = self.mark()
                assert installed["selection"]["kind"] == kind, installed
                assert installed["repair"]["installed"] == i + 1
            self.still(f"{job}-02-fitted")
            trips.append(self.launch(job, kit))
        assert "Beacon" in p.inner_text("dialog")
        assert not p.locator('[data-act="job"]').count()
        self.act("outfit")
        assert p.locator('[data-act="suit"][data-v="9"]').is_disabled()
        self.act("suit", 10)
        self.act("jobs")
        assert "Beacon colors earned" in p.inner_text("dialog")
        self.still("8-01-repaired")
        self.act("chapter", 0)
        assert "0 of 4 repaired" in p.inner_text("dialog")
        self.act("close")
        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.step()
        assert self.mark()["outfit"] == 10
        self.still("8-02-beacon")
        self.act("club")
        self.act("chapter", 1)
        assert "4 of 4 repaired" in p.inner_text("dialog")
        self.act("job", 7)
        assert self.mark()["repair"]["installed"] == 3
        self.act("trial")
        self.still("8-03-hat")
        data = storage(p)
        assert sorted(k.split(".")[-1] for k in data if "badge." in k) == ["4","5","6","7"]
        assert not any("best." in k or "worlds" in k for k in data)
        self.evidence.update(flights=trips, input="CDP touch stick and jump, 135 ms steps")
        self.touch.detach()


class Dock(Pilot):
    def run(self):
        p = self.page
        self.act("club")
        self.act("chapter", 1)
        assert p.evaluate("document.activeElement.dataset.v === '1'")
        self.still("01-club")
        self.act("job", 6)
        self.still("02-locks")
        self.point(-2, 8, height=3)
        assert self.mark()["selection"]["kind"] == 3
        self.key("Delete")
        assert "fixed" in p.inner_text("#toast")
        self.act("kit", 13)
        for _ in range(6):
            self.key("e")
        for _ in range(3):
            self.key("r")
        self.point(-2, 0, height=3)
        high = self.mark()["selection"]
        assert (high["kind"], high["h"], high["z"], high["turn"]) == (13, 6, 0, 3), high
        self.still("03-high-first")
        self.act("file")
        self.act("jobs")
        assert "Resume · 1/2" in p.inner_text('[data-act=job][data-v="6"]')
        self.still("04-resume")
        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.step()
        self.act("club")
        self.act("chapter", 1)
        self.act("job", 6)
        self.key("Enter")
        assert "Z 16" in p.inner_text("#hint")
        self.still("05-low-next")
        self.key("Enter")
        low = self.mark()["selection"]
        assert low["z"] == 16 and low["h"] == 0
        self.act("undo")
        assert self.mark()["repair"]["installed"] == 1
        self.act("redo")
        assert self.mark()["repair"]["installed"] == 2
        self.act("pick-part", 6)
        assert self.mark()["selection"] == high
        self.act("pick-part", 7)
        assert self.mark()["selection"] == low
        self.still("06-restored")
        self.act("file")
        with p.expect_download() as download:
            self.act("download")
        data = download.value.path().read_bytes()
        self.act("close")
        self.act("home")
        self.act("library")
        p.locator("#upload").set_input_files(download.value.path())
        p.wait_for_selector("body[data-screen=builder]")
        self.step()
        assert self.mark()["repair"] is None and self.mark()["count"] == 8
        self.point(-2, 0, height=3)
        assert self.mark()["selection"] == high
        self.still("07-high-imported")
        self.act("file")
        with p.expect_download() as copied:
            self.act("download")
        assert data == copied.value.path().read_bytes()
        self.act("close")
        self.point(-2, 8, height=3)
        self.key("Delete")
        assert self.mark()["count"] == 7
        self.still("08-free-copy")
        self.act("home")
        self.act("club")
        self.act("job", 6)
        assert self.mark()["count"] == 8
        self.still("09-original")
        assert not any("badge." in k for k in storage(p))
        self.evidence.update(high=high, low=low, draft=sha256(data).hexdigest())


class Compact(Pilot):
    def run(self):
        p = self.page
        self.act("settings")
        self.click("#contrast")
        self.act("close")
        self.act("club")
        p.set_viewport_size({"width":320,"height":568})
        self.step()
        self.act("chapter", 1)
        self.still("01-list")
        p.evaluate(PAD.read_text())
        self.sample()
        self.tap(14)
        self.tap(0)
        assert "Clockwork" in p.inner_text("dialog")
        self.tap(15)
        self.tap(0)
        assert "Beacon" in p.inner_text("dialog")
        self.evidence["viewports"] = []
        for w, h in [(320,568), (390,844), (568,320), (844,390), (768,1024), (1200,750)]:
            p.set_viewport_size({"width":w,"height":h})
            self.step()
            assert p.evaluate("""() => dialog.scrollWidth<=dialog.clientWidth+1 &&
                [...dialog.querySelectorAll('button')].every(b=>b.scrollWidth<=b.clientWidth+2)"""), (w,h)
            self.evidence["viewports"].append([w,h])
        p.set_viewport_size({"width":320,"height":568})
        self.step()
        self.act("job", 7)
        self.still("02-kit")
        assert p.evaluate("""() => palette.scrollWidth <= palette.clientWidth+1 &&
            [...palette.children].every(b=>{
                const r=b.getBoundingClientRect();
                return r.width>=44 && r.height>=44 &&
                    b.contains(document.elementFromPoint(r.x+r.width/2,r.y+r.height/2));
            })""")
        for i in range(3):
            self.tap(0)
            self.tap(0)
            assert self.mark()["repair"]["installed"] == i + 1
        self.still("03-installed")
        self.tap(3)
        assert self.mark()["mode"] == 1
        self.still("04-trip")
        for w, h in [(320,568), (355,666), (360,740), (381,740), (390,844), (568,320), (844,390)]:
            p.set_viewport_size({"width":w,"height":h})
            self.step()
            assert p.evaluate("""() => {
                const hud = lap.getBoundingClientRect();
                const button = route.getBoundingClientRect();
                const bar = document.querySelector("#race nav").getBoundingClientRect();
                return hud.right < bar.left && bar.right <= innerWidth &&
                    (hud.bottom < button.top || hud.right < button.left) &&
                    [...lap.querySelectorAll("svg")].every(s=>s.getBoundingClientRect().width>0) &&
                    time.scrollWidth <= time.clientWidth+1;
            }"""), (w, h)
        self.tap(9)
        self.paused()
        self.evidence["controller"] = "Simulated standard mapping, slot 1"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    default = APP.parents[1] / "checkpoints" / "openplay-harbor"
    parser.add_argument("--out", type=Path, default=default)
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/"
            for device, journey in [("desktop", Dock), ("touch", Harbor), ("compact", Compact)]:
                folder = args.out.resolve() / device
                folder.mkdir(parents=True, exist_ok=True)
                record = args.record and device != "compact"
                run = journey(browser, url, device != "desktop", folder, record)
                try:
                    run.run()
                    run.finish()
                except Exception:
                    if not run.page.is_closed():
                        run.still("failure")
                        print(run.mark(), run.faults)
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Harbor drafts, four touch flights, Beacon and compact controls passed.")


if __name__ == "__main__":
    main()
