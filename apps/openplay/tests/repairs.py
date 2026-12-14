"""Repair four routes with real inputs, unlock Clockwork and keep the library intact."""

import argparse
from pathlib import Path

from playwright.sync_api import sync_playwright

from controller import PAD, Pilot
from play import APP, host
from routes import Routes, route_input


def storage(page):
    return page.evaluate("""()=>Object.fromEntries(Object.entries(localStorage)
        .filter(([key])=>key.startsWith("kiteyard.v1.")))""")


class Drafts(Pilot):
    def run(self):
        p = self.page
        self.act("trail", 2)
        self.still("01-gallery")
        self.act("club")
        self.still("02-board")
        self.act("job", 0)
        fresh = self.mark()
        assert fresh["repair"] == {"id": 0, "used": 0, "installed": 0, "certified": False}
        assert p.locator('[data-act=kit]').count() == 2
        self.still("03-broken")
        self.point(0, -4)
        assert self.mark()["selection"]["kind"] == 3
        self.key("Delete")
        assert fresh["revision"] == self.mark()["revision"]
        assert "fixed" in p.inner_text("#toast")
        self.key("Enter")
        assert "X 0" in p.inner_text("#hint")
        self.key("ArrowRight")
        assert "X 1" in p.inner_text("#hint")
        self.still("04-preview")
        self.key("Enter")
        assert self.mark()["repair"]["installed"] == 1
        assert self.mark()["selection"]["x"] == 1
        self.act("undo")
        self.key("j")
        assert self.mark()["repair"]["installed"] == 0
        self.act("redo")
        self.still("05-restored")
        self.act("undo")
        self.act("kit", 4)
        self.point(-1, 5)
        assert self.mark()["selection"]["kind"] == 4
        assert p.locator('[data-act=redo]').is_disabled()
        self.act("file")
        self.act("reset-job")
        self.act("close")
        self.act("jobs")
        assert "Resume" in p.inner_text('[data-act=job][data-v="0"]')
        self.act("close")
        assert p.inner_text("#course-name") == "Mango Drift"
        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.step()
        self.act("club")
        self.act("job", 0)
        assert self.mark()["repair"]["installed"] == 1
        self.act("pick-part", 5)
        piece = self.mark()["selection"]
        assert piece["x"] == -1 and piece["kind"] == 4
        self.still("06-resume")
        self.act("file")
        self.act("copy-job")
        assert self.mark()["repair"] is None
        self.point(0, -4)
        self.key("Delete")
        assert self.mark()["count"] == 5
        self.still("07-copy")
        self.act("home")
        worlds = storage(p)["kiteyard.v1.worlds"]
        damaged = '{"installed":1,"data":"missing!"}'
        p.evaluate("bad=>localStorage.setItem('kiteyard.v1.repair.0',bad)", damaged)
        self.act("club")
        self.act("job", 0)
        assert "Damaged" in p.inner_text("dialog h2")
        self.still("08-damaged")
        self.act("close")
        assert storage(p)["kiteyard.v1.repair.0"] == damaged
        p.evaluate("localStorage.setItem('kiteyard.v1.repair.0','{bad')")
        self.act("job", 0)
        assert "Damaged" in p.inner_text("dialog h2")
        self.act("close")
        assert storage(p)["kiteyard.v1.repair.0"] == "{bad"
        self.act("job", 0)
        self.act("reset-confirm")
        assert self.mark()["repair"]["installed"] == 0
        assert storage(p)["kiteyard.v1.repair.0"] != damaged
        self.act("home")
        assert p.inner_text("#course-name") == "Pier Post"
        assert storage(p)["kiteyard.v1.worlds"] == worlds

        # A controls the preview and confirmation. Y flies the repair.
        self.act("club")
        self.act("job", 3)
        p.evaluate(PAD.read_text())
        self.sample()
        self.tap(0)
        assert "A to place" in p.inner_text("#hint")
        self.tap(0)
        assert self.mark()["repair"]["installed"] == 1
        self.tap(0)
        self.still("09-controller")
        self.tap(0)
        assert self.mark()["repair"]["installed"] == 2
        self.tap(3)
        assert self.mark()["mode"] == 1
        self.tap(9)
        self.act("back-edit")
        self.act("home")
        assert storage(p)["kiteyard.v1.worlds"] == worlds
        self.evidence["controller"] = "Virtual standard mapping, slot 1"
        self.evidence["draft"] = "Resumed paper, immutable flag, independent copy, isolated damaged draft"

        # Constrain the display and increase contrast. Every primary action
        # remains visible to both the accessibility tree and a real tap.
        self.act("settings")
        self.click("#contrast")
        self.act("close")
        self.act("club")
        self.act("job", 1)
        self.act("kit", 5)
        self.act("suggest")
        assert "Updraft" in p.inner_text("#hint")
        self.evidence["layout"] = []
        for w, h in [(320,568), (390,844), (568,320), (844,390), (768,1024), (1200,750)]:
            p.set_viewport_size({"width": w, "height": h})
            self.step()
            obscured = p.evaluate("""()=>{
                const result=[];
                for (const b of document.querySelectorAll(
                    "#repair-kit button,#palette button,#builder nav button,#show-props"
                )){
                    if(!b.getClientRects().length)continue;
                    const r=b.getBoundingClientRect();
                    const visible=b.contains(document.elementFromPoint(r.left+r.width/2,r.top+r.height/2));
                    if(!visible||r.left<0||r.top<0||r.bottom>innerHeight||r.right>innerWidth)
                      result.push([b.dataset.act,r]);
                }
                return result;
            }""")
            assert not obscured, (w,h,obscured)
            self.evidence["layout"].append([w,h])
        self.still("10-contrast")
        self.act("install")
        assert self.mark()["selection"]["kind"] == 5
        self.act("trial")
        assert self.mark()["mode"] == 1
        self.act("back-edit")
        self.act("file")
        with p.expect_download() as pending:
            self.act("download")
        item = pending.value
        assert item.suggested_filename == "Orchard Lift.kite"
        self.act("close")
        self.act("home")
        self.act("library")
        p.locator("#upload").set_input_files(item.path())
        p.wait_for_selector("body[data-screen=builder]")
        self.step()
        assert self.mark()["repair"] is None and self.mark()["count"] == 6
        assert not any("badge." in k for k in storage(p))


class Flights(Routes):
    def fly(self, idx):
        self.act("trial")
        state = self.mark()
        assert state["repair"]["id"] == idx
        self.pressed = self.held = False
        stick = self.page.locator("#joystick").bounding_box()
        button = self.page.locator("#jump").bounding_box()
        self.x = stick["x"] + stick["width"] / 2
        self.y = stick["y"] + stick["height"] / 2
        self.radius = stick["width"] * .30
        self.jump = {
            "id": 2, "x": button["x"] + button["width"] / 2,
            "y": button["y"] + button["height"] / 2,
        }
        route = state["pads"]
        targets = sorted(
            [i for i,p in enumerate(route) if p["kind"] not in (7,9,10,11)],
            key=lambda i:route[i]["z"],
        )
        used = 0
        for frame in range(125):
            target = targets[-1]
            dx,dz,jump = route_input(state, target, self.held)
            # As the flyer descends onto a spring, aim forward into takeoff
            # instead of braking toward the center like a normal landing.
            if route[target]["kind"] == 1 and state["ground"] < 0 and state["position"][1] < 1.5:
                dz = -1
            self.steer(dx,dz,jump)
            self.step(135)
            state = self.mark()
            assert state["falls"] == 0, (target, state)
            if state["repair"]["used"] > used:
                used += 1
                self.still(f"{idx+1}-03-use-{used}")
            if state["complete"]:
                break
            if state["ground"] == target or state["event"] in (5,6,13):
                targets.pop()
        self.contact("touchEnd")
        assert state["complete"] and state["flags"] == 1
        assert state["repair"]["certified"] and used == (2 if idx==3 else 1)
        for _ in range(6):
            self.step(180)
        assert "restored" in self.page.inner_text("dialog")
        self.still(f"{idx+1}-04-badge")
        report = dict(id=idx, frames=frame+1, seconds=state["seconds"], used=used, falls=state["falls"])
        print(report, flush=True)
        return report

    def run(self):
        p = self.page
        self.touch = p.context.new_cdp_session(p)
        self.act("club")
        self.still("0-01-board")
        self.evidence["input"] = "Touch placement, CDP stick and jump at 135 ms per frame"
        self.evidence["flights"] = []
        for i in range(4):
            self.act("job", i)
            if i == 0:
                self.act("kit",4)
                self.point(0,5)
            else:
                if i == 3:
                    # Hoop first. The second part should still be suggested.
                    self.act("kit",12)
                    self.act("suggest")
                    assert "Hoop" in p.inner_text("#hint")
                    self.act("install")
                    assert self.mark()["selection"]["kind"] == 12
                    assert self.mark()["repair"]["installed"] == 1
                self.act("suggest")
                self.still(f"{i+1}-01-hint")
                self.act("install")
            self.still(f"{i+1}-02-fitted")
            self.evidence["flights"].append(self.fly(i))
        assert "Clockwork" in p.inner_text("dialog")
        self.act("outfit")
        self.act("suit", 9)
        self.act("jobs")
        self.still("5-01-finished")
        assert "4 of 4 repaired" in p.inner_text("dialog")
        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.step()
        assert self.mark()["outfit"] == 9
        self.still("5-02-clockwork")
        self.act("club")
        assert "4 of 4 repaired" in p.inner_text("dialog")
        self.act("close")
        self.act("logbook")
        assert "0/4" in p.inner_text(".flight-total")
        data = storage(p)
        assert len([key for key in data if "badge." in key]) == 4
        assert not any("best." in k or "worlds" in k for k in data)
        self.touch.detach()


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openplay-repairs"
    parser.add_argument("--out", type=Path, default=default)
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/"
            for device, journey in (("desktop", Drafts), ("touch", Flights)):
                out = args.out.resolve() / device
                out.mkdir(exist_ok=True, parents=True)
                run = journey(browser, url, device == "touch", out, args.record)
                try:
                    run.run()
                    run.finish()
                except Exception:
                    run.still("failure")
                    print(run.mark(), run.faults)
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("All four repairs, drafts, independent copies and Clockwork verified.")


if __name__ == "__main__":
    main()
