"""Locate XCTest stills in the app's own recording without reading any reference assets.

The Simulator's movie clock can slip relative to its wall clock during a busy run.
Fit an ordered, piecewise-stable offset from the observed UI. Keep the raw manifest
and recording intact. Re-sample only prespecified held gestures between their two
aligned XCTest anchors. Inspect those frames before publishing.
"""

from __future__ import annotations

import argparse
from hashlib import file_digest
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

import numpy as np
from PIL import Image

from held_gestures import extract
from motion import movie_info

WIDTH, HEIGHT = 72, 156
METHOD = ("Align the app’s own XCTest stills to its recording at 72 × 156 in grayscale, excluding the "
          "status region and home indicator. Optimize an ordered sequence with a stable clock offset, "
          "allowing discontinuities. Refine within 0.8 seconds of that path to account for animations. "
          "A poor match bracketed by two reliable anchors in the same test may move at most 2 seconds "
          "between those anchors if the error falls by half to at most 6 levels. "
          "No reference images enter this step. Timestamps in the source "
          "manifest are preserved. A held gesture is always sampled at its predeclared fraction "
          "between the two aligned UI checkpoints. Stills above 10 gray levels of mean error have no "
          "video link. Exclude such anchors and clock jumps over one second from excerpt and motion analysis.")


def sha(path):
    with path.open("rb") as handle:
        return file_digest(handle, "sha256").hexdigest()


def solve(clocks, cost, shifts):
    """Viterbi path over a small set of near shifts plus bounded jumps after a recorder stall."""
    if (cost.ndim != 2 or cost.shape != (len(clocks), len(shifts)) or not len(clocks)
            or not len(shifts) or np.isnan(cost).any() or np.isneginf(cost).any()
            or not np.all(np.diff(clocks) >= 0) or not np.all(np.diff(shifts) == 1)):
        raise ValueError("Invalid times or cost grid")
    index = np.arange(len(shifts), dtype=np.int32)
    back = np.zeros(cost.shape, dtype=np.int32)
    previous = cost[0] + 0.002 * np.abs(shifts)
    for i in range(1, len(clocks)):
        gap = int(clocks[i] - clocks[i-1])
        # Newly reached frame must be strictly later than the previous observed frame.
        limit = index + gap - 1
        prefix = np.minimum.accumulate(previous)
        best = np.maximum.accumulate(np.where(prefix == previous, index, -1))
        earlier = best[np.clip(limit, 0, len(index) - 1)]
        values = np.where(limit < 0, np.inf, previous[earlier] + 1.7)
        parents = earlier.copy()
        for delta in sorted(range(-7, 8), key=abs):
            if gap + delta <= 0:
                continue
            candidate = index - delta
            allowed = (candidate >= 0) & (candidate < len(index))
            change = previous[np.clip(candidate, 0, len(index) - 1)] + abs(delta) * 0.21
            choose = allowed & (change < values)
            values[choose] = change[choose]
            parents[choose] = candidate[choose]
        previous = values + cost[i]
        back[i] = parents
    if not np.isfinite(previous).any():
        raise ValueError("No monotone alignment available")
    decision = np.empty(len(clocks), dtype=np.int32)
    decision[-1] = np.argmin(previous)
    for i in range(len(clocks) - 1, 0, -1):
        decision[i-1] = back[i, decision[i]]
    return decision


def costs(values, ceiling=1.35):
    """Normalize relative differences per still, with bounded influence from fleeting transitions."""
    minima = np.min(values, axis=1, keepdims=True)
    if not np.isfinite(minima).all():
        raise ValueError("An anchor falls outside the movie search window")
    penalty = np.log1p(np.maximum(values - minima - 0.075, 0.0) / 0.85)
    return np.where(np.isfinite(values), np.minimum(ceiling, penalty), np.inf)


def align(clocks, grid, shifts, rate):
    """Fit the recorder first, then account for the short delay of transient interface changes."""
    center = solve(clocks, costs(grid), shifts)
    # A similar screen in an earlier/later test cannot pull refinement across a launch.
    near = np.abs(np.arange(len(shifts))[None, :] - center[:, None]) <= round(0.8 * rate)
    local = np.where(near, grid, np.inf)
    return solve(clocks, costs(local, ceiling=4.5), shifts)


def refine_stalls(rows, clocks, grid, shifts, selected, rate):
    """Restore a short, delayed transition only when its neighboring timestamps are trustworthy."""
    refined = selected.copy()
    first_error = grid[np.arange(len(selected)), selected]
    locations = clocks + shifts[selected]
    for i in range(1, len(rows) - 1):
        if first_error[i] <= 10 or max(first_error[i-1], first_error[i+1]) > 10:
            continue
        if not rows[i].get("test") or not rows[i-1].get("test") == rows[i]["test"] == rows[i+1].get("test"):
            continue
        if abs(shifts[selected[i-1]] - shifts[selected[i+1]]) > rate:
            continue
        times = clocks[i] + shifts
        delta = np.abs(times - locations[i])
        credible = ((times > locations[i-1]) & (times < locations[i+1]) & (delta <= 2 * rate)
                    & (grid[i] <= min(6.0, first_error[i] / 2)))
        if credible.any():
            # Repeated frames within the transition should move as little as possible.
            refined[i] = np.argmin(np.where(credible, grid[i] + delta * 0.01, np.inf))
    return refined


def decode(source, path, total):
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-threads", "3", "-filter_threads", "1",
                    "-i", str(source), "-map", "0:v:0", "-vf", f"scale={WIDTH}:{HEIGHT}:flags=area,format=gray",
                    "-fps_mode", "passthrough", "-f", "rawvideo", str(path)], check=True)
    if path.stat().st_size != total * WIDTH * HEIGHT:
        raise ValueError("Frame count changed during extraction")
    return np.memmap(path, dtype=np.uint8, mode="r", shape=(total, HEIGHT, WIDTH))


def errors(folder, rows, frames, clocks, shifts):
    values = np.full((len(rows), len(shifts)), np.inf, dtype=np.float32)
    for i, (row, base) in enumerate(zip(rows, clocks, strict=True)):
        file = folder / row["file"]
        if (not re.fullmatch(r"screens/[\w.-]+\.(?:png|jpe?g)", row["file"]) or
                not file.resolve().is_relative_to(folder.resolve()) or sha(file) != row["sha256"]):
            raise ValueError("Invalid screenshot or changed digest")
        with Image.open(file) as original:
            image = original.convert("L").resize((WIDTH, HEIGHT), Image.Resampling.BOX)
        still = np.asarray(image, dtype=np.int16)[9:153]
        first = max(0, -int(base) - int(shifts[0]))
        stop = min(len(shifts), len(frames) - int(base) - int(shifts[0]))
        for a in range(first, stop, 120):
            b = min(a+120, stop)
            j = int(base + shifts[a])
            diff = np.abs(frames[j:j+b-a, 9:153] - still)
            values[i, a:b] = diff.mean((1, 2))
    return values


def calibrate(folder, radius=30, apply=False):
    if not 1 <= radius <= 120:
        raise ValueError("Invalid time radius")
    original = folder / "capture-original.json"
    current = folder / "capture.json"
    source = original if original.exists() else current
    meta = json.loads(source.read_text())
    if meta.get("alignment") or folder.name != meta["name"] or not meta.get("video"):
        raise ValueError("A raw run with a screen recording is required")
    film = folder / "flow.mp4"
    if meta["video"]["file"] != film.name or sha(film) != meta["video"]["sha256"]:
        raise ValueError("Recording mismatch")
    rows = [dict(r) for r in meta["captures"] if r.get("origin") != "recording"]
    if not rows or any(r["elapsed"] is None for r in rows):
        raise ValueError("Missing capture clock")
    rate, total = movie_info(film)
    size = int(round(radius * rate))
    shifts = np.arange(-size, size + 1, dtype=np.int32)
    clocks = np.array([round(r["elapsed"] * rate) for r in rows], dtype=np.int64)
    with tempfile.TemporaryDirectory(prefix="open-apps-movie-") as tmp:
        frames = decode(film, Path(tmp)/"clock.raw", total)
        grid = errors(folder, rows, frames, clocks, shifts)
        del frames
    selected = align(clocks, grid, shifts, rate)
    selected = refine_stalls(rows, clocks, grid, shifts, selected, rate)
    indices = np.arange(len(rows))
    aligned = clocks + shifts[selected]
    if not (0 <= aligned[0] and aligned[-1] < total and np.all(np.diff(aligned) > 0)):
        raise ValueError("Invalid recording path")
    errors_after = grid[indices, selected]
    errors_before = grid[indices, size]
    finite = np.isfinite(errors_before)
    before = float(np.mean(errors_before[finite])) if finite.any() else None
    after = float(np.mean(errors_after[finite])) if finite.any() else None
    if before is not None and after > before + 0.2:
        raise ValueError("Timing fit degraded agreement with original stills")
    for i, row in enumerate(rows):
        row.update(testElapsed=row["elapsed"], elapsed=round(float(aligned[i]) / rate, 6),
                   videoFrame=int(aligned[i]), videoError=round(float(errors_after[i]), 3),
                   initialVideoError=round(float(errors_before[i]), 3) if finite[i] else None)
        row["timingReview"] = row["videoError"] > 10
        if i:
            drift = (aligned[i] - clocks[i]) - (aligned[i-1] - clocks[i-1])
            row["clockJump"] = abs(int(drift)) > rate
    review = [r["name"] for r in rows if r["timingReview"]]
    sign = sha(source)
    metadata = dict(method=METHOD, rawManifestSHA256=sign, fps=rate, searchSeconds=radius, stills=len(rows),
                    initialMAE=round(before, 3) if before is not None else None,
                    alignedMAE=round(after, 3) if after is not None else None,
                    maxClockAdjustment=max(round(abs(r["testElapsed"] - r["elapsed"]), 3) for r in rows),
                    jumps=[r["name"] for r in rows if r.get("clockJump")], review=review)
    print(folder.name, {k: v for k, v in metadata.items() if k not in ("method", "review")}, "Inspect", len(review))
    if not apply:
        return rows, metadata
    if not original.exists():
        shutil.copyfile(source, original)
    if sha(original) != sign:
        raise ValueError("Original manifest mismatch")
    epoch = rows[0]["timestamp"]/1000 - rows[0]["testElapsed"]
    gestures = extract(folder, meta["scheme"], rows, meta["video"], epoch, sha, aligned=True)
    by_name = {r["name"]: r for r in rows}
    for gesture in gestures:
        first, last = by_name[gesture["fromCapture"]], by_name[gesture["toCapture"]]
        gesture["timestamp"] = round(first["timestamp"] + gesture["fraction"] * (last["timestamp"] - first["timestamp"]))
        gesture["testElapsed"] = round(gesture["timestamp"]/1000 - epoch, 3)
        print(gesture["name"], gesture["frameIndex"], gesture["elapsed"])
    meta["alignment"] = metadata
    meta["schema"] = max(3, meta.get("schema", 1))
    meta["recordingFrames"] = len(gestures)
    meta["testScreens"] = len(rows)
    meta["captures"] = sorted(rows + gestures, key=lambda r: r["elapsed"])
    pending = current.with_suffix(".pending")
    pending.write_text(json.dumps(meta, indent=2) + "\n")
    pending.replace(current)
    return rows, metadata


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--radius", type=int, default=30)
    parser.add_argument("--apply", action="store_true", help="Write a derived capture.json and keep the original")
    args = parser.parse_args()
    calibrate(args.folder, args.radius, args.apply)
