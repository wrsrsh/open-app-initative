"""Verify the archive, then play isolated copies of both HTML files offline."""

import argparse
from hashlib import sha256
from http.client import HTTPConnection
from http.server import ThreadingHTTPServer
from importlib.util import module_from_spec, spec_from_file_location
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread
from urllib.parse import urlsplit
from zipfile import ZipFile

from playwright.sync_api import sync_playwright

from package import ARCHIVE, GAMES, ROOT, checksums, external_reference


def module(name, path):
    spec = spec_from_file_location(name, path)
    loaded = module_from_spec(spec)
    spec.loader.exec_module(loaded)
    return loaded


def verify(bundle, stage):
    assert not external_reference('<path fill="url(#forecast-sky)"/>')
    assert not external_reference('new URL(location.href).searchParams')
    for source in ('url(./art.svg#sky)', 'url(#x.svg#sky)', 'URL(https://example.org)',
                   '<link href="../style.css">', '<script src="./main.js">'):
        assert external_reference(source), source
    pages = {"index.html", "Duskvale.html", "Kiteyard.html"}
    expected = pages | {"SHA256SUMS", "serve.py", "README.txt"}
    with ZipFile(bundle / ARCHIVE) as archive:
        assert archive.namelist() == sorted(expected)
        files = {name: archive.read(name) for name in expected}
    for name, data in files.items():
        assert (bundle / name).read_bytes() == data
        (stage / name).write_bytes(data)
    assert files.pop("SHA256SUMS") == checksums(files)

    # Smoke-test the optional Python launcher using loopback only.
    launch = module("local_launcher", stage / "serve.py")
    with ThreadingHTTPServer(("127.0.0.1", 0), launch.GamePage) as server:
        worker = Thread(target=server.serve_forever, daemon=True)
        worker.start()
        try:
            for name in ["/", "/Duskvale.html", "/Kiteyard.html"]:
                connection = HTTPConnection("127.0.0.1", server.server_port, timeout=10)
                connection.request("GET", name)
                response = connection.getresponse()
                assert response.status == 200
                assert response.read() == files[name[1:] or "index.html"]
                connection.close()
        finally:
            server.shutdown()
            worker.join()
    return {name: sha256(files[name]).hexdigest() for name in sorted(pages)}


class Offline:
    """The usual walkthroughs can only load their own local file."""

    def __init__(self, browser):
        self.browser = browser
        self.files = []
        self.unexpected = []

    def log(self, request):
        address = urlsplit(request.url)
        if address.scheme == "file" and request.resource_type == "document":
            self.files.append(Path(address.path).name)
        elif address.scheme not in ("data", "blob"):
            self.unexpected.append(request.url[:180])

    def new_page(self, **options):
        page = self.browser.new_page(offline=True, **options)
        page.on("request", self.log)
        return page


def play_single(browser, title, document, touch, out, record):
    out.mkdir(parents=True, exist_ok=True)
    app = GAMES[title][0]
    tests = module(app + "_tests", ROOT / "apps" / app / "tests" / "play.py")
    uri = document.as_uri()
    initial = len(browser.files)
    if title == "Duskvale":
        game = tests.Walkthrough(browser, uri, out, touch, record)
        if touch:
            game.free_build()
        else:
            game.expedition()
        game.finish("play")
    else:
        # Use the same release-facing controls as the hosted walkthroughs.
        game = tests.Session(browser, uri, touch, out, record)
        game.build()
        game.held_key()
        game.fly()
        game.reload()
        game.finish()
    loaded = browser.files[initial:]
    assert loaded and set(loaded) == {document.name}, loaded
    assert not browser.unexpected, browser.unexpected
    return {"documents": loaded, "captures": game.frames}


def tablet_haven(page, out):
    page.locator('[data-action="bag"]:visible').tap()
    page.locator('[data-action="plans"]:visible').tap()
    page.locator('[data-action="design"][data-value="0"]').tap()
    page.locator("#construct").tap()
    page.wait_for_selector('#site-status:has-text("Built · haven")')
    page.screenshot(path=out / "768-haven.png")
    tablet_valley(page, out)


def tablet_valley(page, out):
    def travel_map():
        page.locator('#hud [data-action="map"]').tap()

    def choice(action):
        page.locator(f'#book [data-action="{action}"]').tap()

    # Keep the arch and use the new travel stop to find shelter.
    page.locator("#construct").tap()
    travel_map()
    choice("haven")
    travel_map()
    choice("weather")
    assert page.locator(".watch:enabled").count() == 5
    assert "Lantern shelter" in page.inner_text(".weather-banner")
    page.screenshot(path=out / "768-forecast.png")
    page.locator('.watch[data-value="4"]').tap()

    travel_map()
    choice("weather")
    assert "Snowfall" in page.inner_text('.watch[data-value="4"]')
    page.locator('.watch[data-value="4"]').tap()
    page.wait_for_selector('#clock:has-text("Day 2")')
    page.screenshot(path=out / "768-snow.png")

    # Mark a second location, then follow its record through a real reload.
    travel_map()
    x, y = page.locator("#map").evaluate("""canvas => {
        const box = canvas.getBoundingClientRect();
        return [box.left+canvas.clientLeft+72.5/144*canvas.clientWidth,
                box.top+canvas.clientTop+85.5/144*canvas.clientHeight];
    }""")
    page.touchscreen.tap(x,y)
    page.locator('#pin-form input').fill("Reed cove")
    page.locator('#pin-form [type=submit]').tap()
    assert "72 E · 85 S" in page.inner_text(".pin-tools strong")
    assert page.locator('[data-action="pin-walk"]').is_enabled()
    page.screenshot(path=out / "768-pin.png")
    page.reload()
    page.locator("#enter").tap()
    page.wait_for_selector('#pin-title:has-text("Reed cove")')
    assert "Day 2" in page.inner_text("#clock")
    page.screenshot(path=out / "768-return.png")


def open_garden(page):
    page.locator('#hud [data-action="map"]').tap()
    page.locator('#book [data-action="garden"]').tap()
    page.wait_for_selector('#heading:has-text("Weather garden")')


def plant_bud(page, out):
    open_garden(page)
    page.locator('#book [data-action="design"][data-value="5"]').tap()
    page.wait_for_selector('#site-status:has-text("Ready")')
    page.locator("#construct").tap()
    page.wait_for_selector('#site-status:has-text("Built")')
    page.locator("#construct").tap()
    page.locator('#book [data-action="plant"][data-value="1"]').tap()
    page.wait_for_selector('.garden-card:has-text("Bud")')
    assert "Snow" in page.inner_text(".garden-card")
    page.screenshot(path=out / "768-bud.png")


def harvest_bud(page, out):
    if page.locator('[data-action="garden-haven"]:visible').count():
        page.locator('[data-action="garden-haven"]').tap()
    page.locator('[data-action="garden-rest"]').tap()
    page.wait_for_selector('#clock:has-text("Day 3")')
    page.reload()
    page.locator("#enter").tap()
    page.wait_for_selector('#pin-title:has-text("Reed cove")')
    open_garden(page)
    assert "In bloom" in page.inner_text(".garden-card")
    assert "Glass bells" in page.inner_text(".garden-card")
    page.screenshot(path=out / "768-bloom.png")
    page.locator('[data-action="harvest"]').tap()
    assert page.locator(".medallion.picked").count() == 1


def tablet_sheet(page, out):
    def draw(action, index=None):
        target = f'button[data-draw="{action}"]'
        if index is not None:
            target += f'[data-index="{index}"]'
        page.locator(target).tap()

    def download():
        with page.expect_download() as item:
            draw("download")
        assert item.value.suggested_filename == "Shore gate.vplan"
        return item.value.path().read_bytes()

    page.locator('#book .close').tap()
    page.locator('#hud [data-action="bag"]').tap()
    page.locator('#book [data-action="plans"]').tap()
    page.locator('#book [data-action="bench"]').tap()
    draw("template", 0)
    page.locator("#drawing-title").fill("Shore gate")
    page.locator("#amount").tap()
    assert page.inner_text("#amount") == "13 / 128 blocks"
    draw("level", 4)
    draw("ink", 11)
    for slot in (22, 26):
        page.locator(f'[data-tile="{slot}"]').tap()
    assert page.inner_text("#amount") == "15 / 128 blocks"
    page.screenshot(path=out / "768-bench.png")
    saved = download()
    assert saved[:5] == b"VALE\x01"
    draw("back")
    with page.expect_file_chooser() as prompt:
        draw("import")
    prompt.value.set_files({
        "name": "Shore gate.vplan", "mimeType": "application/octet-stream", "buffer": saved,
    })
    page.wait_for_selector("#square-board")
    assert saved == download()
    draw("back")
    assert page.locator(".shelf-item").count() == 2
    page.screenshot(path=out / "768-drawings.png")


def tablet_harbor(page, out):
    def tap(action):
        page.locator(f'[data-act="{action}"]:visible').first.tap()

    tap("back-edit")
    tap("file")
    tap("jobs")
    page.locator('dialog [data-act="chapter"][data-v="1"]').tap()
    page.locator('dialog [data-act="job"][data-v="4"]').tap()
    tap("suggest")
    assert "Tide lift" in page.inner_text("#hint")
    tap("install")
    assert page.inner_text("#repair-tally") == "1/1"
    page.screenshot(path=out / "768-harbor.png")
    tap("file")
    tap("copy-job")
    tap("lab")
    page.wait_for_selector("#lab-fields")
    page.locator("#lab-from").select_option("5")
    page.locator("#lab-to").select_option("1")
    page.screenshot(path=out / "768-lab.png")
    tap("lab-fly")
    page.wait_for_selector('#onboard:has-text("Stick forward")')
    assert "½ speed" in page.inner_text("#time")
    page.screenshot(path=out / "768-practice.png")


def tablet_crossing(page, out):
    def tap(action):
        page.locator(f'[data-act="{action}"]:visible').first.tap()

    tap("back-edit")
    page.locator('dialog [data-act="close"]').first.tap()
    tap("home")
    tap("create")
    page.locator('input[name="name"]').fill("Chime Crossing")
    page.locator("#new-form button[type=submit]").tap()
    for key in ("b", "ArrowDown", "ArrowDown", "Enter", "Shift+b", "Shift+ArrowUp", "Enter", "f"):
        page.keyboard.press(key)
    assert "Ring Bell 4" in page.inner_text("#inspector")
    page.screenshot(path=out / "768-linked.png")
    tap("lab")
    page.locator("#lab-from").select_option("0")
    page.locator("#lab-to").select_option("3")
    assert "Bridge 4 is closed" in page.inner_text("#finding")
    page.locator("#lab-bells").tap()
    assert "Landed" in page.inner_text("#finding")
    page.screenshot(path=out / "768-open.png")
    page.locator('dialog [data-act="close"]').first.tap()
    tap("test")
    page.wait_for_selector('#channels [aria-label="Bridge 4 · closed"]')
    page.screenshot(path=out / "768-flight.png")


def launcher(browser, stage, out, w, h):
    out.mkdir(parents=True, exist_ok=True)
    mobile = w < 1100
    page = browser.new_page(
        viewport={"width": w, "height": h}, has_touch=mobile, is_mobile=mobile,
        reduced_motion="reduce",
    )
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.goto((stage / "index.html").as_uri())
    assert page.evaluate("document.documentElement.scrollWidth <= innerWidth")
    assert page.evaluate("document.documentElement.scrollHeight <= innerHeight + 1")
    page.screenshot(path=out / f"{w}-collection.png", full_page=True)
    page.locator("summary").click()
    page.wait_for_selector("details[open] .notes")
    page.locator("summary").click()
    visits = []
    for name in GAMES:
        link = page.locator(f'a[href="./{name}.html"]')
        if mobile:
            link.tap()
        else:
            link.click()
        page.wait_for_selector("body[data-screen=title], body[data-screen=lobby]")
        assert page.title() == name
        if name == "Duskvale":
            control = page.locator("#enter")
            next_screen = "play"
        else:
            control = page.locator("#school")
            next_screen = "race"
        if mobile:
            control.tap()
        else:
            control.click()
        page.wait_for_selector(f"body[data-screen={next_screen}]")
        assert page.evaluate('document.body.classList.contains("touch")') == mobile
        if w == 768:
            page.screenshot(path=out / f"{w}-{name}.png")
            if name == "Duskvale":
                tablet_haven(page, out)
                plant_bud(page, out)
                harvest_bud(page, out)
                tablet_sheet(page, out)
            else:
                page.locator('[data-act="pause"]:visible').tap()
                page.locator('dialog [data-act="home"]').tap()
                page.locator('[data-act="tour"][data-v="1"]').tap()
                page.wait_for_selector('#course-name:has-text("Pinwheel Bay")')
                page.screenshot(path=out / f"{w}-tour.png")
                page.locator('[data-act="play"]:visible').tap()
                page.wait_for_selector('#onboard:has-text("hoops")')
                page.screenshot(path=out / f"{w}-hoops.png")
                page.locator('[data-act="pause"]:visible').tap()
                page.locator('dialog [data-act="home"]').tap()
                page.locator("#club").tap()
                page.locator('[data-act="job"][data-v="3"]').tap()
                page.locator('[data-act="kit"][data-v="12"]').tap()
                for _ in range(2):
                    page.locator('[data-act="suggest"]').tap()
                    page.locator('[data-act="install"]').tap()
                assert page.inner_text("#repair-tally") == "2/2"
                page.screenshot(path=out / f"{w}-repair.png")
                page.reload()
                page.locator("#club").tap()
                page.locator('[data-act="job"][data-v="3"]').tap()
                assert page.inner_text("#repair-tally") == "2/2"
                page.locator('[data-act="trial"]').tap()
                page.wait_for_selector('#onboard:has-text("hoop")')
                page.screenshot(path=out / f"{w}-trial.png")
                tablet_harbor(page, out)
                tablet_crossing(page, out)
        visits.append(name)
        page.go_back()
        page.wait_for_selector("main a")
    page.context.close()
    assert not errors, errors
    assert not browser.unexpected, browser.unexpected
    return {"viewport": [w, h], "games": visits}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bundle", type=Path)
    parser.add_argument("--out", type=Path, default=ROOT / "checkpoints" / "rust-games-play")
    parser.add_argument("--record", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=out) as folder, sync_playwright() as playwright:
        stage = Path(folder)
        report = {"sha256": verify(args.bundle.resolve(), stage), "offline": True}
        chromium = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
        browser = Offline(chromium)
        try:
            report["launcher"] = [
                launcher(browser, stage, out / "gallery", w, h)
                for w, h in [(1200,750), (390,844), (768,1024)]
            ]
            for title, (app, _, _) in GAMES.items():
                single = stage / app
                single.mkdir()
                document = single / (title + ".html")
                document.write_bytes((stage / document.name).read_bytes())
                for mode, touch in [("desktop", False), ("touch", True)]:
                    label = title.lower() + "-" + mode
                    print("Playing", label, flush=True)
                    report[label] = play_single(browser, title, document, touch, out / label, args.record)
            report["unexpected_requests"] = browser.unexpected
        finally:
            chromium.close()
    (out / "journey.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("Archive, optional launcher, offline gallery and four offline playthroughs passed.")


if __name__ == "__main__":
    main()
