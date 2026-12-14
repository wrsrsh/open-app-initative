"""Upgrade a v4 offline valley to a garden at the same URL and in a new slot."""

import argparse
from base64 import b64decode
from hashlib import sha256
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

from playwright.sync_api import sync_playwright

from garden import Gardener
from pins import Cartographer
from play import APP

# Use a disposable player build, including the real embedded Wasm module.
sys.path.insert(0, str(APP.parents[1]/"scripts"/"games"))
from check import Offline
from package import GAMES, standalone
sys.path.pop(0)


class Arrival(Gardener):
    def current_save(self):
        data=self.page.evaluate("JSON.parse(localStorage['duskvale.v1.save0']).data")
        return b64decode(data)

    def download(self, version):
        self.button("pause")
        with self.page.expect_download() as capture:
            self.button("export")
        data=capture.value.path().read_bytes()
        assert data[:5]==b"DUSK"+bytes([version])
        assert self.current_save()==data
        return data

    def old_journal(self):
        p=self.page
        self.touch=p.context.new_cdp_session(p)
        self.observe()
        self.button("enter")
        self.button("map")
        self.button("pins")
        self.button("pin-here")
        Cartographer.name(self,"Meadow 🍃")
        self.button("close")
        self.button("bag")
        self.button("plans")
        self.button("design",0)
        self.control("#construct")
        self.control("#construct")
        self.button("map")
        self.button("wildlife")
        self.button("wild-walk",0)
        self.step()
        if self.shown("approach"):
            self.hold_until_hidden("approach","w")
        self.control("#trail-camera")
        self.control("#sighting")
        self.control("#leave-studio")
        self.still("01-v4-moth")
        assert p.inner_text(".sightings")=="1 / 4"
        note=p.locator(".animal-card small").first.inner_text()
        self.button("close")
        self.button("map")
        self.button("travel",0)
        backup=self.download(4)
        self.still("02-previous")
        self.touch.detach()
        return note,backup

    def new_journal(self, note, backup):
        p=self.page
        url=p.url
        p.reload()
        p.wait_for_selector("body[data-screen=title]")
        assert p.url==url and self.current_save()==backup
        self.observe()
        self.button("enter")
        assert self.sample()["built"]==13
        assert self.sample()["observed"]==1
        assert "Meadow 🍃" in p.inner_text("#pin-title")
        self.garden()
        self.build(5)
        self.button("plant",0)
        self.check("Amber poppy","Sprout")
        assert self.current_save()[:5]==b"DUSK\x05"
        self.still("03-planted")
        self.wake()
        self.garden()
        self.check("Amber poppy","Bud")
        self.still("04-bud")
        self.resume(0)
        self.check("Amber poppy","Bud")
        self.wake()
        assert self.sample()["observed"]==1
        later=self.download(5)
        self.button("title")
        self.button("worlds")
        self.button("new",1)
        self.import_file(later)
        p.wait_for_selector("body[data-screen=play]")
        self.step()
        assert "Meadow 🍃" in p.inner_text("#pin-title")
        assert self.sample()["built"]==23
        self.button("map")
        assert p.locator('[data-action="haven"]').count()==1
        self.button("wildlife")
        assert p.locator(".animal-card small").first.inner_text()==note
        self.still("05-recovered")
        self.button("close")
        self.garden()
        self.check("Amber poppy","In bloom")
        self.still("06-bloom")
        self.button("harvest")
        assert self.sample()["items"][10]==3
        self.still("07-harvest")
        assert self.current_save()==later
        return later


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("previous",type=Path,help="Path to the previous Duskvale.html with the wildlife journal")
    parser.add_argument("--out",type=Path,default=APP.parents[1]/"checkpoints"/"openvoxel-garden-upgrade")
    parser.add_argument("--record",action="store_true")
    args=parser.parse_args()
    out=args.out.resolve()
    shots=out/"touch"
    shots.mkdir(parents=True,exist_ok=True)
    old=args.previous.read_bytes()
    current=standalone("Duskvale",*GAMES["Duskvale"])
    assert current!=old, "Choose an earlier build"
    with TemporaryDirectory(dir=out) as temp,sync_playwright() as playwright:
        document=Path(temp)/"Duskvale.html"
        document.write_bytes(old)
        chromium=playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
        try:
            browser=Offline(chromium)
            game=Arrival(browser,document.as_uri()+"?metrics",shots,True,args.record)
            game.page.set_default_timeout(9000)
            try:
                note,backup=game.old_journal()
                document.write_bytes(current)
                later=game.new_journal(note,backup)
                frames=game.finish("migration")
            except Exception:
                if not game.page.is_closed():
                    game.page.screenshot(path=shots/"failure.png")
                print(game.errors)
                raise
            assert not browser.unexpected,browser.unexpected
            report={"previous":sha256(old).hexdigest(),"current":sha256(current).hexdigest(),
                    "v4":sha256(backup).hexdigest(),"v5":sha256(later).hexdigest(),
                    "bytes":[len(backup),len(later)],"note":note,"pin":"Meadow 🍃",
                    "unexpected_requests":browser.unexpected,"captures":frames}
            (out/"journey.json").write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n")
            print("Offline notebook, haven, pin, bud, reload and portable harvest passed.")
        finally:
            chromium.close()


if __name__=="__main__":
    main()
