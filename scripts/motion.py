"""Measure ordered movie intervals against the rendered Mobbin samples.

This is deliberately a separate table from the screen score. A recorded interval includes
human or test dwell time. The endpoints are declared checkpoints, never a best-match search.
"""
from __future__ import annotations

from fractions import Fraction
import json
from pathlib import Path
import subprocess

import numpy as np
from PIL import Image

METHOD = ("For each reference with a recording, compare the interval from its screenshot to the next "
          "checkpoint in the same test. Use the reference sample times as fractions of that interval. "
          "The frame mean uses the same color and luminance measure as the screen comparison. "
          "The change score compares signed RGB differences between successive low-resolution frames "
          "with a three-level noise threshold. It is undefined for two still sequences. "
          "The duration ratio includes test interaction and pauses. It is not animation speed. "
          "If the next checkpoint is missing or in a different test, the interval is unscored.")


def movie_info(file):
    raw = subprocess.check_output(["ffprobe", "-v", "error", "-select_streams", "v:0",
                                   "-show_entries", "stream=avg_frame_rate,r_frame_rate,nb_frames,duration",
                                   "-of", "json", str(file)])
    stream = json.loads(raw)["streams"][0]
    rate = Fraction(stream["r_frame_rate"])
    if rate != Fraction(stream["avg_frame_rate"]) or not 0 < rate <= 120:
        raise ValueError("Movie must have a known constant frame rate")
    return float(rate), int(stream["nb_frames"])


def frames(file, seconds, info):
    """Read named frames, including repeats, without decoding a whole movie into memory."""
    rate, total = info
    indices = [int(round(rate * t)) for t in seconds]
    if not indices:
        return []
    unique = sorted(set(indices))
    if not 0 <= unique[0] <= unique[-1] < total:
        raise ValueError("Timestamp outside recording")
    first = max(0, unique[0] - 2)
    select = "+".join(f"eq(n\\,{n-first})" for n in unique)
    command = ["ffmpeg", "-v", "error", "-nostdin", "-ss", f"{first/rate:.8f}", "-i", str(file),
               "-an", "-vf", "select=" + select + ",scale=393:852:flags=lanczos",
               "-fps_mode", "passthrough", "-frames:v", str(len(unique)), "-pix_fmt", "rgb24",
               "-f", "rawvideo", "-"]
    data = subprocess.check_output(command)
    array = np.frombuffer(data, np.uint8).reshape((-1, 852, 393, 3))
    if len(array) != len(unique):
        raise ValueError("Incomplete frame read")
    mapping = dict(zip(unique, array))
    return [mapping[i] for i in indices]


def activity(images):
    small = []
    for src in images:
        img = Image.fromarray(np.asarray(src, dtype=np.uint8)).resize((98, 213), Image.Resampling.BOX)
        pixels = np.array(img, dtype=np.float32)
        pixels[:13, :31, :] = pixels[:13, -31:, :] = 128
        small.append(pixels)
    delta = np.diff(np.stack(small), axis=0)
    delta[np.abs(delta) <= 3] = 0
    return delta


def change_score(a, b):
    if len(a) != len(b) or len(a) < 2:
        raise ValueError("Need equal-length sequences with at least two samples")
    actual, reference = activity(a), activity(b)
    norm = float(np.abs(actual).sum(dtype=np.float64) + np.abs(reference).sum(dtype=np.float64))
    if norm == 0:
        return None
    return round(max(0.0, 100 * (1 - float(np.abs(actual-reference).sum(dtype=np.float64)) / norm)), 2)


def reference(path):
    with Image.open(path) as img:
        if abs(img.width / img.height - 393 / 852) > 0.025:
            raise ValueError("Unexpected reference aspect ratio")
        return np.asarray(img.convert("RGB").resize((393,852), Image.Resampling.LANCZOS))


def intervals(rows, catalog):
    for i, row in enumerate(rows):
        key = row["reference"]
        if key not in catalog:
            continue
        following = rows[i+1] if i+1 < len(rows) else None
        if following is None or row["test"] != following["test"]:
            following = None
        yield key, row, following


def evaluate(run: Path, refs: Path, result, measure, sha):
    index = json.loads((refs / "motion.json").read_text())
    film = run / "flow.mp4"
    if sha(film) != result["recording"]["sha256"]:
        raise ValueError("Video checksum changed")
    info = movie_info(film)
    output = []
    for key, row, following in intervals(result["screens"], index):
        spec = index[key]
        record = {"reference":key, "name":row["name"], "test":row["test"], "source":spec["url"],
                  "start":row["elapsed"], "referenceSeconds":spec["durationSeconds"],
                  "frameMean":None, "changeScore":None, "samples":0, "frames":[]}
        output.append(record)
        if following is None or row["elapsed"] is None or following["elapsed"] is None:
            record["reason"]="No next checkpoint in this test"
            continue
        if row.get("timingReview") or following.get("timingReview") or following.get("clockJump"):
            record["reason"]="Recording timing needs review"
            continue
        length = following["elapsed"] - row["elapsed"]
        if length <= 0 or following["elapsed"] >= info[1]/info[0]:
            record["reason"]="Incomplete interval in this recording"
            continue
        samples = spec["frames"]
        offsets = [row["elapsed"] + f["seconds"] * length/spec["durationSeconds"] for f in samples]
        remote = frames(film, offsets, info)
        originals = [refs / "mobbin" / "motion" / key / frame["file"] for frame in samples]
        desired = [reference(file) for file in originals]
        for f, file, t, actual, expected in zip(samples, originals, offsets, remote, desired, strict=True):
            scores = measure(actual.astype(np.float32), expected.astype(np.float32))
            record["frames"].append({"referenceTime":f["seconds"], "movieTime":round(t,3),
                                     "frame":round(info[0]*t), "referenceSHA256":sha(file), **scores})
        record.update(end=following["elapsed"], next=following["name"], samples=len(samples),
                      recordedSeconds=round(length,3), durationRatio=round(length/spec["durationSeconds"],3),
                      frameMean=round(sum(x["score"] for x in record["frames"])/len(samples),2),
                      changeScore=change_score(remote,desired))
    return {"method":METHOD,"fps":info[0],"total":len(index),"intervals":output,
            "absent":sorted(set(index) - {x["reference"] for x in output})}
