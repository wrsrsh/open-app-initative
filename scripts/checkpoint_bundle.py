"""Export named screenshots and the screen recording from one EC2 Mac test run.

This reads xcresulttool's manifest. A planned gesture can add one frame from
the screen recording with its frame number and both bounding screenshots.
Diagnostic screenshots are never used as checkpoints.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import zipfile

from PIL import Image
from held_gestures import extract


def read(path, default=""):
    return path.read_text().strip() if path.is_file() else default


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def prepare(run: Path) -> dict:
    folder = run / "attachments"
    rows = json.loads(read(folder / "manifest.json", "[]"))
    out = run / "screens"
    out.mkdir(exist_ok=True)
    seen = set()
    captures, failures = [], []
    epoch = float(read(run / "video-epoch.txt", "0"))
    pattern = re.compile(r"^([A-Za-z0-9][A-Za-z0-9_-]{0,119})--at-(\d{13})(?:\D|$)")
    for test in rows:
        test_name = test.get("testIdentifier") or test.get("testName") or "unknown"
        for item in test["attachments"]:
            name = item["suggestedHumanReadableName"]
            file = item["exportedFileName"]
            if Path(file).name != file:
                raise ValueError("Attachment name must not contain a directory")
            src = folder / file
            m = pattern.match(name)
            if not m:
                if item.get("isAssociatedWithFailure") and src.suffix.lower() in {".png", ".jpg", ".jpeg"}:
                    target = run / ("diagnostic-%02d" % (len(failures)+1) + src.suffix)
                    shutil.copyfile(src, target)
                    failures.append({"file": target.name, "test": test_name})
                continue
            key, time_ms = m.groups()
            if key in seen:
                raise ValueError(f"Duplicate capture {key}, choose distinct names in UI tests")
            seen.add(key)
            with Image.open(src) as im:
                width, height = im.size
                fmt = im.format
                im.verify()
            if fmt not in ("PNG", "JPEG"):
                raise ValueError(f"Unexpected image format {fmt}")
            dest = out / (key + (".png" if fmt == "PNG" else ".jpg"))
            shutil.copyfile(src, dest)
            t = round(int(time_ms) / 1000 - epoch, 3) if epoch else None
            captures.append({"name": key, "file": "screens/" + dest.name, "test": test_name,
                             "width": width, "height": height, "elapsed": t,
                             "timestamp": int(time_ms), "sha256": digest(dest), "origin": "XCTest"})
    captures.sort(key=lambda item: item["timestamp"])
    media = run / "flow.mp4"
    movie = {"file": media.name, "sha256": digest(media)} if media.is_file() else None
    scheme = read(run / "scheme.txt")
    gestures = extract(run, scheme, captures, movie, epoch, digest)
    captures.extend(gestures)
    captures.sort(key=lambda item: item["timestamp"])
    metadata = {
        "schema": 2, "name": run.name, "scheme": scheme,
        "recordingFrames": len(gestures), "testScreens": len(captures) - len(gestures),
        "status": read(run / "status.txt", "Incomplete"),
        "device": json.loads(read(run / "device.json", "{}")),
        "xcode": read(run / "xcode.txt").splitlines(), "macOS": read(run / "macos.txt").splitlines(),
        "start": read(run / "start.txt"), "end": read(run / "end.txt"),
        "selected": read(run / "selected.txt").splitlines(),
        "video": movie,
        "captures": captures, "diagnostics": failures
    }
    (run / "capture.json").write_text(json.dumps(metadata, indent=2) + "\n")
    print(run.name, metadata["status"], len(captures), "checkpoints,", len(failures), "diagnostics")
    if rows and not captures:
        print("No named captures. First suggested names", [row["suggestedHumanReadableName"][:75] for row in rows[0]["attachments"][:3]])
    return metadata


def package(run: Path):
    meta = prepare(run)
    path = run.with_suffix(".zip")
    files = ["capture.json", "device.json", "summary.json", "flow.mp4", "status.txt", "build.log",
             "test.log", "recorder.log", "export.log", "final.png", "attachments/manifest.json"]
    files += [row["file"] for row in meta["captures"] + meta["diagnostics"]]
    with zipfile.ZipFile(path, "w") as archive:
        for rel in files:
            src = run / rel
            if src.is_file():
                archive.write(src, rel, compress_type=zipfile.ZIP_DEFLATED if src.suffix in (".json", ".txt", ".log") else zipfile.ZIP_STORED)
    checksum = digest(path)
    path.with_suffix(".sha256").write_text(checksum + "  " + path.name + "\n")
    print(checksum, path.name, path.stat().st_size)


def unpack(path: Path):
    expected, name = path.with_suffix(".sha256").read_text().split()
    if name != path.name or expected != digest(path):
        raise ValueError("Transport checksum does not match")
    run = path.with_suffix("")
    run.mkdir()
    with zipfile.ZipFile(path) as archive:
        for name in archive.namelist():
            if Path(name).is_absolute() or ".." in Path(name).parts or "\\" in name:
                raise ValueError("Invalid member")
        archive.extractall(run)
    meta = json.loads((run / "capture.json").read_text())
    for row in meta["captures"] + ([meta["video"]] if meta.get("video") else []):
        if digest(run / row["file"]) != row["sha256"]:
            raise ValueError("Media verification failed")
    print(run.name, meta["status"], len(meta["captures"]), "captures verified")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run", type=Path, help="Test run directory, or an exported ZIP for unpack")
    parser.add_argument("--unpack", action="store_true")
    args = parser.parse_args()
    if args.unpack:
        unpack(args.run)
    else:
        package(args.run)
