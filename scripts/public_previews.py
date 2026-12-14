"""Capture only visible public Mobbin previews. Originals stay outside Git.

The versioned archive collector lives in mobbin.py. A preview is not a full
catalog. Keep both its public page link and the index shown on that page.
"""
import argparse
import hashlib
import io
import json
from pathlib import Path
import re

from PIL import Image
from playwright.sync_api import sync_playwright, Error

ROOT = Path(__file__).resolve().parents[1]
PAGES = json.loads((ROOT / "docs" / "public-previews.json").read_text())
VALID = re.compile(r"https://mobbin\.com/explore/(screens|flows)/[0-9a-f-]{36}")


def capture(page, app, folder, title, url):
    match = VALID.fullmatch(url)
    if not match:
        raise ValueError("Expected a public Mobbin preview URL")
    result = page.goto(url, wait_until="domcontentloaded", timeout=35_000)
    if not result or result.status != 200 or page.url.split("?")[0] != url:
        raise ValueError("Preview unavailable")
    if not page.title().startswith(app + " iOS"):
        raise ValueError("Different app or platform")
    page.wait_for_timeout(750)
    kind = match[1]
    frame = re.compile(r"^Screen (\d+) of (\d+) of .+", re.I)
    images = page.locator("img[alt]")
    rows = []
    for i, label in enumerate(images.evaluate_all("all=>all.map(i=>i.alt)")):
        if kind == "screens":
            if not label.startswith(app + " iOS") or rows:
                continue
            n = size = 1
        else:
            m = frame.match(label)
            if not m or app.casefold() not in label.casefold():
                continue
            n, size = map(int, m.groups())
        item = images.nth(i)
        if not item.is_visible():
            continue
        item.scroll_into_view_if_needed(timeout=6000)
        if not item.evaluate("e=>e.complete && e.naturalWidth>0"):
            page.wait_for_timeout(1200)
        if not item.evaluate("e=>e.complete && e.naturalWidth>0"):
            continue
        raw = item.screenshot(timeout=7000)
        with Image.open(io.BytesIO(raw)) as image:
            w, h = image.size
            if w < 120 or h < 250 or w > h:
                continue
        file = url.split("/")[-1] + f"-{n:03}.png"
        if any(row["file"] == file for row in rows):
            continue
        (folder / file).write_bytes(raw)
        rows.append(dict(position=n, total=size, width=w, height=h, file=file,
                         sha256=hashlib.sha256(raw).hexdigest()))
    if not rows:
        raise ValueError("No visible image for this app")
    rows.sort(key=lambda x: x["position"])
    return dict(title=title, url=url, kind=kind, frames=rows,
                completePreview=[r["position"] for r in rows] == list(range(1, rows[0]["total"]+1)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("projects", nargs="*")
    args = parser.parse_args()
    with sync_playwright() as p:
        browser = p.chromium.launch(headless=True)
        context = browser.new_context(viewport={"width": 1580, "height": 1250})
        for slug in args.projects or list(PAGES):
            data = PAGES[slug]
            folder = ROOT / "apps" / slug / "references"
            raw = folder / "mobbin" / "previews"
            raw.mkdir(parents=True, exist_ok=True)
            index = folder / "previews.json"
            results = {item["url"]: item for item in json.loads(index.read_text())} if index.exists() else {}
            for title, url in data["pages"]:
                if url in results and all((raw / r["file"]).exists() and
                        hashlib.sha256((raw / r["file"]).read_bytes()).hexdigest() == r["sha256"]
                        for r in results[url]["frames"]) and results[url]["completePreview"]:
                    continue
                page = context.new_page()
                try:
                    result = capture(page, data["app"], raw, title, url)
                    results[url] = result
                    print(slug, title, len(result["frames"]), result["completePreview"], flush=True)
                    index.write_text(json.dumps(list(results.values()), indent=2, ensure_ascii=False)+"\n")
                except (ValueError, Error) as exc:
                    print(slug, title, url, str(exc).splitlines()[0][:130], flush=True)
                finally:
                    page.close()
        browser.close()


if __name__ == "__main__":
    main()
