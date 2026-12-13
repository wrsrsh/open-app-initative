"""Collect the visible Mobbin screen and flow links for a versioned iOS app page.

Use a dedicated, signed-in Playwright profile. The app's Download all screens
menu is the sole source of archives. No cookies or media URLs are exported.
"""
from pathlib import Path
from urllib.parse import urlparse
import argparse
import json
import re

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]


def official_export(page, destination: Path, release: str):
    page.get_by_role("button", name="More actions", exact=True).first.click()
    page.get_by_role("menuitem", name="Download all screens").click()
    with page.expect_download(timeout=900_000) as pending:
        page.get_by_role("menuitem", name=release, exact=True).click()
    download = pending.value
    name = Path(download.suggested_filename).name
    if not name.endswith(f"iOS {release}.zip"):
        raise ValueError(f"Unexpected file name {name}")
    destination.mkdir(exist_ok=True, parents=True)
    download.save_as(destination / name)


def collect(page, mode, expected):
    """Scroll the virtualized UI in overlapping steps, reading visible anchors only."""
    cell = "ScreenCell" if mode == "screens" else "FlowCell"
    grid = page.locator(f'main [data-sentry-component="{mode.title()}Grid"] > ol').last
    grid.locator(f'li[data-sentry-component="{cell}"]').first.wait_for(timeout=60_000)
    selector = f'li[data-sentry-component="{cell}"]'
    links = {}
    for step in [850, 430]:
        box = grid.evaluate("e=>[e.getBoundingClientRect().y+window.scrollY,e.getBoundingClientRect().height]")
        for y in range(int(box[0])-240, int(sum(box))+step, step):
            page.evaluate("y=>window.scrollTo({top:y,behavior:'instant'})", y)
            page.wait_for_timeout(110 if step == 850 else 190)
            items = grid.locator(selector).evaluate_all("""cells => cells.map(e => {
               const a = e.querySelector('a[href]');
               if(!a) return null;
               const rect = e.getBoundingClientRect();
               return {link: a.href, name: e.id, label: e.innerText.split('\\n').slice(0,6),
                       y: Math.round(rect.top + window.scrollY), x: Math.round(rect.left)}
            }).filter(Boolean)""")
            for it in items:
                if urlparse(it["link"]).path.startswith(f"/{mode}/"):
                    links[it["link"]] = it
            if len(links) == expected:
                break
        if len(links) == expected:
            break
    if len(links) != expected:
        raise ValueError(f"{mode} expected {expected}, saw {len(links)}")
    records = []
    for item in sorted(links.values(), key=lambda x: (x["y"], x["x"])):
        record = {"number": len(records)+1, "url": item["link"]}
        if mode == "flows":
            record["name"] = item["name"] or item["label"][0]
            count = re.search(r"(\d+) screens?", " ".join(item["label"]))
            record["count"] = int(count[1]) if count else None
        records.append(record)
    page.evaluate("window.scrollTo({top:0,behavior:'instant'})")
    return records


def listing(page, slug, mode):
    strong = page.get_by_role("link", name=mode.title(), exact=True).first
    strong.wait_for(timeout=60_000)
    url = strong.evaluate("a=>a.href")
    if not page.url.split("?")[0].endswith("/" + mode):
        raise ValueError("Wrong tab")
    count = page.get_by_text(re.compile(r"^\d+ " + mode + "$")).first
    count.wait_for(timeout=60_000)
    expected = int(count.inner_text().split()[0])
    records = collect(page, mode, expected)
    doc = {"app": slug, "url": url, "count": expected, mode: records}
    folder = ROOT / "apps" / slug / "references"
    folder.mkdir(exist_ok=True, parents=True)
    (folder / (mode+".json")).write_text(json.dumps(doc, indent=2, ensure_ascii=False)+"\n")
    print(slug, mode, expected, url, flush=True)


def catalog(page, slug):
    listing(page, slug, "screens")
    flows = page.context.new_page()
    try:
        url = page.get_by_role("link", name="Flows", exact=True).first.evaluate("a=>a.href")
        flows.goto(url, wait_until="commit", timeout=120_000)
        listing(flows, slug, "flows")
    finally:
        flows.close()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("app", choices=["openflighty", "openphotos", "openapplebooks", "openheadspace", "openflo", "openthings", "openiawriter", "openroam",
                      "opentolan", "openduolingo", "openclaude", "openchantlings", "openweather", "openprocreate", "openpinterest", "openmuse", "openmercury", "openlinear"])
    ap.add_argument("url", help="Versioned https://mobbin.com/apps/.../screens URL")
    ap.add_argument("--release", help="Also export the selected release, e.g. 'Nov 2026'")
    ap.add_argument("--browser", choices=["chrome", "chromium"], default="chrome",
                    help="Use Playwright Chromium on the Linux research host")
    ap.add_argument("--profile", required=True, type=Path)
    args = ap.parse_args()
    if not re.fullmatch(r"https://mobbin\.com/apps/[a-z0-9-]+-ios-[a-f0-9-]+/[a-f0-9-]{36}/screens", args.url):
        ap.error("Use a versioned iOS screens URL")
    if not args.profile.is_dir():
        ap.error("The dedicated profile does not exist")
    with sync_playwright() as p:
        ctx = p.chromium.launch_persistent_context(args.profile, channel=args.browser, headless=True, accept_downloads=True,
                                                   viewport={"width": 1580, "height": 1060})
        try:
            page = ctx.new_page()
            page.goto(args.url, wait_until="domcontentloaded", timeout=120_000)
            page.get_by_role("link", name="Flows", exact=True).first.wait_for(timeout=60_000)
            if args.release:
                official_export(page, ROOT/"apps"/args.app/"references/mobbin", args.release)
            catalog(page, args.app)
        finally:
            ctx.close()


if __name__ == "__main__":
    main()
