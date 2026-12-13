"""Check the bundled guide with FFprobe and a complete FFmpeg decode."""
from array import array
from fractions import Fraction
import hashlib
import json
import math
from pathlib import Path
import subprocess
import sys

DEFAULT = Path(__file__).resolve().parents[1] / "Sources" / "Resources"


def run(*args):
    return subprocess.check_output(list(map(str, args)))


def check(condition, message):
    if not condition:
        raise ValueError(message)


def inspect(path):
    streams = run("ffprobe", "-v", "error", "-of", "json", "-show_streams", path)
    return {s["codec_type"]: s for s in json.loads(streams)["streams"]}


def decode(path):
    raw = run("ffmpeg", "-v", "error", "-xerror", "-nostdin", "-i", path,
              "-map", "0:a:0", "-ar", 16000, "-ac", 1, "-f", "f32le", "-")
    values = array("f")
    values.frombytes(raw)
    if sys.byteorder == "big":
        values.byteswap()
    return values


def rms(samples):
    return math.sqrt(sum(x*x for x in samples) / len(samples))


def verify(root):
    film = root / "EveningIntro.mp4"
    poster = root / "EveningPoster.jpg"
    still = inspect(poster)["video"]
    check((still["width"], still["height"]) == (500, 500), "Poster must be square at 500 px")
    run("ffmpeg", "-v", "error", "-xerror", "-nostdin", "-i", poster, "-f", "null", "-")
    tracks = inspect(film)
    video, audio = tracks["video"], tracks["audio"]
    check(video["codec_name"] == "h264" and video["pix_fmt"] == "yuv420p", "Expected H.264 4:2:0")
    check((video["width"], video["height"]) == (720, 1280), "Incorrect dimensions")
    check(Fraction(video["avg_frame_rate"]) == 20, "Required frame rate is 20")
    check(audio["codec_name"] == "aac" and int(audio["sample_rate"]) == 48000, "Expected 48 kHz AAC")
    for track in (video, audio):
        check(abs(float(track["duration"]) - 10) < 0.03, "Stream length mismatch")
        check(abs(float(track["start_time"])) < 0.03, "Unexpected track offset")
    digest = run("ffmpeg", "-v", "error", "-xerror", "-nostdin", "-i", film,
                 "-map", "0:v:0", "-f", "framehash", "-").decode()
    rows = [line.split(",") for line in digest.splitlines() if line and not line.startswith("#")]
    check([int(row[2]) for row in rows] == list(range(200)), "Missing or repeated frame times")
    check(len({row[-1] for row in rows}) >= 195, "Frozen or duplicated frames")
    samples = decode(film)
    check(160000 <= len(samples) <= 160512, "Unexpected number of audio samples")
    check(0.01 < rms(samples) < 0.45, "Speech missing or excessively loud")
    check(max(map(abs, samples)) < 1.0, "Overloaded narration")
    check(rms(samples[:8800]) < 0.001 and rms(samples[-10000:]) < 0.001, "Unexpected sound at edges")
    similarity = []
    # The limiter holds the signal for five milliseconds of lookahead before encoding.
    lookahead = 80
    for index, cue in enumerate((10400, 99200)):
        offset = cue + lookahead
        source = decode(DEFAULT / f"voice_unwind_{index:02}.m4a")
        clip = samples[offset:offset + len(source)]
        corr = sum(a*b for a, b in zip(source, clip)) / (len(source)*rms(source)*rms(clip))
        check(corr > 0.92, f"Cue {index} timing or audio mismatch ({corr:.3f})")
        similarity.append(round(corr, 4))
    print(json.dumps({
        "frames": len(rows), "fps": 20, "narrationRms": round(rms(samples), 4),
        "correlationAtCueStart": similarity,
        "sha256": {p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in (film, poster)}
    }, indent=2))


if __name__ == "__main__":
    verify(Path(sys.argv[1]) if len(sys.argv) == 2 else DEFAULT)
