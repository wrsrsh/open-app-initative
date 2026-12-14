"""Generate a public source inventory from verified private app caches on Linux.

Run with --write to refresh the inventory, or --audit to compare it with a
complete private cache. With no flags only the public files are needed.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import re
import subprocess
from urllib.parse import urlsplit
import zipfile

ROOT = Path(__file__).resolve().parents[1]
CATALOG = ROOT / "docs" / "acquisition.json"
GUIDE = CATALOG.with_suffix(".md")
DESKTOP = {"openroam", "openclaude", "openthings", "openiawriter", "openlinear"}
WEB = {"openduolingo", "openpinterest", "openheadspace", "openmercury", "openflo"}
GAMES = {"openvoxel", "openplay"}
SYSTEM = {"openphotos", "openapplebooks"}


def check(predicate, reason):
    if not predicate:
        raise ValueError(reason)


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def file_hash(path):
    with path.open("rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def verify(path, description):
    check(path.is_file() and not path.is_symlink(), f"Missing file {path.name}")
    if "bytes" in description:
        check(path.stat().st_size == description["bytes"], f"Size mismatch for {path.name}")
    check(file_hash(path) == description["sha256"], f"Hash mismatch for {path.name}")


def public_url(url):
    parts = urlsplit(url)
    check(parts.scheme == "https" and parts.hostname and not parts.username and not parts.password
          and not parts.query and not parts.fragment and not re.search(r"[\s()<>\[\]|]", url), "Invalid public source")
    return url


def one(folder, pattern):
    found = list(folder.glob(pattern))
    check(len(found) == 1, f"Expected one {pattern} in {folder.parent.name}")
    return found[0]


def desktop(slug, folder):
    manifest = one(folder, "desktop-*.json")
    info = read(manifest)
    kind = info["format"]
    check(kind in ("dmg", "zip", "deb"), "Unknown desktop format")
    path = manifest.with_suffix("." + kind)
    verify(path, info)
    result = dict(kind="desktop", format=kind, source=public_url(info["source"]),
                  sha256=info["sha256"], bytes=info["bytes"])
    if kind == "zip":
        with zipfile.ZipFile(path) as bundle:
            entries = [x for x in bundle.infolist() if re.fullmatch(r"[^/]+\.app/Contents/Info\.plist", x.filename)]
            check(len(entries) == 1 and entries[0].file_size < 1_000_000, "Unexpected bundle manifest")
            fields = plistlib.loads(bundle.read(entries[0]))
        result.update(platform="macOS", version=fields["CFBundleShortVersionString"],
                      build=fields["CFBundleVersion"], bundle=fields["CFBundleIdentifier"])
    elif kind == "deb":
        for field in ("Package", "Version", "Architecture"):
            result[field.lower()] = subprocess.check_output(
                ["dpkg-deb", "--field", str(path), field], text=True).strip()
        result["platform"] = "Linux"
        if slug == "openclaude":
            check(result["version"] == info["version"], "Unexpected Claude version")
            result["indexSHA256"] = info["signedIndex"]
    else:
        with path.open("rb") as stream:
            stream.seek(-512, 2)
            check(stream.read(4) == b"koly", "Unexpected disk image footer")
        result["platform"] = "macOS"
    return result


def web(slug, folder):
    if slug == "openflo":
        note = read(folder.parent / "references" / "binary.json")
        index = note["web_capture"]
        archive = note["local_archive"]
        path = folder / "web-client.zip"
        resources, field, source = index["files"], "archive_path", index["origin"]
    else:
        manifest = one(folder / "web", "entry-*.json")
        archive = read(manifest)
        path = manifest.with_suffix(".zip")
        resources, field, source = archive["scripts"], "file", archive["entry"]
    verify(path, archive)
    with zipfile.ZipFile(path) as bundle:
        check(resources and sorted(bundle.namelist()) == sorted(r[field] for r in resources),
              "Web assets differ from the source list")
        check(len({r[field] for r in resources}) == len(resources), "Duplicate web path")
        for item in resources:
            entry = bundle.getinfo(item[field])
            check(entry.file_size == item["bytes"] <= 24 * 1024**2, "Unexpected web asset size")
            with bundle.open(entry) as f:
                check(hashlib.file_digest(f, "sha256").hexdigest() == item["sha256"], "Invalid web resource")
    return dict(kind="web", source=public_url(source), files=len(resources),
                sha256=archive["sha256"], bytes=archive["bytes"])


def records(slug, private):
    if slug in GAMES:
        return {"kind": "original game"}
    refs = ROOT / "apps" / slug / "references"
    listing = read(refs / "listing.json")
    listing_url = public_url(listing["trackViewUrl"].split("?")[0])
    check(listing_url.endswith("id" + str(listing["trackId"])), "Mismatched store ID")
    result = dict(kind="app study", listing=listing_url, publisher=listing["sellerName"],
                  iOSVersion=listing["version"], storeImages=len(listing["marketing"]))
    if private:
        for image in listing["marketing"]:
            check(re.fullmatch(r"[0-9]{3}\.jpg", image["file"]), "Unexpected listing filename")
            verify(refs / "store" / image["file"], image)
    if (refs / "screens.json").exists():
        for key in ("screens", "flows"):
            doc = read(refs / (key + ".json"))
            check(doc["app"] == slug and len(doc[key]) == doc["count"], f"{key} mismatch")
            result[key] = doc["count"]
            if key == "screens" and private:
                from PIL import Image
                for i, screen in enumerate(doc[key], 1):
                    check(screen["number"] == i, "Unexpected screen order")
                    with Image.open(refs / "mobbin" / "screens" / f"{i:03}.png") as pic:
                        pic.verify()
    if (refs / "previews.json").exists():
        items = [x for group in read(refs / "previews.json") for x in group["frames"]]
        result["previews"] = len(items)
        if private:
            for frame in items:
                check(Path(frame["file"]).name == frame["file"], "Unexpected preview path")
                verify(refs / "mobbin" / "previews" / frame["file"], frame)
    return result


def check_item(slug, item):
    if slug in GAMES:
        check(item is None, "Original games use no third-party build")
        return
    expected = ("desktop" if slug in DESKTOP else "web" if slug in WEB else
                "system" if slug in SYSTEM else None)
    if expected is None:
        check(item is None, f"Unexpected acquisition for {slug}")
        return
    check(isinstance(item, dict) and item["kind"] == expected, f"Wrong file category for {slug}")
    check(re.fullmatch(r"[a-f0-9]{64}", item["sha256"]) and item["bytes"] > 0, "Invalid file record")
    if expected != "system":
        public_url(item["source"])


def inventory(private=False):
    results = {}
    observations = read(ROOT / "docs" / "system-apps.json")
    cached = {} if private else read(CATALOG)
    for slug in read(ROOT / "docs" / "projects.json"):
        app = ROOT / "apps" / slug
        if private:
            check((app / ".venv" / "bin" / "python").is_file(), f"Check the {slug} environment")
        row = records(slug, private)
        if slug in SYSTEM:
            item = {"kind": "system", **observations[slug]}
        elif not private:
            item = cached[slug].get("artifact")
        elif slug in DESKTOP:
            item = desktop(slug, app / "artifacts")
        elif slug in WEB:
            item = web(slug, app / "artifacts")
        else:
            item = None
        check_item(slug, item)
        if item:
            row["artifact"] = item
        results[slug] = row
    return results


def describe(slug, item):
    if slug in GAMES:
        return "Original Rust and WebAssembly build"
    if item is None:
        return "Store and publisher images only" if slug != "openflighty" else "Publisher images and videos"
    if item["kind"] == "system":
        return f"{item['platform']} · {item['product']} {item['version']} ({item['build']})"
    if item["kind"] == "web":
        return f"[Public web page]({item['source']}) · {item['files']} files"
    version = item.get("version", "")
    label = f"{item['platform']} {item['format'].upper()} {version}".strip()
    return f"[{label}]({item['source']})"


def document(rows):
    projects = read(ROOT / "docs" / "projects.json")
    total = lambda field: sum(row.get(field, 0) for row in rows.values())
    lines = [
        "# Reference files and versions",
        "",
        "The Linux cache contains " + str(total("storeImages")) + " checked App Store images for 18 studies. "
        f"The four indexed collections cover {total('screens')} screens and {total('flows')} flows. "
        f"The smaller preview sets contain {total('previews')} frames. "
        "A project’s screen guide explains which images can be compared directly.",
        "",
        "Store versions describe the US mobile listing when it was recorded. The last column identifies the "
        "separate artifact available for inspection. No retail iOS or Android package was acquired. "
        "The [file inventory](acquisition.json) contains exact byte counts and SHA-256 digests.",
        "",
        "| Study | Mobile listing | Store images | Screen references | Other material |",
        "| --- | --- | ---: | --- | --- |"
    ]
    for slug, row in rows.items():
        name = projects[slug]["name"]
        guide = f"[{name}](../apps/{slug}/docs/atlas.md)"
        listing = f"[{row['iOSVersion']}]({row['listing']})" if "listing" in row else "—"
        screens = "Playtests" if slug in GAMES else "See guide"
        if "screens" in row:
            screens = f"{row['screens']} screens · {row['flows']} flows"
        if "previews" in row:
            screens = f"{row['previews']} previews"
        item = describe(slug, row.get("artifact"))
        lines.append(f"| {guide} | {listing} | {row.get('storeImages', '—')} | {screens} | {item} |")
    lines.extend([
        "", "## What the checks establish", "",
        "- The macOS ZIP files contain application property lists with version and bundle identifiers. "
        "The Linux packages report their names, versions and architectures. The Linear disk image has a verified "
        "hash and a disk image footer. It was left unmounted.",
        "- The Claude download also passed the signed repository metadata check, the package index digest "
        "and the package digest. The other desktop records describe the downloaded bytes and format only.",
        "- The [system observations](system-apps.json) record the main executable in the AWS simulator for Photos "
        "and the Mac system application for Books. The tested simulator did not include Books. The executables stayed on the host.",
        "- The web archives contain public resources directly linked from the selected entry pages. "
        "The [collector](../scripts/public_client.py) keeps the JavaScript files for four pages. "
        "[Flo’s separate record](../apps/openflo/references/binary.json) also includes the entry HTML and a stylesheet. "
        "These files were saved without running their code. They do not establish account behavior or mobile implementation.",
        "- Duskvale and Kiteyard have original mechanics, assets and playtest records. Performance reports identify "
        "the renderer and viewport for each run.",
        "", "## Verification", "",
        "Run the following from the repository root. The first command checks public metadata and this table. "
        "The second requires the complete private Linux cache, Python environments for all 20 folders and dpkg-deb.",
        "", "~~~sh", ".venv/bin/python scripts/acquisition.py", ".venv/bin/python scripts/acquisition.py --audit",
        "~~~", "",
        "The private audit checks file hashes, package metadata, the contents of every web archive, "
        "all store and preview hashes and the readability of the indexed images. "
        "A replacement artifact needs a separate review before the inventory is refreshed with --write.",
    ])
    return "\n".join(lines) + "\n"


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    group = cli.add_mutually_exclusive_group()
    group.add_argument("--write", action="store_true")
    group.add_argument("--audit", action="store_true")
    args = cli.parse_args()
    rows = inventory(args.audit or args.write)
    body = json.dumps(rows, indent=2, ensure_ascii=False) + "\n"
    guide = document(rows)
    if args.write:
        CATALOG.write_text(body, encoding="utf-8")
        GUIDE.write_text(guide, encoding="utf-8")
    else:
        check(CATALOG.read_text(encoding="utf-8") == body, "Inventory drift")
        check(GUIDE.read_text(encoding="utf-8") == guide, "Guide drift")
    print(len(rows), "projects,", sum("artifact" in row for row in rows.values()), "artifacts,",
          sum(row.get("storeImages", 0) for row in rows.values()), "store images")


if __name__ == "__main__":
    main()
