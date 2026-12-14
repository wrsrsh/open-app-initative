"""Save only the public JavaScript files directly linked from an unsigned entry page.

Keep third-party material in the ignored cache. No page is run, form submitted,
login attempted, authenticated cookie used, or dynamically loaded resource requested.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from html.parser import HTMLParser
import json
from pathlib import Path
from urllib.parse import urljoin, urlsplit
import zipfile

import requests

PROJECT = Path(__file__).resolve().parents[1]
PAGES = {
    "openheadspace": ("https://www.headspace.com/", {"www.headspace.com", "static.headspace.com"}),
    "openduolingo": ("https://www.duolingo.com/", {"d35aaqx5ub95lt.cloudfront.net"}),
    "openpinterest": ("https://www.pinterest.com/", {"s.pinimg.com"}),
    "openmercury": ("https://app.mercury.com/login", {"app.mercury.com", "cdn.mercury.com"}),
}


class Scripts(HTMLParser):
    def __init__(self, url, hosts):
        super().__init__()
        self.page = url
        self.hosts = hosts
        self.urls = []

    def handle_starttag(self, tag, attrs):
        src = dict(attrs).get("src")
        if tag != "script" or not src:
            return
        url = urljoin(self.page, src)
        parts = urlsplit(url)
        if (parts.scheme == "https" and parts.netloc in self.hosts and
                parts.path.endswith((".js", ".mjs")) and not parts.fragment and
                url not in self.urls and len(self.urls) < 120):
            self.urls.append(url)


def fetch(url, limit, kind):
    with requests.get(url, stream=True, allow_redirects=False, timeout=(10, 45)) as r:
        if r.status_code != 200:
            raise ValueError(f"status {r.status_code}")
        content = r.headers.get("content-type", "").lower()
        ok = ("html" in content) if kind == "html" else any(x in content for x in ("javascript", "ecmascript"))
        if not ok:
            raise ValueError("unexpected media type")
        out = bytearray()
        for part in r.iter_content(128 * 1024):
            if len(out) + len(part) > limit:
                raise ValueError("file exceeds the capture limit")
            out.extend(part)
        if not out or kind == "script" and out.lstrip().startswith(b"<"):
            raise ValueError("unexpected file")
        return bytes(out)


def get_script(url):
    try:
        data = fetch(url, 24 * 1024**2, "script")
        return data, ""
    except (ValueError, requests.RequestException) as exc:
        return None, type(exc).__name__


def capture(slug):
    page, hosts = PAGES[slug]
    destination = PROJECT / "apps" / slug / "artifacts" / "web"
    destination.mkdir(mode=0o700, parents=True, exist_ok=True)
    raw = fetch(page, 8 * 1024**2, "html")
    parser = Scripts(page, hosts)
    parser.feed(raw.decode("utf-8", errors="replace"))
    manifest = {"entry": page, "matched": len(parser.urls), "scripts": [], "skipped": []}
    bundle = destination / "web.part"
    count = 0
    with ThreadPoolExecutor(max_workers=3) as executor, zipfile.ZipFile(bundle, "w") as z:
        for i, (url, result) in enumerate(zip(parser.urls, executor.map(get_script, parser.urls)), 1):
            data, reason = result
            if not data:
                manifest["skipped"].append([i, reason])
                continue
            count += len(data)
            if count > 180 * 1024**2:
                raise ValueError("page exceeds the capture limit")
            digest = sha256(data).hexdigest()
            name = f"{i:03}-{digest[:12]}.js"
            file = zipfile.ZipInfo(name)
            file.external_attr = 0o100600 << 16
            z.writestr(file, data)
            manifest["scripts"].append({"source": url.split("?")[0], "file": name,
                                        "sha256": digest, "bytes": len(data)})
    if not manifest["scripts"]:
        bundle.unlink(missing_ok=True)
        print(slug, "No public scripts with the expected media type", len(parser.urls), flush=True)
        return
    with zipfile.ZipFile(bundle) as z:
        for item in manifest["scripts"]:
            assert sha256(z.read(item["file"])).hexdigest() == item["sha256"]
    manifest["sha256"] = sha256(bundle.read_bytes()).hexdigest()
    manifest["bytes"] = bundle.stat().st_size
    out = destination / ("entry-" + manifest["sha256"][:12])
    if out.with_suffix(".zip").exists():
        if sha256(out.with_suffix(".zip").read_bytes()).hexdigest() != manifest["sha256"]:
            raise ValueError("existing cache file differs")
        bundle.unlink()
    else:
        bundle.rename(out.with_suffix(".zip"))
    out.with_suffix(".json").write_text(json.dumps(manifest, indent=2) + "\n")
    print(slug, len(manifest["scripts"]), "of", len(parser.urls), manifest["bytes"], manifest["sha256"], flush=True)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("apps", nargs="+", choices=PAGES)
    for app in cli.parse_args().apps:
        capture(app)
