"""Frame and save clean pictures without moving the expedition."""

import argparse
from hashlib import sha256
import json
from pathlib import Path
from struct import unpack

from playwright.sync_api import sync_playwright

from play import APP, Walkthrough, host


class Photos(Walkthrough):
    def control(self, selector):
        button = self.page.locator(selector)
        if self.mobile:
            button.tap()
        else:
            button.click()
        self.step()

    def drag(self):
        box = self.page.locator("#framing").bounding_box()
        x = box["x"] + box["width"] * .67
        y = box["y"] + box["height"] * .54
        dx = -box["height"] * .38
        dy = -box["height"] * .13
        if self.mobile:
            connection = self.page.context.new_cdp_session(self.page)
            for kind, points in [
                ("touchStart", [{"id": 1, "x": x, "y": y}]),
                ("touchMove", [{"id": 1, "x": x + dx, "y": y + dy}]),
                ("touchEnd", []),
            ]:
                connection.send("Input.dispatchTouchEvent", {"type": kind, "touchPoints": points})
            connection.detach()
        else:
            self.page.mouse.move(x, y)
            self.page.mouse.down()
            self.page.mouse.move(x + dx, y + dy, steps=4)
            self.page.mouse.up()
        self.step()

    def export(self, shape, size, label=None):
        canvas = self.page.locator("#valley").bounding_box()
        area = self.page.locator("#framing").bounding_box()
        assert max(abs(area[k]-canvas[k]) for k in area) < 1
        assert abs(area["width"]/area["height"] - size[0]/size[1]) < .002
        with self.page.expect_download() as download:
            self.control("#save-shot")
        item = download.value
        assert item.suggested_filename.endswith(f"{shape}.png")
        data = item.path().read_bytes()
        assert data[:8] == b"\x89PNG\r\n\x1a\n" and len(data) > 60000
        assert unpack(">II", data[16:24]) == size
        digest = sha256(data).hexdigest()
        if label:
            (self.output / f"{label}.png").write_bytes(data)
            self.shots[label] = {"sha256": digest, "size": list(size)}
        return digest

    def run(self):
        self.shots = {}
        page = self.page
        page.evaluate("""() => {
          document.addEventListener("duskvale-frame", e => window.valley = e.detail, true);
        }""")
        self.button("enter")
        self.step(115)
        if self.mobile:
            self.button("pause")
        else:
            self.key("Escape")
        self.still("01-pause")
        before = page.evaluate("window.valley")
        self.button("camera")
        assert page.locator("#hud").is_hidden()
        self.still("02-viewfinder")
        default_shape = "portrait" if self.mobile else "wide"
        size = (1440,1800) if self.mobile else (1920,1080)
        original = self.export(default_shape, size, "03-jetty")
        self.control("#grid")
        assert self.export(default_shape, size) == original
        self.drag()
        self.still("04-compose")
        assert self.export(default_shape, size, "05-arch") != original
        self.control('[data-shape="square"]')
        page.locator("#field-angle").press("Home")
        self.step()
        assert page.inner_text("#degrees") == "30°"
        self.still("06-closeup")
        self.export("square", (1600,1600), "07-square")
        if self.mobile:
            page.set_viewport_size({"width": 844, "height": 390})
            self.step()
            self.step()
            self.control('[data-shape="wide"]')
            self.still("08-rotation")
            self.export("wide", (1920,1080), "09-wide")
        self.control("#realign")
        self.control(f'[data-shape="{default_shape}"]')
        assert self.export(default_shape, size) == original
        self.step(1700)
        assert page.evaluate("window.valley") == before
        if self.mobile:
            self.control("#leave-studio")
        else:
            self.key("Escape")
        assert page.inner_text("#heading") == "Paused"
        self.button("close")
        self.step()
        after = page.evaluate("window.valley")
        for field in ("yaw", "pitch", "mined", "built", "signals", "position", "revision"):
            assert after[field] == before[field], field
        assert after["hour"] - before["hour"] < .02
        self.still("10-back")
        report = {"shots": self.shots, "seed": after["seed"], "position": after["position"]}
        report["frames"] = self.finish("camera")
        (self.output / "journey.json").write_text(json.dumps(report, indent=2) + "\n")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1]/"checkpoints"/"openvoxel-camera")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            for mode, mobile in [("touch", True), ("desktop", False)]:
                folder = args.out.resolve()/mode
                folder.mkdir(exist_ok=True, parents=True)
                url = f"http://127.0.0.1:{server.server_port}/?metrics"
                run = Photos(browser, url, folder, mobile, args.record)
                try:
                    run.run()
                except Exception:
                    if not run.page.is_closed():
                        run.still("failure")
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Touch and desktop camera exports passed.")


if __name__ == "__main__":
    main()
