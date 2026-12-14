"""Build usable structures with real gestures and move a plan between valleys."""

import argparse
from hashlib import sha256
import json
from pathlib import Path

from playwright.sync_api import sync_playwright

from controller import PAD, Ranger
from planner import Builder
from play import APP, host

GATE = "Sparrow gate"


class Drafter(Builder, Ranger):
    def shelf(self):
        self.journal()
        self.button("bench")
        self.view("shelf")

    def view(self, name):
        p = self.page
        assert not self.errors, self.errors
        assert p.locator("dialog[open]").count() == 1
        assert p.locator("#desk[open]").get_attribute("data-view") == name
        assert p.evaluate("desk.scrollWidth <= desk.clientWidth + 1")

    def draw(self, action, value=None):
        selector = f'button[data-draw="{action}"]'
        if value is not None:
            selector += f'[data-index="{value}"]'
        node = self.page.locator(selector)
        assert node.is_enabled(), (action, value)
        if self.mobile:
            node.tap()
        else:
            node.click()
        self.step()
        assert not self.errors, self.errors

    def amount(self, n):
        p = self.page
        self.view("editor")
        assert p.inner_text("#amount") == f"{n} / 128 blocks", p.inner_text("#amount")
        # Every occupied square must actually show its pigment, even on
        # alternate checkerboard cells and with the contrast option enabled.
        assert p.evaluate("""() => [...document.querySelectorAll('[data-paint=ink]')].every(b=>{
            const value=b.style.getPropertyValue("--pigment").slice(1);
            const rgb=value.match(/../g).map(x=>parseInt(x,16)).join(", ");
            return getComputedStyle(b).backgroundColor === "rgb("+rgb+")";
        })""")
        assert p.locator("#scale-model svg g").count() == n

    def rename(self, name):
        field = self.page.locator("#drawing-title")
        field.fill(name)
        if self.mobile:
            self.page.locator("#amount").tap()
            self.step()
        else:
            self.key("Enter")
        assert field.input_value() == name

    def stroke(self, *indices, cancel=False):
        p = self.page
        p.locator("#square-board").scroll_into_view_if_needed()
        for i, cell in enumerate(indices):
            box = p.locator(f'[data-tile="{cell}"]').bounding_box()
            x, y = (box[k] + box[axis]/2 for k, axis in [("x", "width"), ("y", "height")])
            if self.mobile:
                self.contact("touchMove" if i else "touchStart", x, y)
            else:
                p.mouse.move(x, y)
                if not i:
                    p.mouse.down()
            self.step()
        if self.mobile:
            self.contact("touchCancel" if cancel else "touchEnd")
        else:
            p.mouse.up()
        self.step()

    def download(self, name):
        with self.page.expect_download() as capture:
            self.draw("download")
        assert capture.value.suggested_filename == name + ".vplan"
        data = capture.value.path().read_bytes()
        assert data[:5] == b"VALE\x01"
        assert data[6:6+data[5]].decode() == name
        return data

    def upload(self, data, valid):
        with self.page.expect_file_chooser() as chooser:
            self.draw("import")
        chooser.value.set_files({
            "name": "Gate.vplan", "mimeType": "application/octet-stream", "buffer": data
        })
        if valid:
            self.page.wait_for_selector("#square-board")
            self.view("editor")
        else:
            self.page.wait_for_selector("#sheet-notice.notice")
            self.view("shelf")
            assert "damaged" in self.page.inner_text("#sheet-notice")
        self.step()

    def back_to_camp(self):
        self.draw("back")
        self.view("shelf")
        self.draw("back")
        self.button("close")

    def reload(self):
        self.page.reload()
        self.page.wait_for_selector("body[data-screen=title]")
        self.observe()
        self.button("enter")

    def spent(self, initial, expected):
        result = self.sample()
        assert result["built"] - initial["built"] == sum(expected.values())
        delta = {i: a-b for i, (a, b) in enumerate(zip(initial["items"], result["items"])) if a != b}
        assert delta == expected, delta
        return delta

    def desktop(self):
        p = self.page
        self.observe()
        self.button("enter")
        initial = self.sample()
        self.shelf()
        assert p.locator("[data-draw=template]:disabled").count() == 2
        self.still("01-shelf")
        self.draw("trace")
        assert "Face one" in p.inner_text("#sheet-notice")
        self.draw("template", 0)
        self.rename(GATE)
        self.amount(13)
        self.draw("level", 4)
        self.draw("ink", 11)
        self.stroke(22, 26)
        self.amount(15)
        self.key("e")
        self.draw("repeat")
        self.amount(20)
        self.key("Control+z")
        self.amount(15)
        self.key("Control+Shift+z")
        self.amount(20)
        self.key("x")
        self.key("g")
        self.key("Space")
        self.amount(19)
        self.key("ArrowLeft")
        self.key("ArrowLeft")
        self.key("ArrowLeft")
        self.key("ArrowLeft")
        self.key("Space")
        self.amount(18)
        self.key("e")
        self.key("d")
        self.draw("ink", 9)
        self.key("g")
        self.key("ArrowRight")
        self.key("ArrowRight")
        self.key("Space")
        self.amount(19)
        self.still("02-finial")
        self.draw("spin")
        self.draw("level", 4)
        self.still("03-roof")
        self.draw("help")
        self.view("help")
        self.key("Escape")
        self.amount(19)
        gate = self.download(GATE)
        self.draw("copy")
        assert p.locator("[data-draw=undo]").is_disabled()
        self.draw("clear")
        self.amount(14)
        self.draw("back")
        self.draw("remove", 1)
        self.view("remove")
        self.still("04-remove")
        self.draw("back")
        assert p.locator(".shelf-item").count() == 2
        self.draw("remove", 1)
        self.draw("delete")
        assert p.locator(".shelf-item").count() == 1
        self.upload(gate[:-1], False)
        self.still("05-damaged")
        self.upload(gate + bytes(256), False)
        assert p.locator(".shelf-item").count() == 1
        self.draw("load", 0)
        assert self.download(GATE) == gate
        self.draw("try")
        self.check("Ready")
        assert p.inner_text("#site-name") == GATE
        assert "Clay tiles 8" in p.inner_text("#site-bill")
        self.still("06-proposal")
        for _ in range(4):
            self.plan("down", "ArrowDown")
        self.check("Move the plan away")
        self.plan("center")
        self.plan("confirm", "Enter")
        self.check("Built · haven on the map")
        self.plan("next", "e")
        self.still("07-built")
        self.plan("undo", "Backspace")
        self.check("Ready")
        self.plan("close", "Escape")
        self.amount(19)
        self.back_to_camp()
        self.spent(initial, {})
        self.shelf()
        self.draw("load", 0)
        self.draw("try")
        self.plan("confirm", "Enter")
        self.plan("confirm", "Enter")
        bill = self.spent(initial, {3: 2, 4: 4, 7: 1, 8: 2, 9: 2, 11: 8})
        self.press_for("ArrowLeft", 95)
        target = self.sample()
        assert target["focus"] == [71, 19, 108] and target["target"] == 4
        self.still("08-aim")
        self.shelf()
        self.draw("trace")
        self.amount(19)
        self.still("09-traced")
        traced = self.download("Traced build")
        assert gate[6+gate[5]:-4] == traced[6+traced[5]:-4]
        self.draw("try")
        self.check("Missing materials")
        self.plan("close")
        self.back_to_camp()
        self.travel()
        self.still("10-haven")
        self.reload()
        self.spent(initial, bill)
        self.shelf()
        assert p.locator(".shelf-item").count() == 2
        self.still("11-restored")
        self.draw("load", 0)
        assert gate == self.download(GATE)
        self.back_to_camp()
        self.title()
        valley = self.create(1, 7099, "East bank", free=True)
        self.shelf()
        assert p.locator("[data-draw=template]:enabled").count() == 6
        assert p.locator(".shelf-item").count() == 2
        self.draw("remove", 1)
        self.draw("delete")
        self.upload(gate, True)
        self.amount(19)
        assert p.inner_text("#stock") == "Unlimited"
        self.draw("try")
        self.plan("turn")
        self.plan("confirm")
        self.still("12-second-valley")
        self.plan("confirm")
        assert self.sample()["built"] == valley["built"] + 19
        assert self.sample()["items"] == valley["items"]
        return {
            "cost": bill, "aimed": target["focus"], "traceSameBlocks": True,
            "seeds": [initial["seed"], valley["seed"]], "drawingSHA256": sha256(gate).hexdigest()
        }

    def on_touch(self):
        p = self.page
        self.observe()
        self.touch = p.context.new_cdp_session(p)
        self.button("enter")
        initial = self.sample()
        self.shelf()
        self.draw("new")
        self.rename("Bell porch")
        self.amount(0)
        assert p.locator("[data-draw=try]").is_disabled()
        self.stroke(0, 48, cancel=True)
        self.amount(0)
        self.stroke(0, 48)
        self.amount(7)
        assert p.locator('[data-tile="48"][data-paint=ink]').count() == 1
        self.still("01-stroke")
        self.draw("undo")
        self.amount(0)
        self.draw("redo")
        self.amount(7)
        self.draw("clear")
        self.draw("brush", 1)
        self.stroke(48)
        self.amount(49)
        self.draw("level", 1)
        self.draw("repeat")
        self.amount(98)
        self.draw("level", 2)
        self.draw("repeat")
        self.amount(98)
        assert "at most 128" in p.inner_text("#sheet-notice")
        self.still("02-limit")
        self.draw("level", 1)
        self.draw("clear")
        self.draw("level", 0)
        self.draw("clear")
        self.draw("brush", 0)
        self.amount(0)
        self.draw("ink", 11)
        self.stroke(16, 18, 32, 30, 16)
        self.amount(8)
        self.draw("ink", 3)
        self.draw("brush", 1)
        self.stroke(24)
        self.amount(9)
        self.draw("brush", 0)
        self.draw("ink", 7)
        for cell in [17, 23, 25, 31]:
            self.stroke(cell)
        self.stroke(37, 39)
        self.amount(12)
        self.draw("turn")
        self.draw("mirror")
        self.still("03-transform")
        self.draw("undo")
        self.draw("undo")
        assert p.locator('[data-tile="37"][data-paint=ink]').count() == 1
        assert p.inner_text("#stock") == "7 used · 16 in bag"
        self.still("04-footing")
        self.draw("level", 1)
        assert p.locator('[data-paint="below"]').count() == 12
        self.draw("ink", 8)
        self.stroke(37)
        self.stroke(39)
        self.draw("ink", 9)
        self.stroke(25)
        self.amount(15)
        self.still("05-lamp")
        saved = self.download("Bell porch")
        self.draw("try")
        self.check("Ready")
        self.plan("next")
        self.still("06-preview")
        self.plan("confirm")
        self.check("Built · garden bed")
        self.plan("next")
        self.still("07-built")
        self.plan("confirm")
        bill = self.spent(initial, {3: 1, 7: 7, 8: 2, 9: 1, 11: 4})
        self.button("map")
        self.button("garden")
        assert p.locator(".seed").count() == 3
        self.button("plant", 1)
        assert "Glass bells" in p.inner_text(".garden-card")
        self.still("08-seed")
        self.button("close")
        self.reload()
        self.button("map")
        self.button("garden")
        assert "Glass bells" in p.inner_text(".garden-card")
        assert "Sprout" in p.inner_text(".garden-card")
        self.button("close")
        self.shelf()
        self.draw("load", 0)
        assert saved == self.download("Bell porch")
        assert p.locator("[data-draw=undo]").is_disabled()
        self.draw("copy")
        self.rename("Bell porch II")
        self.draw("back")
        assert p.locator(".shelf-item").count() == 2
        self.still("09-shelf")
        self.touch.detach()
        return {
            "cost": bill, "plantAfterReload": "Glass bells",
            "drawingSHA256": sha256(saved).hexdigest(), "strokeCells": 7
        }

    def controller(self):
        p = self.page
        self.observe()
        p.evaluate(PAD.read_text())
        self.button("settings")
        p.locator("#contrast").click()
        self.button("close")
        self.tap(9)
        self.tap(12)
        self.choose("[data-action=bench]")
        self.view("shelf")
        assert p.evaluate("document.activeElement.matches('[data-draw=new]')")
        self.tap(0)
        self.tap(0)
        self.tap(15)
        self.tap(0)
        self.amount(2)
        self.tap(5)
        self.tap(7)
        self.tap(0)
        self.amount(3)
        self.tap(2)
        self.amount(2)
        self.tap(8)
        self.amount(3)
        self.tap(10)
        self.amount(2)
        self.tap(8)
        self.amount(3)
        self.tap(14)
        self.tap(0)
        self.amount(4)
        assert p.inner_text("#ink-name") == "Fir"
        assert p.locator('[data-mark="Fi"]').count() == 2
        self.still("01-contrast")
        self.tap(3)
        self.check("Ready")
        self.tap(0)
        self.check("Built")
        self.still("02-posts")
        self.tap(3)
        self.check("Ready")
        self.tap(1)
        self.amount(4)
        self.tap(1)
        assert p.evaluate("document.activeElement.matches('[data-draw=brush]')")
        self.tap(11)
        assert p.evaluate("document.activeElement.matches('[data-tile]')")
        self.tap(9)
        self.view("shelf")
        self.still("03-library")
        self.tap(1)
        assert p.inner_text("#tabs .active") == "Plans"
        self.tap(1)
        assert self.sample()["built"] == 0
        return {"device": "simulated standard mapping", "contrast": True, "refund": True}

    def compact(self):
        p = self.page
        self.observe()
        self.button("enter")
        p.evaluate("""() => {
            localStorage.setItem('duskvale.v1.drawing.0','bad copy');
            const save = Storage.prototype.setItem;
            Storage.prototype.setItem = function(key,value) {
                if(key.startsWith("duskvale.v1.drawing.")) throw Error("Storage full");
                return save.call(this,key,value);
            };
        }""")
        self.shelf()
        assert p.locator("[data-draw=load]:disabled").count() == 1
        self.draw("template", 0)
        assert "Storage unavailable" in p.inner_text("#sheet-notice")
        self.rename("W" * 24)
        self.amount(13)
        sizes = [(320, 568), (533, 320), (568, 320), (667, 375),
                 (844, 390), (768, 1024), (390, 844)]
        for w, h in sizes:
            p.set_viewport_size({"width": w, "height": h})
            self.step()
            self.view("editor")
            assert p.evaluate("""() => {
                const rect = desk.getBoundingClientRect();
                return [...desk.querySelectorAll("button")].every(el=>{
                    const b = el.getBoundingClientRect();
                    return b.left >= rect.left && b.right <= rect.right+1 &&
                         b.width>=25 && b.height>=25;
                });
            }"""), (w, h)
            if w > h:
                assert p.evaluate("desk.scrollHeight <= desk.clientHeight + 1"), (w, h)
            if w in [320, 568, 844, 768]:
                self.still(f"{w}-sheet")
            self.draw("try")
            self.check("Ready")
            self.plan("close")
            self.amount(13)
        self.rename("Pine shelter")
        assert p.inner_text("#storage-note") == "This tab only"
        saved = self.download("Pine shelter")
        for _ in range(6):
            self.draw("copy")
        self.rename("<b>test & shelter</b>")
        self.draw("back")
        assert p.locator(".shelf-item").count() == 8
        assert p.locator(".shelf-item b b").count() == 0
        assert len(set(p.locator(".shelf-item b").all_text_contents())) == 8
        assert p.locator("[data-draw=new]").is_disabled()
        self.draw("remove", 7)
        self.draw("back")
        self.draw("load", 1)
        assert saved == self.download("Pine shelter")
        self.draw("back")
        self.draw("remove", 1)
        self.draw("delete")
        self.upload(saved, True)
        self.amount(13)
        self.draw("back")
        assert p.locator(".shelf-item").count() == 8
        assert p.locator("[data-draw=load]:disabled").count() == 1
        self.still("full-shelf")
        self.reload()
        self.shelf()
        assert p.locator(".shelf-item").count() == 1
        self.upload(saved, True)
        assert p.inner_text("#storage-note") == "Saved"
        self.draw("back")
        self.draw("remove", 0)
        self.draw("delete")
        self.reload()
        self.shelf()
        self.draw("load", 1)
        assert saved == self.download("Pine shelter")
        return {"sizes": sizes, "slots": 8, "blockedStorageRecovered": True}


def main():
    parser = argparse.ArgumentParser()
    default = APP.parents[1] / "checkpoints" / "openvoxel-drawing"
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
            for name in ["desktop", "touch", "controller", "compact"]:
                path = out / name
                path.mkdir(exist_ok=True, parents=True)
                mobile = name in ("touch", "compact")
                run = Drafter(browser, url, path, mobile, args.record and name != "compact")
                try:
                    results[name] = getattr(run, "on_touch" if name == "touch" else name)()
                    results[name]["frames"] = run.finish("play")
                except Exception:
                    run.still("failure")
                    print(run.errors, run.sample())
                    raise
            browser.close()
            (out / "journey.json").write_text(json.dumps(results, indent=2) + "\n")
    finally:
        server.shutdown()
        server.server_close()
    print("Drawing, building, tracing and file transfers passed.")


if __name__ == "__main__":
    main()
