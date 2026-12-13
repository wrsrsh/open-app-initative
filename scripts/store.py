"""Capture versioned Apple listing metadata and public iPhone marketing images."""
import hashlib
import json
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
import requests
from PIL import Image

BASE = Path(__file__).resolve().parents[1]
NAMES = {1358823008:"openflighty",1038369065:"openflo",493145008:"openheadspace",
         364709193:"openapplebooks",1584215428:"openphotos",
         904237743:"openthings",
         775737172:"openiawriter",
         1609277273:"openroam",
         6477549878:"opentolan",
         570060128:"openduolingo",
         6473753684:"openclaude",
         1560632579:"openchantlings",
         1531063436:"openweather",
         425073498:"openprocreate",
         429047995:"openpinterest",
         1501563902:"openmuse",
         1491984028:"openmercury",
         1645587184:"openlinear"}


def get(url):
    for attempt in range(3):
        try:
            response = requests.get(url, timeout=(12, 55))
            response.raise_for_status()
            return response
        except requests.RequestException:
            if attempt == 2:
                raise


def store_image(pair):
    file, url = pair
    if not file.exists():
        raw = get(url).content
        with Image.open(BytesIO(raw)) as image:
            image.verify()
        file.write_bytes(raw)
    with Image.open(file) as im:
        return dict(url=url, width=im.width, height=im.height, file=file.name,
                    sha256=hashlib.sha256(file.read_bytes()).hexdigest())


def capture(data):
    for app in data["results"]:
        folder = BASE / "apps" / NAMES[app["trackId"]] / "references"
        raw = folder / "store"
        raw.mkdir(exist_ok=True, parents=True)
        info = {key:app[key] for key in ("trackName","trackId","bundleId","artistName","sellerName",
                                          "trackViewUrl","version","currentVersionReleaseDate","minimumOsVersion")
                if key in app}
        print(info["trackName"], info["version"], len((app.get("screenshotUrls") or app.get("ipadScreenshotUrls", []))), flush=True)
        with ThreadPoolExecutor(max_workers=3) as pool:
            pairs = [(raw / f"{i:03d}.jpg", url) for i,url in enumerate((app.get("screenshotUrls") or app.get("ipadScreenshotUrls", [])),1)]
            info["marketing"] = list(pool.map(store_image, pairs))
        (folder / "listing.json").write_text(json.dumps(info, indent=2, ensure_ascii=False)+"\n")


if __name__ == "__main__":
    import argparse
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("apps", nargs="*", help="Optional project folder names, such as openthings")
    args = cli.parse_args()
    requested = set(args.apps) or set(NAMES.values())
    if requested - set(NAMES.values()):
        cli.error("Unknown project folder")
    identifiers = {key for key, name in NAMES.items() if name in requested}
    ids = ",".join(map(str, sorted(identifiers)))
    data = get("https://itunes.apple.com/lookup?id=" + ids + "&country=us").json()
    if identifiers != {a["trackId"] for a in data["results"]}:
        raise ValueError("Listing set differs from requested apps")
    capture(data)
