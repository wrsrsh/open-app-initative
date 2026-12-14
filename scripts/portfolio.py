"""Run one independent, local source and media review per Open Apps project."""
from __future__ import annotations

import argparse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import datetime, timezone
from hashlib import file_digest
from html import escape
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import threading
import traceback
from urllib.parse import quote
import zipfile

import case_coverage
from review import public_link, read_json, score, ticket_list

ROOT = Path(__file__).resolve().parents[1]


def stamp():
    return datetime.now(timezone.utc).isoformat(timespec="milliseconds")


def dump(path, data):
    tmp = path.with_suffix(path.suffix + ".new")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    tmp.replace(path)


def sha(path):
    with path.open("rb") as handle:
        return file_digest(handle, "sha256").hexdigest()


def private_path(root, value):
    """Constrain links to real files within this review's own input directory."""
    if not isinstance(value, str) or not value or "\\" in value:
        raise ValueError("Bad media path")
    if any(p in ("", ".", "..") for p in value.split("/")):
        raise ValueError("Noncanonical path")
    target = root / value
    if target.is_symlink() or not target.resolve().is_relative_to(root.resolve()) or not target.is_file():
        raise ValueError("Missing or external media")
    return target


def relative(file, out):
    return quote(os.path.relpath(file.resolve(), out.resolve()), safe="/.-_")


def verify_movie(path):
    info = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-show_entries", "format=duration:stream=codec_type,codec_name,width,height",
        "-of", "json", str(path)
    ], text=True))
    duration = float(info["format"]["duration"])
    codecs = [a["codec_name"] for a in info["streams"] if a["codec_type"] in {"audio", "video"}]
    if not codecs or not 0 < duration < float("inf"):
        raise ValueError("Empty recording")
    return dict(seconds=round(duration, 3), codecs=codecs)


def media_report(folder):
    assets = []
    for path in sorted((folder / "Sources").rglob("*")):
        if path.suffix.lower() not in {".m4a", ".mp3", ".mp4", ".wav", ".caf", ".mov", ".aac"}:
            continue
        if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(folder.resolve()):
            raise ValueError("Untrusted bundled media")
        assets.append(dict(name=path.relative_to(folder).as_posix(), sha256=sha(path),
                           bytes=path.stat().st_size, **verify_movie(path)))
    return assets


def upright(folder, info):
    """Use a verified tablet presentation without changing the original measurements."""
    view = folder / "landscape"
    if not view.exists():
        return {}
    if view.is_symlink() or not view.is_dir():
        raise ValueError("External tablet presentation")
    presentation = read_json(private_path(view, "comparison.json"))
    if (presentation.get("run") != info["run"] or presentation.get("app") != info["app"]
            or presentation["presentation"].get("degreesCounterclockwise") != 90
            or presentation["recording"].get("sourceSHA256") != info["recording"]["sha256"]):
        raise ValueError("Wrong tablet presentation")
    movie = private_path(view, "flow.mp4")
    if sha(movie) != presentation["recording"]["sha256"]:
        raise ValueError("Changed upright recording")
    files = {}
    if len(info["screens"]) != len(presentation["screens"]):
        raise ValueError("Incomplete tablet presentation")
    for raw, shown in zip(info["screens"], presentation["screens"], strict=True):
        if (raw["name"] != shown["name"] or shown.get("sourceSHA256") != raw["sha256"]
                or (raw["width"], raw["height"]) != (shown["height"], shown["width"])
                or shown.get("elapsed") != raw.get("elapsed")):
            raise ValueError("Tablet original mismatch")
        still = private_path(view, shown["file"])
        if still.suffix.lower() != ".png" or sha(still) != shown["sha256"]:
            raise ValueError("Changed upright screen")
        files[raw["name"]] = (still, movie)
    return files


def observations(slug, name, base, out, allowed):
    if not case_coverage.RUN.fullmatch(name):
        raise ValueError("Invalid recording")
    folder = base / name
    if folder.is_symlink():
        raise ValueError("External recording")
    raw = read_json(folder / "comparison.json")
    if raw["app"] != slug or raw["run"] != name:
        raise ValueError("Mismatched review")
    film = private_path(folder, "flow.mp4")
    recording = raw.get("recording") or {}
    if recording.get("file") != film.name or sha(film) != recording.get("sha256"):
        raise ValueError("Recording checksum mismatch")
    alternate = upright(folder, raw)
    ticket_for = defaultdict(set)
    count = 0
    idx = folder / "issues/index.json"
    if idx.exists():
        plan = read_json(idx)
        if plan["app"] != slug or plan["run"] != name:
            raise ValueError("Mismatched ticket export")
        for ticket in plan["issues"]:
            key = ticket["ticket"]
            if key not in allowed:
                raise ValueError("Ticket belongs to a different app")
            for item in ticket.get("outputs", []):
                if sha(private_path(folder, item["file"])) != item["sha256"]:
                    raise ValueError("Damaged feature attachment")
                count += 1
            for label in ticket.get("captures", []):
                ticket_for[label].add(key)
    result = []
    registered = set()
    for item in raw["screens"]:
        label = item["name"]
        if not case_coverage.LABEL.fullmatch(label) or label in registered:
            raise ValueError("Ambiguous label")
        registered.add(label)
        file = private_path(folder, item["file"])
        if file.suffix.lower() != ".png":
            raise ValueError("Unexpected screen type")
        if sha(file) != item.get("sha256"):
            raise ValueError("Screenshot checksum mismatch for " + label)
        file, video = alternate.get(label, (file, film))
        value = score(item.get("score"))
        ref = item.get("reference")
        fingerprint = item.get("referenceSHA256")
        if value is not None and not (ref and re.fullmatch(r"[a-f0-9]{64}", fingerprint or "")):
            raise ValueError("A score needs an identified reference")
        at = item.get("elapsed")
        movie = None
        if not item.get("timingReview") and isinstance(at, (int, float)) and 0 <= at < float("inf"):
            movie = relative(video, out) + f"#t={at:.3f}"
        result.append(dict(run=name, label=label, score=value, reference=ref, fingerprint=fingerprint,
                           test=item.get("test", "").split("/")[-1].removesuffix("()"),
                           source=public_link(item.get("source")), still=relative(file, out), film=movie,
                           gap=item.get("biggestColorGap") or item.get("visualReason") or
                               item.get("exclusionReason") or "",
                           tickets=sorted(ticket_for[label])))
    return result, count


def reference_images(rows, library, out):
    """Match the exact captured reference file within one app's private library."""
    by_digest = defaultdict(list)
    for row in rows:
        digest = row.get("fingerprint")
        if digest:
            by_digest[digest].append(row)
    if not by_digest:
        return 0, 0
    if library.is_symlink():
        raise ValueError("Unexpected reference library link")
    missing = set(by_digest)
    for file in sorted(library.rglob("*")):
        if file.suffix.lower() not in {".png", ".jpg", ".jpeg", ".webp"} or not file.is_file():
            continue
        if file.is_symlink() or not file.resolve().is_relative_to(library.resolve()):
            raise ValueError("Unexpected reference image link")
        key = sha(file)
        if key not in missing:
            continue
        for row in by_digest[key]:
            row["example"] = relative(file, out)
        missing.remove(key)
        if not missing:
            break
    return len(by_digest) - len(missing), len(by_digest)


def changes(rows):
    """Keep every state, carry a delta only across identical inputs, and mark the newest."""
    previous = {}
    latest = {}
    for item in rows:
        state = item["label"]
        key = state, item.get("reference"), item.get("fingerprint")
        if state in latest:
            latest[state]["latest"] = False
        latest[state] = item
        item["latest"] = True
        if item.get("score") is not None and all(key):
            older = previous.get(key)
            if older and older["run"] != item["run"]:
                item["before"] = older["still"]
                item["priorRun"] = older["run"]
                item["difference"] = round(item["score"] - older["score"], 2)
            previous[key] = item
    return rows


def ios_report(source, app, name, history, out, allowed):
    base = source / "checkpoints"
    runs = list(history["runs"])
    audit = case_coverage.app_report(source, app, name, runs, set(runs))
    rows = []
    problems = []
    outputs = 0
    for run in runs:
        try:
            screens, count = observations(app, run, base, out, allowed)
            rows.extend(screens)
            outputs += count
        except (ValueError, KeyError, TypeError, OSError) as err:
            problems.append(dict(run=run, error=str(err)))
    outstanding = [entry for entry in audit["methods"] if entry["state"] not in case_coverage.MATCHED]
    return dict(rows=changes(rows), counts=audit["counts"], tests=outstanding, checkpoints=audit["checkpoints"],
                attachments=outputs, problems=problems, runs=len(runs))


def game_report(source, slug, name, out):
    packages = read_json(source / "scripts/games/releases.json")
    verified = []
    for key, receipt in packages.items():
        if not key.startswith("checkpoints/"):
            raise ValueError("Unexpected package root")
        package = private_path(source / "checkpoints", key.removeprefix("checkpoints/"))
        if package.stat().st_size != receipt["bytes"] or sha(package) != receipt["sha256"]:
            raise ValueError("Archive hash mismatch")
        with zipfile.ZipFile(package) as archive:
            if archive.namelist().count(name + ".html") != 1 or archive.testzip():
                raise ValueError("Invalid offline release")
            verified.append(dict(release=package.parent.name, sha256=receipt["sha256"],
                                 commit=receipt[name.lower()], link=relative(package, out)))
    if not verified:
        raise ValueError("No offline releases")
    recent = verified[-1]["release"]
    cases = ["play", "upgrade", "drawings" if slug == "openvoxel" else "crossings"]
    rows, clips = [], []
    for case in cases:
        folder = source / "checkpoints" / (recent + "-" + case)
        if not folder.is_dir() or folder.is_symlink():
            continue
        for file in sorted(folder.iterdir()):
            if case in ("play", "upgrade") and not file.name.lower().startswith(name.lower()):
                continue
            if not re.fullmatch(r"[\w.-]+\.(png|webm)", file.name):
                continue
            target = private_path(folder, file.name)
            if file.suffix == ".webm":
                clips.append(dict(link=relative(target, out), title=case + " · " + file.stem,
                                  sha256=sha(target), **verify_movie(target)))
            else:
                rows.append(dict(label=file.stem, run=folder.name, still=relative(target, out), latest=True,
                                 score=None, test=case, tickets=[], sha256=sha(target)))
    return dict(rows=rows, releases=verified, clips=clips, runs=len(verified), problems=[], tests=[])


def game_session(slug, out):
    """Collect the current browser run independently of the prior release archive."""
    folder = out / (slug + "-play")
    if folder.is_symlink() or not folder.is_dir():
        raise ValueError("Browser session missing")
    profiles = []
    if slug == "openvoxel":
        data = read_json(private_path(folder, "checksums.json"))
        for mode in ("expedition", "free-build"):
            profiles.append((folder, mode, data[mode], mode + ".webm"))
    elif slug == "openplay":
        for mode in ("desktop", "touch"):
            sub = folder / mode
            if sub.is_symlink():
                raise ValueError("External browser profile")
            data = read_json(private_path(sub, "journey.json"))
            profiles.append((sub, mode, data["frames"], "play.webm"))
    else:
        raise ValueError("Invalid original game")
    rows, clips, seen = [], [], set()
    for root, mode, images, movie in profiles:
        if not images:
            raise ValueError("Missing browser screenshots")
        track = private_path(root, movie)
        title = "Current build · " + mode
        clips.append(dict(title=title, link=relative(track, out), sha256=sha(track), **verify_movie(track)))
        for label, expected in sorted(images.items()):
            if not re.fullmatch(r"[a-zA-Z0-9_-]+", label):
                raise ValueError("Invalid gameplay capture")
            file = private_path(root, label + ".png")
            if file in seen or sha(file) != expected:
                raise ValueError("Repeated or changed gameplay capture")
            seen.add(file)
            rows.append(dict(label=mode + "-" + label, run="Current build", test=mode, latest=True,
                             score=None, still=relative(file, out), film=relative(track, out),
                             sha256=expected, tickets=[]))
    return rows, clips


def make_page(out, slug, results):
    template = (ROOT / "scripts/portfolio.html").read_text(encoding="utf-8")
    safe = json.dumps(results, ensure_ascii=True, separators=(",", ":"), allow_nan=False).replace("<", "\\u003c")
    (out / (slug + ".html")).write_text(template.replace("/*RESULTS*/", safe), encoding="utf-8")


def check_app(source, slug, project, history, out, checks, gate, revision, reference_apps=None):
    name = project["name"]
    folder = source / "apps" / slug
    data = dict(slug=slug, name=name, revision=revision, started=stamp(), rows=[], tests=[], problems=[])
    dump(out / (slug + ".started.json"), dict(started=data["started"], slug=slug, revision=revision))
    gate.wait(timeout=90)
    print(data["started"], "START", slug, flush=True)
    log = out / (slug + ".log")
    process = None
    with log.open("wb") as handle:
        try:
            if checks:
                process = subprocess.Popen(["bash", str(ROOT / "scripts/portable_checks.sh"), slug],
                                           cwd=source, env={**os.environ, "OPENAPPS_RESULTS": str(out)},
                                           stdout=handle, stderr=subprocess.STDOUT,
                                           stdin=subprocess.DEVNULL)
            url, ticket, group = ticket_list(folder)
            data.update(project=url, ticket=ticket)
            if project.get("original"):
                data.update(game_report(source, slug, name, out))
            else:
                allowed = {f"HUG-{number}" for number, _ in group} | {f"HUG-{ticket}"}
                data.update(ios_report(source, slug, name, history, out, allowed))
                data["assets"] = media_report(folder)
                if reference_apps is not None:
                    app_path = reference_apps / slug
                    if app_path.is_symlink():
                        raise ValueError("Unexpected application path")
                    count, total = reference_images(data["rows"], app_path / "references", out)
                    data["examples"] = dict(found=count, total=total)
        except Exception as error:
            data["problems"].append(dict(error=str(error)))
            handle.write(traceback.format_exc().encode())
        finally:
            data["exit"] = process.wait() if process else None
    if checks and project.get("original") and data.get("exit") == 0 and not data["problems"]:
        try:
            rows, clips = game_session(slug, out)
            data["rows"] = rows + data["rows"]
            data["clips"] = clips + data["clips"]
        except (ValueError, KeyError, TypeError, OSError, subprocess.SubprocessError) as error:
            data["problems"].append(dict(error=str(error)))
    data["finished"] = stamp()
    dump(out / (slug + ".json"), data)
    make_page(out, slug, data)
    ok = not data["problems"] and data["exit"] in (None, 0)
    print(data["finished"], "DONE" if ok else "REVIEW", slug, len(data["rows"]), flush=True)
    return slug, ok, data


def board(out, rows, revision):
    links = []
    for slug, (ok, item) in sorted(rows.items()):
        counts = item.get("counts")
        label = (f'{counts["matched"]} of {counts["tests"]} historical tests' if counts
                 else f'{len(item.get("releases", []))} verified releases')
        n = len(item["rows"])
        state = "Review required" if not ok else "Checked"
        links.append(f'<a href="{slug}.html"><small>{state} · {n} screens</small>'
                     f'<strong>{escape(item["name"])}</strong><span>{label}</span></a>')
    page = """<!doctype html><html lang=en><meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1">
<title>Open Apps · Parallel review</title><style>
body{background:#f4f3ee;color:#112c34;font:16px/1.55 system-ui;max-width:1160px;margin:5vw auto;padding:0 20px}
h1{font:600 clamp(35px,6vw,74px)/1.05 Georgia;letter-spacing:-.04em;margin:10px 0}
main{display:grid;grid-template-columns:repeat(auto-fill,minmax(237px,1fr));gap:15px;margin-top:35px}
a{padding:18px;background:white;border-radius:15px;color:inherit;text-decoration:none;box-shadow:0 2px 8px #1231}
a:hover,a:focus{outline:3px solid #16876b}strong{display:block;margin:12px 0;font-size:21px}
small{color:#126450}span{font-size:14px}p{max-width:68ch}
code{overflow-wrap:anywhere;font-size:13px;color:#46645c}
@media(max-width:460px){body{padding:0 15px}main{grid-template-columns:minmax(0,1fr)}}</style>
<small>OPEN APPS · PRIVATE REVIEW</small><h1>Project workbench</h1>
<p>Each project links to its source checks and recordings. Historical passes can span multiple builds.
A passing source check does not prove the current build passed on a device.</p>"""
    page += f"<code>{escape(revision)}</code><main>" + "".join(links) + "</main></html>"
    temp = out / "index.tmp"
    temp.write_text(page, encoding="utf-8")
    temp.replace(out / "index.html")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--app", action="append", default=[])
    parser.add_argument("--reference-apps", type=Path, help="Link exact matches under a local apps directory")
    parser.add_argument("--check", action="store_true", help="Also run the app's compile and portable test commands")
    args = parser.parse_args()
    if not re.fullmatch("[a-f0-9]{7,40}", args.revision):
        parser.error("Supply the source revision")
    source = args.source.resolve()
    libraries = args.reference_apps.resolve() if args.reference_apps else None
    if libraries and not libraries.is_dir():
        parser.error("Missing private apps directory")
    projects = read_json(source / "docs/projects.json")
    notes = read_json(source / "docs/checkpoints.json")
    names = sorted(set(args.app or projects))
    if any(not re.fullmatch("open[a-z]+", s) or s not in projects for s in names):
        parser.error("Unknown application")
    os.umask(0o077)
    out = args.out.resolve()
    if out.parent != (source / "checkpoints").resolve():
        parser.error("Choose a new private directory directly below checkpoints")
    out.mkdir(mode=0o700, exist_ok=False)
    gate = threading.Barrier(len(names))
    results = {}
    with ThreadPoolExecutor(max_workers=len(names)) as pool:
        jobs = [pool.submit(check_app, source, s, projects[s], notes.get(s), out, args.check, gate, args.revision, libraries)
                for s in names]
        for future in as_completed(jobs):
            slug, ok, data = future.result()
            results[slug] = ok, data
            board(out, results, args.revision)
    print(len(results), "projects finished,", sum(1 for ok, _ in results.values() if not ok), "require review")
    return 0 if all(ok for ok, _ in results.values()) else 1


if __name__ == "__main__":
    sys.exit(main())
