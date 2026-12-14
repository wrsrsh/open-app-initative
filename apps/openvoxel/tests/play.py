"""Drive the released browser game with real controls and a deterministic clock."""

import argparse
from datetime import datetime, timedelta, timezone
from functools import partial
from hashlib import sha256
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
from threading import Thread

from playwright.sync_api import sync_playwright

APP = Path(__file__).resolve().parents[1]


class Quiet(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass


def host():
    server = ThreadingHTTPServer(("127.0.0.1", 0), partial(Quiet, directory=APP / "dist"))
    Thread(target=server.serve_forever, daemon=True).start()
    return server


class Walkthrough:
    def __init__(self, browser, url, output, mobile, record, *, reduced=True):
        self.output = output
        self.mobile = mobile
        self.errors = []
        self.frames = {}
        size = {"width": 390, "height": 844} if mobile else {"width": 1200, "height": 750}
        self.page = browser.new_page(
            viewport=size,
            is_mobile=mobile,
            has_touch=mobile,
            reduced_motion="reduce" if reduced else "no-preference",
            record_video_dir=output if record else None,
            record_video_size=size if record else None,
        )
        self.page.on("pageerror", lambda error: self.errors.append(str(error)))
        self.page.on("console", self.console)
        self.page.set_default_timeout(30000)
        now = datetime.now(timezone.utc)
        self.page.clock.install(time=now)
        self.page.clock.pause_at(now + timedelta(seconds=1))
        self.page.goto(url)
        self.page.wait_for_selector("body[data-screen=title]")

    def console(self, message):
        if message.type == "error" or "GL_INVALID" in message.text:
            self.errors.append(message.text)

    def step(self, duration=48):
        self.page.clock.fast_forward(duration)

    def button(self, action, value=None):
        scope = "dialog " if self.page.locator("dialog[open]").count() else ""
        selector = scope + f'[data-action="{action}"]:visible'
        if value is not None:
            selector += f'[data-value="{value}"]'
        control = self.page.locator(selector).first
        assert control.is_enabled(), action
        if self.mobile:
            control.tap()
        else:
            control.click()
        self.step()

    def still(self, name):
        path = self.output / f"{name}.png"
        data = self.page.screenshot(path=path)
        assert len(data) > 18000, f"Empty render at {name}"
        self.frames[name] = sha256(data).hexdigest()
        print(f"Captured {name}", flush=True)

    def key(self, key):
        self.page.keyboard.press(key)
        self.step()

    def hold(self, key, frames):
        self.page.keyboard.down(key)
        for _ in range(frames):
            self.step(200)
        self.page.keyboard.up(key)
        self.step()

    def assert_stock(self, name, quantity):
        slot = self.page.locator(f'#belt [title="{name}"] b')
        assert slot.inner_text() == str(quantity), (name, slot.inner_text(), quantity)

    def expedition(self):
        p = self.page
        self.still("01-title")
        self.button("enter")
        self.still("02-jetty")
        self.assert_stock("Planks", 16)
        self.hold("ArrowDown", 2)
        assert "Sod" in p.inner_text("#inspect")
        self.key("v")
        self.assert_stock("Planks", 15)
        self.still("03-place")
        self.hold("q", 2)
        self.assert_stock("Planks", 16)
        self.still("04-gather")
        self.key("c")
        self.button("make", 1)
        self.assert_stock("Planks", 22)
        self.assert_stock("Fir", 4)
        self.still("05-workshop")
        self.button("bag")
        self.button("slot", 6)
        self.button("equip", 10)
        self.assert_stock("Amber", 1)
        self.still("06-satchel")
        self.button("map")
        self.still("07-map")
        self.button("rest")
        self.key("r")
        self.step(2800)
        assert "22:" in p.inner_text("#clock")
        self.still("08-lanterns")
        self.key("Escape")
        assert p.inner_text("#heading") == "Paused"
        with p.expect_download() as download:
            self.button("export")
        backup = download.value.path().read_bytes()
        assert backup[:5] == b"DUSK\x02"
        p.reload()
        p.wait_for_selector("body[data-screen=title]")
        assert "Continue" in p.inner_text("#enter")
        self.button("enter")
        self.assert_stock("Planks", 22)
        self.assert_stock("Amber", 1)
        assert "22:" in p.inner_text("#clock")
        self.key("Escape")
        self.button("title")
        self.button("worlds")
        self.button("new", 1)
        for data in [backup[:-1], backup]:
            with p.expect_file_chooser() as chooser:
                self.button("import")
            chooser.value.set_files({
                "name": "Restored.dusk", "mimeType": "application/octet-stream", "buffer": data
            })
            self.step()
            if len(data) < len(backup):
                p.wait_for_selector("#warning:not(:empty)")
                assert "unchanged" in p.inner_text("#warning")
        p.wait_for_selector("body[data-screen=play]")
        self.assert_stock("Planks", 22)
        assert p.inner_text("#location") == "Restored"
        assert p.locator("#belt button").last.get_attribute("title") == "Amber"
        self.still("09-restored")

    def free_build(self):
        p = self.page
        self.still("10-phone-title")
        self.button("worlds")
        self.button("new", 0)
        p.locator('input[name="name"]').fill("Fir Cove")
        p.locator('select[name="mode"]').select_option("Free build")
        p.locator('input[name="seed"]').fill("7031")
        p.locator("button[type=submit]").tap()
        self.step()
        self.assert_stock("Planks", "∞")
        self.still("11-phone-play")
        self.button("flight")
        assert "Flying" in p.inner_text("#clock")
        self.button("bag")
        self.still("12-phone-satchel")
        self.button("map")
        self.still("13-phone-map")
        self.button("close")
        p.set_viewport_size({"width": 844, "height": 390})
        self.step()
        self.still("14-landscape")
        self.button("pause")
        self.button("settings")
        p.locator("#quality").select_option("0")
        self.button("close")
        self.button("close")
        assert "Flying" in p.inner_text("#clock")

    def finish(self, name):
        assert not self.errors, self.errors
        assert len(set(self.frames.values())) == len(self.frames)
        video = self.page.video
        self.page.context.close()
        if video:
            video.save_as(self.output / f"{name}.webm")
            video.delete()
        return self.frames


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openvoxel-browser"
    parser.add_argument("--out", type=Path, default=default)
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(exist_ok=True, parents=True)
    if not (APP / "dist" / "duskvale.wasm").is_file():
        raise SystemExit("Run make build first.")
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/"
            results = {}
            for name, mobile in [("expedition", False), ("free-build", True)]:
                run = Walkthrough(browser, url, out, mobile, args.record)
                if mobile:
                    run.free_build()
                else:
                    run.expedition()
                results[name] = run.finish(name)
            browser.close()
            (out / "checksums.json").write_text(json.dumps(results, indent=2) + "\n")
        print(f"Both journeys passed. Captures are in {out}.")
    finally:
        server.shutdown()
        server.server_close()


if __name__ == "__main__":
    main()
