"""Verify the WebGL gallery, three edits, input release, flights and backups."""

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


class Session:
    def __init__(self, browser, url, mobile, output, record):
        self.mobile = mobile
        self.output = output
        self.frames = {}
        self.faults = []
        self.evidence = {}
        size = {"width": 390, "height": 844} if mobile else {"width": 1200, "height": 750}
        self.page = browser.new_page(
            viewport=size, has_touch=mobile, is_mobile=mobile, reduced_motion="reduce",
            record_video_dir=output if record else None,
            record_video_size=size if record else None,
        )
        self.page.on("pageerror", lambda error: self.faults.append(str(error)))
        self.page.on("console", self.console)
        self.page.set_default_timeout(30000)
        self.page.add_init_script("""
            document.addEventListener("kiteyard-frame", event => {
                window.rendered = event.detail;
            }, true);
        """)
        base = datetime.now(timezone.utc)
        self.page.clock.install(time=base)
        self.page.clock.pause_at(base + timedelta(seconds=1))
        self.page.goto(url + "?metrics")
        self.page.wait_for_selector("body[data-screen=lobby]")
        self.step()
        self.evidence["viewport"] = size
        self.evidence["renderer"] = self.page.evaluate("""()=>{
            const gl=document.querySelector("#sky").getContext("webgl2");
            const debug=gl.getExtension("WEBGL_debug_renderer_info");
            return debug ? gl.getParameter(debug.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
        }""")

    def console(self, message):
        if message.type == "error" or "GL_INVALID" in message.text:
            self.faults.append(message.text)

    def step(self, ms=48):
        self.page.clock.fast_forward(ms)

    def mark(self):
        return self.page.evaluate("window.rendered")

    def key(self, key):
        self.page.keyboard.press(key)
        self.step()

    def click(self, selector):
        node = self.page.locator(selector).first
        if self.mobile:
            node.tap()
        else:
            node.click()
        self.step()

    def act(self, name, index=None):
        prefix = "dialog " if self.page.locator("dialog[open]").count() else ""
        selector = prefix + f'[data-act="{name}"]:visible'
        if index is not None:
            selector += f'[data-v="{index}"]'
        self.click(selector)

    def browse_to(self, kind):
        """Page the mobile tray to a fully visible piece before tapping."""
        target = self.page.locator(f'[data-act="kit"][data-v="{kind}"]')
        for _ in range(self.page.locator("#palette button").count()):
            if target.evaluate("""button => {
                const b = button.getBoundingClientRect();
                const p = button.parentElement.getBoundingClientRect();
                return b.left >= p.left - 1 && b.right <= p.right + 1 &&
                    button.contains(document.elementFromPoint(b.x+b.width/2,b.y+b.height/2));
            }"""):
                return
            self.act("browse")
        raise AssertionError(f"Piece {kind} never came fully into view")

    def still(self, label):
        path = self.output / f"{label}.png"
        data = self.page.screenshot(path=path)
        assert len(data) > 15000, label
        self.frames[label] = sha256(data).hexdigest()
        print(f"Captured {label}", flush=True)

    def point(self, x, z, height=0):
        # Project a real grid position using the public diagnostic view.
        # All editing actions continue to go through mouse or touch events.
        view = self.mark()["view"]
        delta = [v - p for v, p in zip([x, height, z], view["eye"])]
        def dot(axis):
            return sum(v * d for v, d in zip(view[axis], delta))
        depth = dot("ahead")
        w, h = self.page.viewport_size.values()
        u = (1 + dot("across") * view["lens"][0] / depth) * w / 2
        v = (1 - dot("above") * view["lens"][1] / depth) * h / 2
        assert self.page.evaluate(
            "([x,y])=>document.elementFromPoint(x,y).id === 'sky'", [u, v]
        ), f"Grid point {x}, {z} obscured at {u}, {v}"
        if self.mobile:
            self.page.touchscreen.tap(u, v)
        else:
            self.page.mouse.click(u, v)
        self.step()

    def build(self):
        self.still("01-gallery")
        self.act("play")
        self.still("02-course")
        self.act("pause")
        self.act("home")
        self.act("create")
        self.page.locator('input[name="name"]').fill("Sail Club")
        self.page.locator("#new-theme").select_option("1")
        self.click("#new-form button[type=submit]")
        assert self.mark()["count"] == 2
        assert self.page.inner_text("#edit-name") == "Sail Club"
        assert self.page.locator("#theme").input_value() == "1"
        self.still("03-blank")
        placed = []
        for n, (kind, x) in enumerate([(0,-6),(1,6),(3,0)], start=3):
            self.act("kit", kind)
            self.point(x,0)
            info = self.mark()
            assert info["count"] == n and info["revision"] == n-2, info
            placed.append({"kind":kind,"x":x,"z":0,"total":n,"revision":info["revision"]})
            self.still(f"0{n+1}-platform")
        self.evidence["edits"] = placed
        self.point(0,0)
        assert self.mark()["revision"] == 3
        self.act("undo")
        assert self.mark()["count"] == 4
        self.act("redo")
        assert self.mark()["count"] == 5
        self.act("tool","select")
        self.point(0,0)
        if self.mobile:
            self.act("props")
        self.click("#ribbon")
        self.act("paint",5)
        self.still("07-inspector")
        if self.mobile:
            self.act("props")
        self.act("file")
        with self.page.expect_download() as download:
            self.act("download")
        self.backup = download.value.path().read_bytes()
        assert self.backup[:5] == b"KITE\x01"
        self.act("close")
        self.act("test")
        assert self.mark()["mode"] == 1
        self.still("08-practice")

    def held_key(self):
        p = self.page
        p.keyboard.down("w")
        self.step(200)
        before = self.mark()
        assert before["speed"][2] < -7
        self.act("pause")
        paused = self.mark()
        self.step(1100)
        assert self.mark()["seconds"] == paused["seconds"]
        self.still("09-paused")
        self.act("close")
        self.step(200)
        after = self.mark()
        self.step(200)
        self.step(200)
        settled = self.mark()
        assert after["speed"] == settled["speed"] == [0,0,0]
        assert after["position"] == settled["position"]
        assert settled["seconds"] > after["seconds"]
        p.keyboard.up("w")
        self.evidence["held_w"] = {
            key: {field: obj[field] for field in ["seconds","position","speed"]}
            for key,obj in [("before",before),("paused",paused),("resumed",after),("settled",settled)]
        }
        self.act("pause")
        self.act("restart")

    def fly(self):
        p = self.page
        for i in range(2):
            p.keyboard.down("w")
            self.step(190)
            p.keyboard.down("Space")
            for _ in range(3):
                self.step(200)
            if i==0:
                self.still("10-glide")
            p.keyboard.up("w")
            for _ in range(4):
                self.step(200)
            p.keyboard.up("Space")
            self.step()
            info = self.mark()
            assert info["flags"] == 1 and info["ribbons"] == 1, info
            if i==0:
                self.still("11-flag")
        for _ in range(6):
            self.step(200)
        assert "complete" in p.inner_text("#dialog h2").lower()
        self.still("12-complete")
        self.act("back-edit")
        assert self.mark()["count"] == 5

    def reload(self):
        p = self.page
        self.act("home")
        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.act("library")
        assert "Sail Club" in p.inner_text("#dialog")
        self.still("13-library")
        self.act("edit-world")
        assert self.mark()["count"] == 5
        self.act("home")
        self.act("create")
        for data in (self.backup[:-1],self.backup):
            with p.expect_file_chooser() as chooser:
                self.act("upload")
            chooser.value.set_files({
                "name":"Sail Club.kite","mimeType":"application/octet-stream","buffer":data
            })
            if len(data) < len(self.backup):
                p.wait_for_selector("#warning:not(:empty)")
                assert "Damaged" in p.inner_text("#warning")
        p.wait_for_selector("body[data-screen=builder]")
        self.step()
        assert self.mark()["count"]==5
        if self.mobile:
            p.set_viewport_size({"width":844,"height":390})
            self.step()
        self.still("14-imported")

    def finish(self):
        assert not self.faults, self.faults
        assert len(set(self.frames.values())) == len(self.frames)
        video = self.page.video
        self.page.context.close()
        if video:
            video.save_as(self.output / "play.webm")
            video.delete()
        self.evidence["frames"]=self.frames
        (self.output / "journey.json").write_text(json.dumps(self.evidence,indent=2)+"\n")


def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,default=APP.parents[1]/"checkpoints"/"openplay-browser")
    parser.add_argument("--record",action="store_true")
    args=parser.parse_args()
    if not (APP/"dist"/"kiteyard.wasm").is_file():
        raise SystemExit("Run make build first.")
    server=host()
    try:
        with sync_playwright() as playwright:
            browser=playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            for mobile in [False,True]:
                out=args.out.resolve()/("touch" if mobile else "desktop")
                out.mkdir(parents=True,exist_ok=True)
                session=Session(browser,f"http://127.0.0.1:{server.server_port}/",mobile,out,args.record)
                try:
                    session.build()
                    session.held_key()
                    session.fly()
                    session.reload()
                    session.finish()
                except Exception:
                    session.still("failure")
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Both desktop and touch journeys passed.")


if __name__=="__main__":
    main()
