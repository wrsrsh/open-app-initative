"""Extract a fixed point in a recorded XCUI drag, with reproducible provenance.

XCUICoordinate.press blocks the test while a row is lifted. The two named
screens on either side are required to be consecutive, in the same test, and
in the declared time range. Score selection has no access to the reference.
"""
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re
import subprocess

from PIL import Image


@dataclass(frozen=True)
class Gesture:
    start: str
    end: str
    name: str
    test: str
    fraction: float
    minimum: float = 2
    maximum: float = 7


SEQUENCES = {
    "OpenFlo": (Gesture("flo-reorder-begin", "flo-147-reordered",
                        "flo-146-held-category", "testCategoryOrder", .55),),
    "OpenPhotos": (Gesture("reorder-ready", "photos-112-new-order",
                           "photos-111-held-shelf", "testPhotoCollectionsTour", .52),),
}


def bracket(captures, gesture, rate, count):
    """Return only an interior frame, never a fallback across a failed gesture."""
    if not (0 < gesture.fraction < 1 and 0 < rate <= 120 and count > 0):
        raise ValueError("Invalid recording parameters")
    candidates = [i for i, row in enumerate(captures) if row["name"] == gesture.start]
    if len(candidates) != 1:
        return None
    i = candidates[0]
    if i + 1 >= len(captures):
        return None
    first, last = captures[i:i + 2]
    test = first["test"]
    if (last["name"] != gesture.end or test != last["test"] or
            not re.search(r"(?:^|/)" + re.escape(gesture.test) + r"(?:\(\))?$", test)):
        return None
    if first.get("timingReview") or last.get("timingReview") or last.get("clockJump"):
        return None
    a, b = first["elapsed"], last["elapsed"]
    if a is None or b is None or a < 0 or not gesture.minimum <= b - a <= gesture.maximum:
        return None
    frame = round((a + (b - a) * gesture.fraction) * rate)
    if not 0 <= frame < count or not a < frame / rate < b or b > count / rate + .05:
        return None
    return dict(test=test, elapsed=round(frame / rate, 5), frameIndex=frame, frameRate=rate,
                fromCapture=first["name"], toCapture=last["name"], fraction=gesture.fraction)


def extract(run: Path, scheme, captures, movie, epoch, digest, *, aligned=False):
    applicable = [g for g in SEQUENCES.get(scheme, ())
                  if any(c["name"] == g.start for c in captures)]
    if not applicable or not movie or not epoch:
        return []
    from motion import movie_info
    path = run / movie["file"]
    info = movie_info(path)
    extra = []
    for item in applicable:
        match = bracket(captures, item, *info)
        if match is None:
            continue
        if any(c["name"] == item.name for c in captures):
            raise ValueError("Gesture frame conflicts with an XCTest capture")
        dest = run / "screens" / (item.name + ("-aligned.png" if aligned else ".png"))
        # Seek to the exact presentation timestamp on the constant-rate recording.
        subprocess.run(["ffmpeg", "-nostdin", "-y", "-v", "error",
                        "-ss", f"{match['frameIndex'] / match['frameRate']:.9f}", "-i", str(path),
                        "-map", "0:v:0", "-frames:v", "1", "-fps_mode", "passthrough", str(dest)], check=True)
        with Image.open(dest) as im:
            w, h = im.size
            im.verify()
        extra.append(dict(name=item.name, file="screens/" + dest.name, width=w, height=h,
                          origin="recording", recordingSHA256=movie["sha256"], sha256=digest(dest),
                          timestamp=round((epoch + match["elapsed"]) * 1000), **match))
    return extra
