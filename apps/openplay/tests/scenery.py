"""Build with animated decorations on desktop and touch. Check undo and export."""

import argparse
from hashlib import sha256
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, host
from scenarios import Scenarios


class Festival(Scenarios):
    def build(self):
        self.new_yard("Wind Festival")
        if self.mobile:
            # The number of pages depends on screen width and available parts.
            # Every button must come fully into reach before the tray wraps.
            visible = set()
            offsets = []
            platforms = {0, 1, 2, 3, 4, 5, 6, 12, 13, 14, 15}
            for _ in range(len(platforms)):
                self.act("browse")
                x, buttons = self.page.eval_on_selector("#palette", """p => {
                    const {left, right} = p.getBoundingClientRect();
                    return [p.scrollLeft, [...p.children].filter(button => {
                        const r = button.getBoundingClientRect();
                        return r.left >= left - 1 && r.right <= right + 1;
                    }).map(button => Number(button.dataset.v))];
                }""")
                visible.update(buttons)
                if not x:
                    break
                assert not offsets or offsets[-1] < x
                offsets.append(x)
            assert offsets and not x
            assert visible == platforms, visible
        self.act("kit", 3)
        self.point(0,0)
        self.act("shelf")
        if self.mobile:
            self.act("zoom-out")
        self.still("01-scenery-kit")
        entries = []
        for kind, x, z in [(9,-6,2), (10,6,-3), (11,-6,-5)]:
            self.act("kit",kind)
            self.point(x,z)
            item = self.mark()["selection"]
            assert item and (item["kind"],item["x"],item["z"]) == (kind,x,z), self.mark()
            entries.append(item)
        self.still("02-three-props")
        self.act("tool","select")
        self.point(6,-3)
        assert self.mark()["selection"] == entries[1]
        if self.mobile:
            self.act("props")
        assert not self.page.locator("#ribbon").count()
        self.act("paint",2)
        self.act("rotate")
        self.act("dimension","w+")
        self.act("dimension","h+")
        self.act("dimension","h+")
        self.still("03-edit-koi")
        item = self.mark()["selection"]
        assert [item[k] for k in ("w","d","h","turn","ink")] == [4,6,2,1,2]
        self.act("duplicate")
        copy = self.mark()["selection"]
        assert self.mark()["count"] == 7 and copy["kind"] == 10
        self.act("delete")
        assert self.mark()["count"] == 6
        self.act("undo")
        assert self.mark()["count"] == 7 and self.mark()["selection"] == copy
        self.act("redo")
        assert self.mark()["count"] == 6
        self.act("undo")
        self.act("paint",3)
        assert self.page.locator('[data-act="redo"]').is_disabled()
        if self.mobile:
            self.act("props")
        self.act("shelf")
        self.act("fit")
        self.still("04-recovered-and-repainted")
        source = self.export()
        self.act("test")
        self.still("05-test-flight")
        self.act("back-edit")
        assert self.mark()["count"] == 7
        self.still("06-back-to-builder")
        self.act("home")
        self.page.reload()
        self.page.wait_for_selector("body[data-screen=lobby]")
        self.act("library")
        self.act("edit-world")
        assert self.mark()["count"] == 7
        restored = self.export()
        assert source == restored
        self.still("07-reopened")
        self.evidence["first_placements"] = entries
        self.evidence["edited_koi"] = item
        self.evidence["restored_sha256"] = sha256(restored).hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out",type=Path,default=APP.parents[1]/"checkpoints"/"openplay-scenery")
    parser.add_argument("--record",action="store_true")
    args = parser.parse_args()
    if not (APP/"dist"/"kiteyard.wasm").is_file():
        raise SystemExit("Run make build first.")
    server = host()
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            url = f"http://127.0.0.1:{server.server_port}/"
            for mobile in [False,True]:
                out = args.out.resolve()/("touch" if mobile else "desktop")
                out.mkdir(parents=True,exist_ok=True)
                session = Festival(browser,url,mobile,out,args.record)
                try:
                    session.build()
                    session.finish()
                except Exception:
                    session.still("failure")
                    print(session.mark())
                    raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("Both scenic yards verified.")


if __name__ == "__main__":
    main()
