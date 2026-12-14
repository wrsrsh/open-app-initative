"""Check editor history, checkpoint recovery, personal records and portability."""

import argparse
from hashlib import sha256
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, Session, host


class Scenarios(Session):
    def new_yard(self, name, copy=False):
        self.act("create")
        self.page.locator('#new-form input[name="name"]').fill(name)
        if copy:
            self.page.locator("#template").select_option("2")
        self.click("#new-form button[type=submit]")
        assert self.page.inner_text("#edit-name") == name
        if not copy:
            assert self.mark()["count"] == 2

    def make_crossing(self, testing):
        self.new_yard("Bluebird Crossing")
        self.act("kit", 3)
        self.point(0, 0)
        self.act("tool", "select")
        self.point(0, 0)
        self.click("#ribbon")
        assert self.mark()["count"] == 3
        if testing:
            self.act("test")
        else:
            self.act("home")
            self.act("play")

    def editor(self):
        p = self.page
        self.new_yard("Trade Winds")
        self.act("kit", 6)
        self.point(-5, 0)
        self.act("tool", "select")
        self.point(-5, 0)
        assert self.mark()["selection"]["kind"] == 6
        self.still("01-boost")

        self.act("dimension", "w+")
        self.act("dimension", "w+")
        self.act("dimension", "h+")
        self.act("dimension", "h+")
        self.act("paint", 3)
        self.still("02-resize")
        assert p.locator("#inspector .adjust b").all_inner_texts() == ["6", "4", "1"]
        self.act("rotate")
        pad = self.mark()["selection"]
        assert [pad[k] for k in ("w", "d", "h", "turn", "ink")] == [4, 6, 2, 1, 3]
        assert p.locator("#inspector .adjust b").all_inner_texts() == ["4", "6", "1"]
        self.still("03-rotate")
        angles = [self.mark()["view"]["ahead"]]
        for i, (x, y) in enumerate([(800, 265), (700, 445)], 4):
            p.mouse.move(595, 350)
            p.mouse.down(button="right")
            p.mouse.move(x, y, steps=5)
            p.mouse.up(button="right")
            self.step()
            assert self.mark()["selection"] == pad
            self.still(f"0{i}-orbit")
            angles.append(self.mark()["view"]["ahead"])
        for i, a in enumerate(angles):
            for b in angles[:i]:
                assert sum((x-y)**2 for x, y in zip(a,b)) > .12
        self.evidence["angles"] = angles
        self.evidence["resized"] = pad
        self.act("fit")

        history = []
        def expect(label, count):
            state = self.mark()
            assert state["count"] == count, (label, state)
            history.append({"action": label, "count": count, "selection": state["selection"],
                            "revision": state["revision"]})
        self.act("duplicate")
        expect("duplicate", 4)
        middle = self.mark()["selection"]
        self.act("duplicate")
        expect("duplicate", 5)
        self.still("06-duplicates")
        self.point(middle["x"], middle["z"])
        assert self.mark()["selection"] == middle
        self.act("delete")
        expect("remove middle", 4)
        self.still("07-removed")
        self.act("undo")
        expect("restore middle", 5)
        assert self.mark()["selection"] == middle
        self.still("08-restored")
        self.key("Control+z")
        expect("undo second copy", 4)
        self.still("09-before-copy")
        self.act("redo")
        expect("redo second copy", 5)
        self.still("10-redone")

        self.act("undo")
        expect("undo second copy again", 4)
        assert p.locator('[data-act="redo"]').is_enabled()
        self.act("paint", 5)
        expect("paint instead", 4)
        assert self.mark()["selection"]["ink"] == 5
        assert p.locator('[data-act="redo"]').is_disabled()
        self.still("11-branch")
        self.evidence["history"] = history

    def glide(self):
        keyboard = self.page.keyboard
        keyboard.down("w")
        self.step(190)
        keyboard.down("Space")
        for _ in range(3):
            self.step(200)
        keyboard.up("w")
        for _ in range(4):
            self.step(200)
        keyboard.up("Space")
        self.step()

    def fall(self, label, falls):
        self.page.keyboard.down("d")
        for _ in range(4):
            self.step(180)
        self.page.keyboard.up("d")
        self.step(105)
        assert self.mark()["position"][1] < -.5
        self.still(label + "-fall")
        for _ in range(12):
            self.step(120)
            if self.mark()["falls"] == falls:
                break
        self.step(160)
        state = self.mark()
        assert state["falls"] == falls and state["ground"] == state["safe"]
        assert state["speed"] == [0,0,0]
        self.still(label + "-return")
        return {k: state[k] for k in ["safe", "flags", "falls", "position", "ribbons"]}

    def checkpoint(self):
        self.make_crossing(True)
        origin = self.mark()["position"]
        self.still("01-start")
        before = self.fall("02-before", 1)
        assert before["flags"] == 0 and before["position"] == origin
        self.glide()
        assert self.mark()["flags"] == 1
        self.still("03-flag")
        after = self.fall("04-after", 2)
        assert after["safe"] != before["safe"] and after["position"] == [0,0,0]
        assert after["flags"] == after["ribbons"] == 1
        self.glide()
        self.finish_modal()
        assert "2 returns" in self.page.inner_text("#dialog")
        self.still("05-finish")
        self.evidence["before_checkpoint"] = before
        self.evidence["after_checkpoint"] = after

    def finish_modal(self):
        for _ in range(7):
            if self.page.locator("#dialog[open]").count():
                break
            self.step(200)
        assert "Course complete" in self.page.inner_text("#dialog h2")
        assert self.mark()["complete"]

    def records(self):
        self.make_crossing(False)
        key = self.page.keyboard
        # Launch right at the front edge of the start, gliding above the
        # required flag and touching down at the finish without visiting it.
        key.down("w")
        self.step(200)
        self.step(195)
        key.down("Space")
        for _ in range(5):
            self.step(200)
        self.still("01-fly-over")
        for _ in range(3):
            self.step(160)
        key.up("Space")
        key.up("w")
        self.step(90)
        skipped = self.mark()
        assert skipped["position"][2] < -5 and skipped["ground"] >= 0, skipped
        assert skipped["flags"] == 0 and not skipped["complete"]
        assert "all the flags" in self.page.inner_text("#toast")
        self.still("02-locked")
        self.evidence["skipped"] = {k: skipped[k] for k in ["flags", "position", "ground", "complete"]}
        self.act("pause")
        self.act("home")
        assert not self.page.inner_text("#personal")
        attempts = []
        for i, (name, delay, new_best) in enumerate([
            ("first", 3, True), ("slower", 7, False), ("faster", 0, True)
        ], 3):
            self.act("play")
            self.glide()
            assert self.mark()["flags"] == 1
            for _ in range(delay):
                self.step(200)
            self.glide()
            self.finish_modal()
            score = self.page.inner_text(".score b")
            label = self.page.inner_text(".score small")
            assert (label == "New personal best") == new_best, label
            self.still(f"0{i}-{name}")
            seconds = self.mark()["seconds"]
            self.act("home")
            personal = self.page.inner_text("#personal")
            assert personal == (score if new_best else attempts[0]["score"])
            attempts.append({"name": name, "score": score, "best": personal, "seconds": seconds})
        assert attempts[1]["seconds"] > attempts[0]["seconds"] > attempts[2]["seconds"]
        self.evidence["attempts"] = attempts
        self.page.reload()
        self.page.wait_for_selector("body[data-screen=lobby]")
        self.act("library")
        self.act("pick")
        assert self.page.inner_text("#personal") == attempts[-1]["score"]
        self.still("06-record-reloaded")

    def export(self):
        self.act("file")
        with self.page.expect_download() as pending:
            self.act("download")
        data = pending.value.path().read_bytes()
        assert data.startswith(b"KITE\x01")
        self.act("close")
        return data

    def library(self):
        p = self.page
        self.new_yard("Harbor Loop")
        self.act("kit", 0)
        self.point(0,0)
        self.act("rename")
        p.locator('#rename-form input[name="name"]').fill("Harbor Lights")
        self.click("#rename-form button[type=submit]")
        assert p.inner_text("#edit-name") == "Harbor Lights"
        self.still("01-renamed")
        source = self.export()
        self.act("home")
        self.new_yard("Harbor Lights II", copy=True)
        assert self.mark()["count"] == 3
        self.act("kit", 1)
        self.point(6,0)
        assert self.mark()["count"] == 4
        self.still("02-copy")
        self.act("home")
        self.act("library")
        assert p.locator("#content .row b").all_inner_texts() == ["Harbor Lights II","Harbor Lights"]
        self.still("03-two-courses")
        self.act("remove")
        assert "Harbor Lights II" in p.inner_text("#content")
        self.still("04-delete-prompt")
        self.act("library")
        assert p.locator("#content .row").count() == 2
        self.click('#content .row:last-child [data-act="edit-world"]')
        assert self.mark()["count"] == 3 and p.inner_text("#edit-name") == "Harbor Lights"
        assert self.export() == source
        self.still("05-original-intact")
        self.evidence["portable_sha256"] = sha256(source).hexdigest()
        return source

    def imported(self, source):
        self.act("library")
        p = self.page
        assert not p.locator("#content .row").count()
        for bad in (True, False):
            with p.expect_file_chooser() as picker:
                self.act("upload")
            picker.value.set_files({
                "name":"Harbor Lights.kite", "mimeType":"application/octet-stream",
                "buffer":source[:-3] if bad else source
            })
            if bad:
                p.wait_for_selector("#warning:not(:empty)")
                assert "Damaged" in p.inner_text("#warning")
                assert not p.locator("#content .row").count()
                self.still("01-bad-file")
        p.wait_for_selector("body[data-screen=builder]")
        self.step()
        assert self.mark()["count"] == 3
        assert p.inner_text("#edit-name") == "Harbor Lights"
        self.still("02-imported")
        restored = self.export()
        assert restored == source
        self.evidence["restored_sha256"] = sha256(restored).hexdigest()
        self.act("home")
        p.reload()
        p.wait_for_selector("body[data-screen=lobby]")
        self.act("library")
        assert p.locator("#content .row b").all_inner_texts() == ["Harbor Lights"]
        self.still("03-persisted")


def main():
    cases = ["editor", "checkpoint", "records", "library"]
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1]/"checkpoints"/"openplay-scenarios")
    parser.add_argument("--record", action="store_true")
    parser.add_argument("--case", choices=cases, action="append")
    args = parser.parse_args()
    if not (APP/"dist"/"kiteyard.wasm").is_file():
        raise SystemExit("Run make build first.")
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/"

            def play(case, *values):
                print(f"Running {case}", flush=True)
                folder = args.out.resolve()/case
                folder.mkdir(exist_ok=True, parents=True)
                session = Scenarios(browser, url, case == "imported", folder, args.record)
                try:
                    result = getattr(session, case)(*values)
                    session.finish()
                    return result
                except Exception:
                    session.still("failure")
                    raise

            for case in args.case or cases:
                data = play(case)
                if case == "library":
                    play("imported", data)
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("All selected scenarios passed.")


if __name__ == "__main__":
    main()
