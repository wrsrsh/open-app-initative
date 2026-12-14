"""Upload only reviewed evidence to existing Hug issues through an authorized MCP session."""
from __future__ import annotations
import asyncio
import hashlib
import json
from pathlib import Path
from urllib.parse import urlparse
import zipfile

from linear_sync import ROOT, call, uid, collect, hashed

TYPES = {".png": "image/png", ".jpeg": "image/jpeg", ".jpg": "image/jpeg", ".mp4": "video/mp4",
         ".md": "text/markdown", ".csv": "text/csv", ".zip": "application/zip",
         ".m4a": "audio/mp4", ".wav": "audio/wav", ".pdf": "application/pdf", ".json": "application/json"}


async def check_issue(sync, app, identifier):
    project = sync.ledger[app]
    entry = next((item for item in project["issues"].values() if item["id"] == identifier), None)
    if not entry:
        raise ValueError("Unknown issue for project")
    issue = await call(sync.session, "get_issue", id=identifier, fields=["uuid", "teamId", "projectId", "attachments", "url"])
    if (issue["teamId"] != sync.team_id or issue["id"] != identifier or issue["projectId"] != project["uuid"]
            or issue["uuid"] != entry["uuid"] or not issue["url"].startswith(sync.prefix + "issue/" + sync.team_key + "-")):
        raise ValueError("Team, issue or project changed")
    return issue


async def attachment_matches(sync, app, issue, title):
    """Resolve an earlier verified upload beyond the issue's fifty most recent attachments."""
    identifier = issue["id"]
    visible = issue.get("attachments") or []
    matches = [row for row in visible if row.get("title") == title]
    receipt = sync.ledger[app].get("attachments", {}).get(f"{identifier}/{title}")
    known = receipt and receipt.get("id")
    if matches:
        if known and (len(matches) != 1 or matches[0]["id"] != known):
            raise ValueError("Stored attachment identity changed")
        return matches
    if len(visible) < 50 or not known:
        return []
    # The issue was checked against the project and team before this lookup.
    # Use the recorded attachment ID only. Do not download files or log their URLs.
    older = await call(sync.session, "get_attachment", id=known, format="url")
    if older.get("id") != known or older.get("title") != title:
        raise ValueError("Archived attachment identity changed")
    return [older]


async def stream(path):
    with path.open("rb") as f:
        while block := f.read(1024 * 256):
            yield block


async def send(prepared, path):
    import httpx  # Only the authenticated transfer client needs the HTTP dependency.
    req = prepared["uploadRequest"]
    target = urlparse(req["url"])
    asset = urlparse(prepared["assetUrl"])
    if (req["method"] != "PUT" or target.scheme != "https" or target.netloc != "storage.googleapis.com"
        or asset.scheme != "https" or asset.netloc != "uploads.linear.app" or asset.query):
        raise ValueError("Unexpected Linear storage destination")
    headers = {k.lower(): v for k, v in req["headers"].items()}
    if {"authorization", "host", "cookie"} & headers.keys():
        raise ValueError("Unexpected request header")
    headers["content-length"] = str(path.stat().st_size)
    async with httpx.AsyncClient(timeout=httpx.Timeout(180.0, connect=40.0), follow_redirects=False) as client:
        for attempt in range(4):
            try:
                reply = await client.put(req["url"], headers=headers, content=stream(path))
                if reply.status_code in [200, 201, 204]:
                    return
                if reply.status_code < 500 and reply.status_code not in (408, 429):
                    raise ValueError(f"Upload refused, HTTP {reply.status_code}")
            except httpx.TransportError as exc:
                print(path.name, "transport", type(exc).__name__, "attempt", attempt+1, flush=True)
            if attempt < 3:
                await asyncio.sleep(2 ** (attempt + 1))
    raise ValueError("Could not transfer evidence")


def check_portable_build(path):
    """Only a reviewed byte-for-byte release can be sent as a playable collection."""
    releases = json.loads((ROOT / "scripts/games/releases.json").read_text())
    rel = path.relative_to(ROOT).as_posix()
    release = releases.get(rel)
    if not release:
        raise ValueError("Unknown collection release")
    if path.stat().st_size != release["bytes"]:
        raise ValueError("Unexpected collection length")
    with path.open("rb") as data:
        if hashlib.file_digest(data, "sha256").hexdigest() != release["sha256"]:
            raise ValueError("Collection differs from the reviewed build")
    with zipfile.ZipFile(path) as bundle:
        files = ["Duskvale.html", "Kiteyard.html", "README.txt", "index.html", "serve.py"]
        if sorted(bundle.namelist()) != sorted([*files, "SHA256SUMS"]):
            raise ValueError("Unexpected collection files")
        if sum(i.file_size for i in bundle.infolist()) > 4 * 1024**2:
            raise ValueError("Collection is larger than the reviewed format")
        expected = "".join(f"{hashlib.sha256(bundle.read(f)).hexdigest()}  {f}\n" for f in files)
        if bundle.read("SHA256SUMS") != expected.encode():
            raise ValueError("Collection contents differ from the manifest")
    return path


def approve_path(file):
    path = Path(file).resolve(strict=True)
    if path.suffix.lower() not in TYPES or not path.is_relative_to(ROOT):
        raise ValueError("Unsupported file type or workspace location")
    rel = path.relative_to(ROOT)
    if (rel.parts[0] != "checkpoints" and not (rel.parts[0] == "apps" and rel.parts[2] in {"docs", "Sources"})):
        raise ValueError("Only build or project evidence is eligible")
    if set(rel.parts) & {"references", "artifacts", ".work", "attachments", "Tests.xcresult"}:
        raise ValueError("Private source material is not eligible")
    if path.name.startswith("diagnostic-") or not path.is_file():
        raise ValueError("Unreviewed diagnostics")
    if path.name == "Duskvale-and-Kiteyard.zip":
        return check_portable_build(path)
    if path.suffix == ".zip":
        with zipfile.ZipFile(path) as z:
            allowed = {"index.html", "comparison.json", "capture.json", "screens.csv", "flows.csv", "motion.csv", "flow.mp4"}
            names = z.namelist()
            if len(names) != len(set(names)):
                raise ValueError("Duplicate evidence entry")
            if "capture-original.json" in names:
                aligned = json.loads(z.read("capture.json"))
                raw_bytes = z.read("capture-original.json")
                raw = json.loads(raw_bytes)
                recorded = aligned.get("alignment", {}).get("rawManifestSHA256")
                def originals(data):
                    return [(row["name"], row["file"], row["sha256"], row["timestamp"], row["test"])
                            for row in data["captures"] if row.get("origin") != "recording"]
                if (hashlib.sha256(raw_bytes).hexdigest() != recorded or raw.get("alignment") or
                        any(raw.get(k) != aligned.get(k) for k in ("name", "scheme", "device", "video", "diagnostics")) or
                        not set(raw).issubset(set(aligned)) or originals(raw) != originals(aligned)):
                    raise ValueError("Original manifest disagrees with the reviewed capture")
                allowed.add("capture-original.json")
            if any(not (f in allowed or (Path(f).parent == Path("screens") and Path(f).suffix in (".png", ".jpg")
                                         and ".." not in f and chr(92) not in f and not Path(f).name.startswith("diagnostic-")))
                   for f in names):
                raise ValueError("ZIP contains other material")
    return path


async def attach(sync, app, identifier, file, title, subtitle="", filename=None):
    path = approve_path(file)
    with path.open("rb") as f:
        digest = hashlib.file_digest(f, "sha256").hexdigest()
    issue = await check_issue(sync, app, identifier)
    key = f"{identifier}/{title}"
    log = sync.ledger[app].setdefault("attachments", {})
    matches = await attachment_matches(sync, app, issue, title)
    if matches:
        if key not in log or log[key]["sha256"] != digest or len(matches) != 1:
            raise ValueError("Unverified title collision, preserve earlier uploads")
        log[key]["id"] = matches[0]["id"]
        sync.save()
        print("Already verified", identifier, title, flush=True)
        return matches[0]["id"]
    if key in log and log[key].get("id"):
        raise ValueError("Previously attached content is absent")
    params = {"issue": identifier, "filename": filename or path.name, "title": title,
              "contentType": TYPES[path.suffix.lower()], "size": path.stat().st_size}
    if subtitle:
        params["subtitle"] = subtitle
    prepared = await call(sync.session, "prepare_attachment_upload", **params)
    if prepared["finalize"]["tool"] != "create_attachment_from_upload" or prepared["issueId"] not in (identifier, issue["uuid"]):
        raise ValueError("Attachment destination changed")
    await send(prepared, path)
    log[key] = {"sha256": digest, "size": params["size"], "filename": params["filename"]}
    sync.save()
    finalize = {k: params[k] for k in ("issue","title","subtitle") if k in params}
    await call(sync.session, "create_attachment_from_upload", assetUrl=prepared["assetUrl"], **finalize)
    check = await check_issue(sync, app, identifier)
    saved = [r for r in check.get("attachments") or [] if r.get("title") == title]
    if len(saved) != 1:
        raise ValueError("Uploaded attachment was not confirmed")
    log[key]["id"] = saved[0]["id"]
    sync.save()
    print("Verified", identifier, title, params["size"], flush=True)
    return saved[0]["id"]


async def checkpoint(sync, app, issue_id, run_name):
    folder = ROOT / "checkpoints" / run_name
    info = json.loads((folder / "comparison.json").read_text())
    if info["app"] != app or info["run"] != run_name:
        raise ValueError("Comparison and project mismatch")
    counts = info["summary"]
    prefix = f"{info['scheme']} · {run_name}"
    note = f"{info['status']} · {counts['captures']} captures · {counts['paired']} paired"
    for filename, title in (("flow.mp4", "Walkthrough"), ("screens.csv", "Screen ranking"),
                            ("flows.csv", "Flow ranking"), ("motion.csv", "Motion ranking"),
                            (run_name + "-review.zip", "Review bundle")):
        if filename == "flows.csv" and not counts["flows"]:
            continue
        if filename == "motion.csv" and not info.get("motion", {}).get("intervals"):
            continue
        file = folder / filename
        await attach(sync, app, issue_id, file, prefix + " · " + title, note, filename=run_name + "-" + filename if filename != file.stem + ".zip" else filename)
