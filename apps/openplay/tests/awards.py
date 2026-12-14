"""Earn all three pilot outfits through real play and retain them on reload."""

import argparse
from pathlib import Path

from playwright.sync_api import sync_playwright

from play import APP, host
from routes import Routes
from school import School


def records(browser, url):
    """Exercise old and new record formats in a separate disposable profile."""
    page = browser.new_page()
    page.goto(url + "storage.js")
    data = page.evaluate("""async()=>{
        const store=await import("./storage.js");
        const {pilotLog}=await import("./pilot.js");
        const {createEngine}=await import("./engine.js");
        const engine=await createEngine();
        engine.open(0,0);
        const key=store.signature(engine);
        store.write("best."+key,{seconds:12,bestRibbons:3,fewestFalls:0,path:"AQ=="});
        const legacy=pilotLog(engine);
        const flight=(seconds,collected,falls)=>store.complete(key,
          {seconds,collected,falls,ribbons:3},{trace:()=>new Uint8Array([seconds])}).data;
        const path=o=>store.unpack(o.path)[0];
        const partial=flight(11,3,1),clear=flight(10,2,0);
        const seal=flight(15,3,0),record=flight(9,1,2);
        const current=pilotLog(engine);
        return {
          legacy:[legacy.finished(),legacy.clean()],
          separate:[partial.clean,clear.clean],
          slower:[seal.clean,seal.seconds,path(seal)],
          faster:[record.clean,record.seconds,path(record)],
          current:[current.finished(),current.clean()]
        };
    }""")
    page.context.close()
    assert data == {
        "legacy": [1, 0], "separate": [False, False],
        "slower": [True, 10, 10], "faster": [True, 9, 9], "current": [1, 1],
    }, data
    return data


def wardrobe(page, rewards):
    names = page.locator(".livery span").evaluate_all(
        "labels => labels.map(node => node.firstChild.nodeValue)"
    )
    assert names == [
        "Coral", "Mint", "Orchid", "Marigold", "Bluebird", "Firefly",
        "Starlight", "Pinwheel", "Moonbeam", "Clockwork", "Beacon",
    ], names
    assert page.locator(".livery").count() == len(names)
    active = {0, 1, 2, 3, *rewards}
    for i, name in enumerate(names):
        node = page.locator(f'.livery[data-v="{i}"]')
        assert node.is_enabled() == (i in active), name


class Awards(School, Routes):
    def rewards(self, available):
        wardrobe(self.page, range(4, 4+available))

    def reload(self, outfit):
        self.page.reload()
        self.page.wait_for_selector("body[data-screen=lobby]")
        self.step()
        assert self.mark()["outfit"] == outfit
        assert self.page.locator("#school.passed").count() == 1

    def visible_card(self):
        selected = self.page.locator('#cards [aria-pressed="true"]').bounding_box()
        track = self.page.locator("#cards").bounding_box()
        assert selected["x"] >= track["x"] - 1
        assert selected["x"] + selected["width"] <= track["x"] + track["width"] + 1

    def logbook(self):
        self.visible_card()
        self.act("logbook")
        assert self.page.locator(".flight-row").count() == 4
        assert self.page.locator(".flight-row time").count() == 4
        assert self.page.locator(".postcard i").count() == 4
        assert self.page.locator("#cards .clean").count() == 4
        rows = self.page.locator(".flight-row").all_inner_texts()
        assert all("3/3 ribbons" in row and "Clean flight" in row for row in rows)
        return rows

    def run(self):
        self.act("outfit")
        self.rewards(0)
        self.still("00-locked")
        self.act("close")
        School.run(self)
        self.act("outfit")
        self.rewards(1)
        self.still("09-bluebird-unlocked")
        self.act("suit", 4)
        assert self.mark()["outfit"] == 4
        self.still("10-bluebird")
        self.reload(4)

        Routes.run(self)
        self.evidence["logbook"] = self.logbook()
        self.still("5-01-gold-seals")
        self.act("outfit")
        self.rewards(3)
        self.still("5-02-all-colors")
        self.act("suit", 5)
        self.act("close")
        assert self.mark()["outfit"] == 5
        self.still("5-03-firefly")
        self.act("outfit")
        self.act("suit", 6)
        assert self.mark()["outfit"] == 6
        self.still("5-04-starlight")

        self.reload(6)
        assert self.logbook() == self.evidence["logbook"]
        self.act("trail", 1)
        assert self.page.inner_text("#course-name") == "Paper Peaks"
        self.visible_card()
        self.still("5-05-saved")
        self.evidence["unlocked"] = ["Bluebird", "Firefly", "Starlight"]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=APP.parents[1] / "checkpoints" / "openplay-awards")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve() / "touch"
    out.mkdir(exist_ok=True, parents=True)
    server = host()
    url = f"http://127.0.0.1:{server.server_port}/"
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
            report = records(browser, url)
            session = Awards(browser, url, True, out, args.record)
            session.evidence["record_format"] = report
            try:
                session.run()
                session.finish()
            except Exception:
                session.still("failure")
                raise
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
    print("All flight rewards earned and restored.")


if __name__ == "__main__":
    main()
