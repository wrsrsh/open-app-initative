"""Load saves from a previous collection after replacing only the game HTML."""

import argparse
from base64 import b64encode
from hashlib import sha256
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

from playwright.sync_api import sync_playwright

from check import Offline, ROOT, tablet_haven

# Reuse the real input timing and diagnostics from the course walkthroughs.
sys.path.insert(0, str(ROOT / "apps" / "openplay" / "tests"))
from scenarios import Scenarios
from school import School
sys.path.pop(0)


def stored(page, prefix):
    return page.evaluate("""prefix=>Object.fromEntries(Object.keys(localStorage)
        .filter(k=>k.startsWith(prefix)).map(k=>[k.slice(prefix.length),JSON.parse(localStorage[k])]))""", prefix)


def swap(page, document, replacement, loaded):
    url = page.url
    document.write_bytes(replacement)
    page.reload()
    page.wait_for_selector(loaded)
    assert page.url == url


def log_moth(page, out):
    page.locator('#book .close').tap()
    page.locator('#hud [data-action="map"]').tap()
    page.locator('#book [data-action="wildlife"]').tap()
    assert page.inner_text(".sightings") == "0 / 4"
    page.locator('[data-action="wild-walk"][data-value="0"]').tap()
    page.wait_for_selector("#approach:visible, #trail-camera:visible")
    frame = page.locator("#trail-camera")
    if not frame.is_visible():
        walk = page.locator("#approach").bounding_box()
        touch = page.context.new_cdp_session(page)
        point = {"x": walk["x"] + walk["width"]/2, "y": walk["y"] + walk["height"]/2}
        touch.send("Input.dispatchTouchEvent", {"type": "touchStart", "touchPoints": [point]})
        try:
            frame.wait_for(state="visible")
        finally:
            touch.send("Input.dispatchTouchEvent", {"type": "touchEnd", "touchPoints": []})
            touch.detach()
    frame.tap()
    page.wait_for_selector('#sighting:has-text("Log Lantern moth")')
    page.screenshot(path=out / "04-framed.png")
    page.locator("#sighting").tap()
    page.locator("#leave-studio").tap()
    assert page.inner_text(".sightings") == "1 / 4"
    note = page.locator(".animal-card small").first.inner_text()
    assert "Day 2" in note
    page.locator('#book .close').tap()
    page.locator('#hud [data-action="pause"]').tap()
    with page.expect_download() as capture:
        page.locator('[data-action="export"]').tap()
    data = capture.value.path().read_bytes()
    assert data[:5] == b"DUSK\x04"
    page.reload()
    page.locator("#enter").tap()
    page.wait_for_selector('#pin-title:has-text("Reed cove")')
    page.locator('#hud [data-action="map"]').tap()
    assert page.locator('#book [data-action="haven"]').count() == 1
    page.locator('#book [data-action="wildlife"]').tap()
    assert page.inner_text(".sightings") == "1 / 4"
    assert page.locator(".animal-card small").first.inner_text() == note
    page.screenshot(path=out / "05-logged.png")
    return {"note": note, "bytes": len(data), "save_sha256": sha256(data).hexdigest()}


def valley(browser, document, replacement, out):
    page = browser.new_page(
        viewport={"width": 768, "height": 1024}, is_mobile=True,
        has_touch=True, reduced_motion="reduce",
    )
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.goto(document.as_uri())
    page.locator('[data-action="settings"]:visible').tap()
    page.locator("#quality").select_option("1")
    page.locator("#audio").uncheck()
    page.locator('#book [data-action="close"]').last.tap()
    page.locator("#enter").tap()
    tablet_haven(page, out)
    page.locator('#hud [data-action="pause"]').tap()
    with page.expect_download() as capture:
        page.locator('[data-action="export"]').tap()
    save = capture.value.path().read_bytes()
    assert save.startswith(b"DUSK\x03")
    page.screenshot(path=out / "01-previous.png")

    swap(page, document, replacement, "body[data-screen=title]")
    before = stored(page, "duskvale.v1.")
    assert before["save0"]["data"] == b64encode(save).decode()
    page.locator('[data-action="settings"]:visible').tap()
    assert page.locator("#quality").input_value() == "1"
    for option in ("audio", "tapGather", "contrast"):
        assert not page.locator("#" + option).is_checked()
    page.locator("#tapGather").check()
    page.locator("#contrast").check()
    page.locator('#book [data-action="close"]').last.tap()
    page.locator("#enter").tap()
    page.wait_for_selector('#pin-title:has-text("Reed cove")')
    assert "Day 2" in page.inner_text("#clock")
    page.screenshot(path=out / "02-returned.png")
    page.locator('#hud [data-action="map"]').tap()
    assert page.locator('#book [data-action="haven"]').count() == 1
    page.locator('#book [data-action="haven"]').tap()
    page.locator('#hud [data-action="map"]').tap()
    page.locator('#book [data-action="weather"]').tap()
    assert "Lantern shelter" in page.inner_text(".weather-banner")
    page.screenshot(path=out / "03-shelter.png")
    wildlife = log_moth(page, out) if page.locator("#sighting").count() else None
    settings = stored(page, "duskvale.v1.")["settings"]
    assert settings["quality"] == 1 and not settings["audio"]
    assert settings["tapGather"] and settings["contrast"]
    page.context.close()
    assert not errors, errors
    return {"save_sha256": sha256(save).hexdigest(), "bytes": len(save), "day": 2,
            "pin": "Reed cove", "shelter": True, "settings": settings, "wildlife": wildlife}


class Pilot(School, Scenarios):
    def match(self):
        page = self.page
        before = stored(page, "kiteyard.v1.")
        self.act("party")
        page.locator("#party-rule").select_option("1")
        self.act("party-start")
        for index in (0, 1):
            if index:
                self.act("next-pilot")
            assert self.mark()["meet"]["pilot"] == index
            self.glide()
            self.glide()
            for _ in range(8):
                if page.locator("#dialog[open]").count():
                    break
                self.step(180)
            assert self.mark()["complete"]
            assert page.inner_text("#dialog h2") == "Flight board"
            self.still("13-podium" if index else "12-handoff")
        assert page.locator(".result-row").count() == 2
        self.act("home")
        assert self.mark()["outfit"] == 4
        assert stored(page, "kiteyard.v1.") == before
        return {"pilots": 2, "profile_unchanged": True}

    def upgrade(self, document, replacement):
        page = self.page
        self.run()
        self.act("outfit")
        self.act("suit", 4)
        self.act("settings")
        page.locator("#quality").select_option("1")
        page.locator("#audio").uncheck()
        self.act("close")
        self.make_crossing(False)
        self.glide()
        self.glide()
        self.finish_modal()
        self.act("home")
        score = page.inner_text("#personal")
        assert score
        self.still("09-previous")
        self.act("remix")
        course = self.export()
        self.act("home")
        resume = page.locator("#club").count() > 0
        if resume:
            self.act("club")
            self.act("job", 0)
            self.key("Enter")
            self.key("Enter")
            assert self.mark()["repair"]["installed"] == 1
            self.act("home")
        before = stored(page, "kiteyard.v1.")
        key, = [k for k in before if k.startswith("best.")]
        assert before[key]["path"] and before[key]["clean"]

        swap(page, document, replacement, "body[data-screen=lobby]")
        self.step()
        assert before == stored(page, "kiteyard.v1.")
        assert self.mark()["outfit"] == 4
        assert page.locator("#school.passed").is_visible()
        self.act("settings")
        assert page.locator("#quality").input_value() == "1"
        for option in ("audio", "tapGlide", "contrast"):
            assert not page.locator("#" + option).is_checked()
        page.locator("#tapGlide").check()
        page.locator("#contrast").check()
        self.act("close")
        self.act("library")
        self.act("pick")
        assert page.inner_text("#personal") == score
        self.still("10-returned")
        self.act("remix")
        assert self.export() == course
        self.act("home")
        self.act("club")
        self.act("job", 0)
        if not resume:
            self.key("Enter")
            self.key("Enter")
        assert self.mark()["repair"]["installed"] == 1
        self.still("11-repair")
        self.act("home")
        assert page.inner_text("#personal") == score
        match = self.match() if page.locator("#party").count() else None
        after = stored(page, "kiteyard.v1.")
        if resume:
            assert before["repair.0"] == after["repair.0"]
        for item in (key, "worlds", "school"):
            assert before[item] == after[item]
        preferences = after["preferences"]
        assert preferences["outfit"] == 4 and preferences["quality"] == 1
        assert preferences["tapGlide"] and preferences["contrast"] and not preferences["audio"]
        return {"course_sha256": sha256(course).hexdigest(), "bytes": len(course),
                "score": score, "replay_unchanged": True, "settings": preferences,
                "repair_resumed": resume, "match": match}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("previous", type=Path)
    parser.add_argument("current", type=Path)
    parser.add_argument("--out", type=Path, default=ROOT / "checkpoints" / "rust-games-upgrade")
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    result = {}
    with TemporaryDirectory(dir=out) as folder, sync_playwright() as playwright:
        chromium = playwright.chromium.launch(args=["--enable-unsafe-swiftshader"])
        browser = Offline(chromium)
        try:
            for name in ("Duskvale", "Kiteyard"):
                shots = out / name
                shots.mkdir(exist_ok=True)
                document = Path(folder) / (name + ".html")
                old = (args.previous / document.name).read_bytes()
                new = (args.current / document.name).read_bytes()
                assert old != new, "Choose two distinct builds"
                document.write_bytes(old)
                if name == "Duskvale":
                    report = valley(browser, document, new, shots)
                else:
                    game = Pilot(browser, document.as_uri(), False, shots, False)
                    report = game.upgrade(document, new)
                    game.finish()
                result[name] = dict(report, previous=sha256(old).hexdigest(), current=sha256(new).hexdigest())
                print(name, result[name], flush=True)
            result["unexpected_requests"] = browser.unexpected
            assert not browser.unexpected
        finally:
            chromium.close()
    (out / "upgrade.json").write_text(json.dumps(result, indent=2)+"\n")


if __name__ == "__main__":
    main()
