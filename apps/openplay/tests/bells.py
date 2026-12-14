"""Build and fly a linked crossing through the same controls as a player."""

import argparse
from hashlib import sha256
from pathlib import Path

from playwright.sync_api import sync_playwright

from controller import FORWARD, PAD, Pilot
from lab import Lab
from meet import profile
from play import APP, host


def export_file(session):
    session.act("file")
    if session.mark().get("bells") or session.mark().get("bridges"):
        assert "Bells and Bridges" in session.page.inner_text("#content")
    with session.page.expect_download() as item:
        session.act("download")
    data = item.value.path().read_bytes()
    session.act("close")
    return data


def upload(session, data, rejected=False):
    p = session.page
    with p.expect_file_chooser() as picker:
        session.act("upload")
    picker.value.set_files({
        "name": "Chime Crossing.kite", "mimeType": "application/octet-stream", "buffer": data,
    })
    p.wait_for_selector("#warning:not(:empty)" if rejected else "body[data-screen=builder]")
    session.step()


class Bells(Lab):
    def build(self):
        p = self.page
        self.act("create")
        p.locator('input[name="name"]').fill("Chime Crossing")
        self.click("#new-form button[type=submit]")
        if self.mobile:
            self.browse_to(14)
            self.still("01-bell")
            self.act("kit", 14)
            self.point(0, 2)
            self.browse_to(15)
            self.act("kit", 15)
            self.point(0, -2)
            self.act("tool", "select")
            self.point(0, -2)
            self.act("props")
        else:
            self.key("b")
            self.key("ArrowDown")
            self.key("ArrowDown")
            self.still("01-bell")
            self.key("Enter")
            self.key("Shift+b")
            self.key("Shift+ArrowUp")
            self.key("Enter")
            self.key("f")
        pair = self.mark()
        assert pair["bridges"] == pair["bells"] == 8 and pair["selection"]["kind"] == 15, pair
        assert "Ring Bell 4" in p.inner_text("#inspector")
        assert p.get_by_role("button", name="Channel 4", exact=False).get_attribute("aria-pressed") == "true"
        self.still("02-pair")
        if self.mobile:
            self.act("paint", 4)
        else:
            self.key("c")
        assert self.mark()["bridges"] == 16
        assert "Needs Bell 5" in p.inner_text("#inspector")
        self.still("03-missing")
        if self.mobile:
            self.act("props")
        self.act("lab")
        assert self.mark()["lab"]["to"] == 3 and not self.mark()["lab"]["arrived"]
        assert "Add Bell 5" in p.inner_text("#finding")
        assert p.locator('#lab-from option[value="3"], #lab-bells').count() == 0
        self.still("03-unpaired")
        self.select("to", 1)
        self.act("close")
        if self.mobile:
            self.act("props")
            self.act("paint", 3)
        else:
            self.key("Control+z")
            assert self.mark()["bridges"] == 8
            self.key("Control+Shift+z")
            assert self.mark()["bridges"] == 16
            self.key("Shift+c")
        self.click("#ribbon")
        assert self.mark()["bridges"] == 8 and self.mark()["selection"]["ribbon"]
        if self.mobile:
            self.act("props")
        self.still("04-repaired")

    def study(self):
        self.act("lab")
        line = self.mark()["lab"]
        assert (line["from"], line["to"]) == (3, 1) and line["active"] == 8, line
        self.select("from", 0)
        closed = self.select("to", 3)
        assert not closed["arrived"] and not closed["active"]
        assert "Bridge 4 is closed" in self.page.inner_text("#finding")
        self.still("05-closed")
        self.click("#lab-bells")
        opened = self.mark()["lab"]
        assert opened["arrived"] and opened["active"] == 8 and opened["rung"]
        self.evidence.update({"closed": closed, "open": opened})
        self.still("06-powered")
        saved = profile(self.page)
        self.act("lab-fly")
        self.controls()
        self.hold(True)
        for _ in range(22):
            self.step(138)
            if self.mark()["complete"]:
                break
        self.release()
        trial = self.mark()
        assert trial["ground"] == 3 and trial["complete"] and trial["active"] == 8, trial
        assert abs(trial["seconds"] - opened["seconds"]) < .05
        self.finish_trial()
        self.still("07-practice")
        self.act("back-edit")
        assert self.mark()["lab"]["rung"]
        self.act("close")
        assert profile(self.page) == saved
        self.backup = export_file(self)
        self.evidence["file"] = sha256(self.backup).hexdigest()
        self.act("home")

    def move(self, steps, ms, jump=False):
        self.hold(jump)
        self.step(ms)
        if jump:
            if self.mobile:
                self.steer(0, -1, False)
            else:
                self.page.keyboard.up("Space")
        for _ in range(steps - 1):
            self.step(ms)
        self.release()

    def fly(self, solo=True):
        p = self.page
        self.controls()
        assert self.mark()["active"] == 0 and self.mark()["lab"] is None
        assert p.locator('#channels [aria-label="Bridge 4 · closed"]').is_visible()
        if solo:
            self.still("08-start")
        self.move(11, 86, True)
        self.step(100)
        landed = self.mark()
        assert landed["ground"] == 2 and landed["active"] == 8 and landed["lastBell"] == 3, landed
        assert p.locator('#channels [aria-label="Bridge 4 · open"]').is_visible()
        if solo:
            self.still("09-chime")
        self.move(4, 85)
        self.step(180)
        span = self.mark()
        assert span["ground"] == 3 and span["ribbons"] == 1 and span["active"] == 8, span
        if solo:
            self.still("10-bridge")
        self.move(12, 90, True)
        result = self.mark()
        assert result["complete"] and result["falls"] == 0 and result["ground"] == 1, result
        self.evidence["solo" if solo else "relay"] = {
            "bell": landed["position"], "span": span["position"], "finish": result["seconds"],
            "ribbons": result["ribbons"], "falls": result["falls"],
        }
        for _ in range(8):
            self.step(150)
        if solo:
            assert "Course complete!" in p.inner_text("#dialog h2")
            self.still("11-arrived")
            self.act("home")
            self.record = p.inner_text("#personal")
            assert self.record

    def retrieve(self):
        p = self.page
        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.step()
        saved = profile(p)
        self.act("library")
        upload(self, self.backup[:-1], rejected=True)
        assert "Damaged" in p.inner_text("#warning")
        assert profile(p) == saved
        self.still("12-damaged")
        upload(self, self.backup)
        assert self.mark()["bridges"] == self.mark()["bells"] == 8
        self.point(0, -2)
        assert self.mark()["selection"]["ribbon"]
        assert export_file(self) == self.backup
        self.still("13-imported")
        self.act("home")
        assert p.inner_text("#personal") == self.record
        self.still("14-record")
        saved = profile(p)
        self.act("party")
        self.act("party-start")
        self.fly(False)
        assert "Pass to Mint" in p.inner_text(".handoff strong")
        self.act("next-pilot")
        assert self.mark()["active"] == self.mark()["ribbons"] == 0
        assert p.locator('#channels [aria-label="Bridge 4 · closed"]').is_visible()
        self.still("15-fresh")
        self.act("pause")
        self.act("leave-meet")
        self.act("home")
        assert profile(p) == saved

    def run(self):
        if self.mobile:
            self.touch = self.page.context.new_cdp_session(self.page)
        self.build()
        self.study()
        self.act("play")
        self.fly()
        self.retrieve()


class Compact(Pilot):
    def run(self):
        p = self.page
        p.set_viewport_size({"width": 320, "height": 568})
        self.act("settings")
        self.click("#contrast")
        self.act("close")
        self.act("create")
        self.click("#new-form button[type=submit]")
        p.evaluate(PAD.read_text())
        self.sample()
        self.tap(0)
        for _ in range(9):
            self.tap(5)
        self.tap(13)
        self.tap(13)
        self.still("01-controller")
        self.tap(0)
        assert self.mark()["bells"] == 8
        self.tap(0)
        assert self.mark()["bells"] == 16
        self.tap(5)
        for _ in range(4):
            self.tap(12)
        self.tap(0)
        assert self.mark()["bridges"] == 16
        self.still("02-linked")
        self.tap(3)
        self.sample([0], FORWARD, ms=86)
        self.sample(axes=FORWARD, steps=10, ms=86)
        self.sample(ms=100)
        assert self.mark()["ground"] == 2 and self.mark()["active"] == 16
        self.still("03-open")
        self.sample(axes=FORWARD, steps=4, ms=85)
        self.sample(ms=180)
        assert self.mark()["ground"] == 3
        self.sample([0], FORWARD, ms=90)
        self.sample(axes=FORWARD, steps=11, ms=90)
        assert self.mark()["complete"] and self.mark()["falls"] == 0
        self.sample(steps=9)
        self.act("back-edit")
        self.sample(disconnect=True)
        self.evidence["controller"] = "Simulated standard mapping in slot 1, channel 5"
        # Build the other seven pairs using grid keys to stress small displays.
        for _ in range(7):
            for key in ("b", "c", "Shift+ArrowRight", "Shift+ArrowRight", "Shift+ArrowDown",
                        "Enter", "Shift+b", "Shift+ArrowUp", "Enter"):
                self.key(key)
        assert self.mark()["bells"] == self.mark()["bridges"] == 255, self.mark()
        self.key("l")
        self.click("#lab-bells")
        assert self.mark()["lab"]["active"] == 255
        self.still("04-preview")
        screens = [(320,568), (390,844), (412,915), (568,320), (844,390), (768,1024), (1024,768)]
        for width, height in screens:
            p.set_viewport_size({"width": width, "height": height})
            self.step()
            assert p.evaluate("""() => dialog.scrollWidth <= dialog.clientWidth + 1"""), (width, height)
            assert p.locator("#lab-bells").is_checked()
        self.act("close")
        self.act("home")
        self.act("party")
        self.act("party-start")
        for width, height in screens:
            p.set_viewport_size({"width": width, "height": height})
            self.step()
            assert p.locator("#channels b").count() == 8
            problems = p.evaluate("""() => {
              const box = selector => document.querySelector(selector).getBoundingClientRect();
              const b = box('#channels');
              const blockers = ['#jump', '#joystick', '#pilot-tag', '#route', '#lap', '#onboard'];
              return blockers.filter(id => {
                const other = box(id);
                return other.width > 0 && other.left < b.right && other.top < b.bottom &&
                  other.right > b.left && other.bottom > b.top;
              });
            }""")
            if width == 320:
                self.still("05-all")
            elif width == 568:
                self.still("06-landscape")
            assert not problems, (width, height, problems)
        self.evidence["screens"] = screens


def exchange(browser, previous, url, out, linked):
    """Import real earlier downloads and check how an older reader handles new pieces."""
    for folder in ("previous", "roundtrip"):
        (out / folder).mkdir(parents=True, exist_ok=True)
    old = Pilot(browser, previous.resolve().as_uri(), True, out / "previous", False)
    old.evidence["html"] = sha256(previous.read_bytes()).hexdigest()
    originals = {}
    for trail in range(8):
        old.act("tour", int(trail >= 4))
        old.act("trail", trail)
        old.act("remix")
        name = old.page.inner_text("#edit-name")
        originals[name] = export_file(old)
        old.act("home")
    assert len(originals) == 8
    old.act("create")
    old.click("#new-form button[type=submit]")
    old.key("t")
    old.key("Enter")
    assert old.mark()["selection"]["kind"] == 13
    originals["Tide lift"] = export_file(old)
    old.still("01-lift")
    old.act("home")
    before = profile(old.page)
    old.act("library")
    upload(old, linked, rejected=True)
    assert profile(old.page) == before
    old.evidence["linkedWarning"] = old.page.inner_text("#warning")
    assert "Invalid" in old.evidence["linkedWarning"]
    old.page.locator("#warning").scroll_into_view_if_needed()
    old.still("02-unrecognized")
    old.finish()
    new = Pilot(browser, url, True, out / "roundtrip", False)
    new.evidence["courses"] = {}
    for name, data in originals.items():
        new.act("library")
        upload(new, data)
        assert not (new.mark()["bells"] or new.mark()["bridges"])
        new.key("PageUp")
        assert export_file(new) == data, name
        new.evidence["courses"][name] = {"bytes": len(data), "sha256": sha256(data).hexdigest()}
        if name == "Tide lift":
            assert new.mark()["selection"]["kind"] == 13
            new.still("01-lift")
        new.act("home")
    new.act("library")
    before = profile(new.page)
    upload(new, linked[:-1], rejected=True)
    assert profile(new.page) == before
    assert new.page.evaluate("""() => {
        const panel = document.getElementById("dialog").getBoundingClientRect();
        const message = document.getElementById("warning").getBoundingClientRect();
        return message.height && message.top >= panel.top && message.bottom <= panel.bottom;
    }""")
    new.still("02-invalid")
    upload(new, linked)
    assert new.mark()["bells"] == new.mark()["bridges"] == 8
    new.point(0, -2)
    assert export_file(new) == linked
    new.still("02-extended")
    new.act("home")
    new.act("library")
    new.still("03-library")
    new.evidence["linked"] = sha256(linked).hexdigest()
    new.finish()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1] / "checkpoints" / "openplay-bells")
    parser.add_argument("--previous", type=Path, help="Earlier standalone Kiteyard.html with Tide lifts")
    parser.add_argument("--standalone", type=Path, help="Test a current standalone file instead of dist/")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    server = None if args.standalone else host()
    try:
        url = args.standalone.resolve().as_uri() if args.standalone else f"http://127.0.0.1:{server.server_port}/"
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            linked = None
            for device, journey in [("desktop", Bells), ("touch", Bells), ("compact", Compact)]:
                folder = out / device
                folder.mkdir(parents=True, exist_ok=True)
                run = journey(browser, url, device != "desktop", folder, args.record and device != "compact")
                try:
                    run.run()
                    if journey == Bells:
                        if linked:
                            assert linked == run.backup
                        linked = run.backup
                    run.finish()
                except Exception:
                    if not run.page.is_closed():
                        run.still("failure")
                    print(run.faults)
                    raise
            if args.previous:
                exchange(browser, args.previous, url, out, linked)
                print("Eight earlier remixes and one Tide lift passed byte-for-byte round trips.")
            browser.close()
    finally:
        if server:
            server.shutdown()
            server.server_close()
    print("Builder, linked flight, Lab, fresh pilots, controller and course file checks passed.")


if __name__ == "__main__":
    main()
