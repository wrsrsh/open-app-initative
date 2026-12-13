"""Measure an actual AVFoundation fixture export against the selected source interval.

Both streams must be present, decodable and close to the expected time and content.
Run in the comparison environment with NumPy, ffprobe and ffmpeg installed.
"""
import argparse
import hashlib
import json
import subprocess
from pathlib import Path

import numpy as np

SOURCE = Path(__file__).resolve().parents[1] / "Sources/Resources/OrbitExample.mp4"
FIXTURE_SHA256 = "1620da72f2fedcf9ae1856f320b1f80a87fca7db2ab83c502b20d9fa7034fc22"
RATE = 12000


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def probe(path):
    raw = subprocess.check_output(["ffprobe", "-loglevel", "error", "-of", "json",
                                   "-show_format", "-show_streams", str(path)])
    doc = json.loads(raw)
    rows = doc["streams"]
    require(len(rows) == 2 and {r["codec_type"] for r in rows} == {"audio", "video"}, "Unexpected stream layout")
    return {s["codec_type"]: s for s in rows}


def decode(path, *flags):
    return subprocess.check_output(["ffmpeg", "-v", "error", "-xerror", "-nostdin", "-threads", "2",
                                    "-i", str(path), *flags, "pipe:1"])


def pcm(path):
    samples = np.frombuffer(decode(path, "-vn", "-ac", "1", "-ar", str(RATE), "-f", "f32le"), dtype="<f4").astype("f8")
    require(samples.size >= RATE and np.all(np.isfinite(samples)), "Invalid audio samples")
    return samples - samples.mean()


def pictures(path, start):
    raw = decode(path, "-an", "-ss", str(start), "-vf", "fps=5,scale=96:54:flags=area",
                 "-pix_fmt", "rgb24", "-f", "rawvideo")
    return np.frombuffer(raw, dtype="u1").reshape((-1, 54, 96, 3)).astype("f4")


def compare_audio(original, edited, start):
    # Leave out the AAC encoder's leading and trailing packets, then align
    # within 100 ms of the requested start. A silent replacement must fail.
    margin = int(0.16 * RATE)
    cut = edited[margin:-margin]
    span = int(0.1 * RATE)
    expected = round(start * RATE) + margin
    section = original[expected - span:expected + len(cut) + span]
    require(len(section) == len(cut) + 2 * span, "Truncated audio reference")
    rms = float(np.sqrt(np.mean(cut ** 2)))
    require(rms > 0.001, "Silent export")
    length = 1 << (len(section) + len(cut) - 1).bit_length()
    values = np.fft.irfft(np.fft.rfft(section, length) * np.fft.rfft(cut[::-1], length), length)
    products = values[len(cut) - 1:len(section)]
    energy = np.concatenate(([0.0], np.cumsum(section * section)))
    reference = energy[len(cut):] - energy[:-len(cut)]
    correlations = products / np.sqrt(np.maximum(1e-15, reference * np.dot(cut, cut)))
    best = int(np.argmax(correlations))
    lag = (best - span) / RATE
    r = float(correlations[best])
    gain = float(np.sqrt(np.dot(cut, cut) / max(1e-15, reference[best])))
    require(abs(lag) <= 0.08 and r >= 0.90 and 0.80 <= gain <= 1.25, f"Audio mismatch {r=}, {gain=}, {lag=}")
    return {"correlation": round(r, 6), "offsetMs": round(lag * 1000, 3),
            "rmsRatio": round(gain, 5), "samples": int(len(cut))}


def check(video, start, end):
    require(sha(SOURCE) == FIXTURE_SHA256, "Unexpected input fixture")
    require(0 <= start < end <= 12 and end - start >= 1, "Invalid start or end")
    require(video.suffix.lower() in (".mov", ".mp4") and 0 < video.stat().st_size <= 32_000_000, "Invalid movie")
    streams = probe(video)
    for row in streams.values():
        require(abs(float(row["duration"]) - (end - start)) < 0.14, "Track duration mismatch")
    require((streams["video"]["width"], streams["video"]["height"]) == (640, 360), "Incorrect dimensions")
    audio = compare_audio(pcm(SOURCE), pcm(video), start)
    source = pictures(SOURCE, start)
    output = pictures(video, 0)
    count = min(len(source), len(output))
    require(count >= int((end - start) * 5) - 1, "Short frame sample")
    errors = np.abs(source[:count] - output[:count]).mean(axis=(1, 2, 3))
    require(float(errors.mean()) <= 6 and float(errors.max()) <= 22, "Video content mismatch")
    return {
        "fixture": SOURCE.name, "sourceSHA256": FIXTURE_SHA256, "exportSHA256": sha(video),
        "start": start, "end": end, "audio": audio,
        "video": {"sampleFps": 5, "frames": count, "meanAbsoluteRGBError": round(float(errors.mean()), 3),
                  "maxFrameMean": round(float(errors.max()), 3)},
        "tracks": {kind: {"codec": row["codec_name"], "seconds": float(row["duration"])}
                   for kind, row in streams.items()},
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("movie", type=Path)
    parser.add_argument("--start", type=float, default=2.4)
    parser.add_argument("--end", type=float, default=9.6)
    args = parser.parse_args()
    print(json.dumps(check(args.movie, args.start, args.end), indent=2))
