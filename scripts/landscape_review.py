"""Build an upright presentation of one wholly landscape iPad workflow.

The simulator records native panel orientation, including its video. Preserve
the source directory, comparison report, aligned metadata and original files.
The presentation is a separate export for review. It never contributes new
observations or scores to a project.
"""
from __future__ import annotations

import argparse
from copy import deepcopy
import json
from pathlib import Path
import re
import subprocess
import tempfile
import zipfile

from PIL import Image

import compare
from issue_evidence import read, sha, validate_run
from motion import movie_info


def dump(path, obj):
    path.write_text(json.dumps(obj, indent=2, ensure_ascii=False) + "\n")


def ensure(condition, message):
    if not condition:
        raise ValueError(message)


def verify_scope(info):
    screens = info["screens"]
    ensure(info["device"]["device"].startswith("iPad") and screens, "Expected an iPad capture")
    ensure(info["summary"]["paired"] == 0 and not info["flows"], "Use the original comparison for paired media")
    ensure(len({r["test"] for r in screens}) == 1 and "Landscape" in screens[0]["test"],
           "Mixed orientation sessions require individual inspection")
    for r in screens:
        ensure(0 < r["width"] < r["height"] and r["file"].endswith(".png")
               and r["origin"] == "XCTest" and not r.get("timingReview")
               and not r.get("reference") and r["score"] is None, "Unexpected capture")


def turn_movie(video, dest):
    before = movie_info(video)
    subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-i", str(video),
                    "-map", "0:v:0", "-map", "0:a?", "-map_metadata", "-1",
                    "-vf", "transpose=cclock", "-c:v", "libx264", "-preset", "veryfast",
                    "-threads", "3", "-crf", "15", "-pix_fmt", "yuv420p", "-c:a", "copy",
                    "-fps_mode", "passthrough", "-movflags", "+faststart", str(dest)], check=True)
    ensure(movie_info(dest) == before, "The frame rate or frame count changed")


def turn_still(src, dest, item):
    # Transpose pixel indices without interpolation or a color conversion.
    with Image.open(src) as im:
        ensure(im.size == (item["width"], item["height"]), "Dimensions changed")
        turned = im.transpose(Image.Transpose.ROTATE_90)
        turned.save(dest, "PNG", compress_level=2)
        with Image.open(dest) as result:
            recovered = result.transpose(Image.Transpose.ROTATE_270)
            ensure(recovered.mode == im.mode and recovered.size == im.size and
                   recovered.tobytes() == im.tobytes(), "Pixel round trip failed")


def create(run, dest):
    folder, info = validate_run(run)
    verify_scope(info)
    source = read(folder / "capture.json")
    original = folder / "capture-original.json"
    ensure(sha(original) == source["alignment"]["rawManifestSHA256"], "Raw capture manifest changed")
    index = read(folder / "issues/index.json")
    ensure(index["sourceSHA256"] == info["recording"]["sha256"], "Issue excerpts have a different source")
    dest.mkdir()
    (dest / "screens").mkdir()
    (dest / "issues").mkdir()
    turn_movie(folder / "flow.mp4", dest / "flow.mp4")
    video = {"file": "flow.mp4", "sha256": sha(dest / "flow.mp4"), "sourceSHA256": info["recording"]["sha256"]}
    meta = deepcopy(source)
    presentation = {"degreesCounterclockwise": 90, "captureSHA256": sha(folder / "capture.json"),
                    "comparisonSHA256": sha(folder / "comparison.json"), "originalManifestSHA256": sha(original),
                    "sourceTiming": meta.pop("alignment")}
    meta.update(presentation=presentation, video=video)
    show = deepcopy(info)
    show.pop("alignment", None)
    show.update(recording=video, presentation=presentation,
                method="Landscape presentation of a tablet recording. All stills are lossless quarter turns. "
                       "Video frame counts, frame rates and checkpoint times are unchanged. "
                       "Original hashes and alignment details are in the capture manifest.")
    screens = {r["name"]: r for r in show["screens"]}
    for row in meta["captures"]:
        src, target = folder / row["file"], dest / row["file"]
        turn_still(src, target, row)
        for record in (row, screens[row["name"]]):
            record.update(origin="Rotated XCTest still", sourceSHA256=record["sha256"],
                          width=record["height"], height=record["width"], sha256=sha(target))
    dump(dest / "capture.json", meta)
    compare.write(dest, show, bundle=True)
    # These clips already passed the same timing gate used in the source index.
    index.update(originalRecordingSHA256=index["sourceSHA256"], sourceSHA256=video["sha256"])
    for ticket in index["issues"]:
        ensure(re.fullmatch(r"HUG-\d+", ticket["ticket"]), "Unexpected issue")
        for item in ticket["outputs"]:
            if item["kind"] == "video":
                ensure(item["file"] == f'issues/{ticket["ticket"]}.mp4', "Unexpected issue path")
                src = folder / item["file"]
                ensure(sha(src) == item["sha256"], "Issue excerpt changed")
                turn_movie(src, dest / item["file"])
            else:
                screen = screens[item["name"]]
                ensure(item["file"] == screen["file"] and item["sha256"] == screen["sourceSHA256"],
                       "Issue screenshot changed")
            item.update(sourceSHA256=item["sha256"], sha256=sha(dest / item["file"]))
    dump(dest / "issues/index.json", index)
    with zipfile.ZipFile(dest / f"{run}-review.zip") as z:
        ensure(z.testzip() is None, "Review archive is corrupt")
    files = {str(p.relative_to(dest)): sha(p) for p in sorted(dest.rglob("*")) if p.is_file()}
    dump(dest / "files.json", files)
    validate_files(dest)
    print("Landscape presentation", len(screens), "stills and", len(files), "verified files")


def validate_files(folder):
    files = read(folder / "files.json")
    ensure(files and isinstance(files, dict), "Missing export manifest")
    for filename, digest in files.items():
        path = folder / filename
        ensure(path.resolve().is_relative_to(folder.resolve()) and not path.is_symlink()
               and path.is_file() and sha(path) == digest, "Invalid export file")
    return files


def build(run):
    folder, _ = validate_run(run)
    out = folder / "landscape"
    if out.exists():
        validate_files(out)
        ensure(read(out / "capture.json")["presentation"]["captureSHA256"] == sha(folder / "capture.json"),
               "A different reviewed presentation is already present")
        print("Existing presentation verified")
        return
    with tempfile.TemporaryDirectory(dir=folder) as tmp:
        draft = Path(tmp) / run
        create(run, draft)
        draft.rename(out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("run")
    args = parser.parse_args()
    build(args.run)
