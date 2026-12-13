"""Verify local playback assets independently of an iPhone or a simulator.

Run with Python 3.10+ and ffmpeg on PATH. Reading PCM from ffmpeg checks actual
decodability, energy and duration in addition to cue/file-name consistency.
"""

from array import array
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
MEDIA = ROOT / "Sources" / "Resources"
SAMPLE_RATE = 22_050


def read_catalog():
    source = (ROOT / "Sources" / "Library.swift").read_text()
    items = re.findall(
        r'Practice\("([^"]+)",\s*"[^"]+",\s*\.(\w+),\s*\.\w+,\s*\.\w+,\s*\.(\w+),\s*\[([^]]+)\]',
        source,
    )
    assert len(items) == source.count('Practice("'), "Missing Swift catalog rows"
    result = {key: (kind, bed, min(map(int, lengths.split(",")))) for key, kind, bed, lengths in items}
    assert len(result) == len(items), "Duplicate practice id"
    for body in re.findall(r'sessions: \[("[^]]+)\]', source):
        for key in re.findall(r'"([^"]+)"', body):
            assert key in result, f"Unknown course practice {key}"
    return result


def original_scripts():
    result = {}
    for raw in (ROOT / "tools" / "practices.txt").read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("["):
            key = line[1:-1]
            assert key not in result
            result[key] = []
        else:
            result[key].append(line)
    return result


def decode(entry):
    name, expected = entry
    raw = subprocess.run(
        ["ffmpeg", "-nostdin", "-v", "error", "-xerror", "-i", str(MEDIA / f"{name}.m4a"),
         "-ar", str(SAMPLE_RATE), "-ac", "1", "-f", "s16le", "-"],
        check=True, stdout=subprocess.PIPE,
    ).stdout
    samples = array("h", raw)
    if sys.byteorder != "little":
        samples.byteswap()
    measured = len(samples) / SAMPLE_RATE
    assert abs(measured - expected) <= 0.10, f"{name}: {measured:.2f} vs {expected:.2f} s"
    peak = max(max(samples), -min(samples)) / 32768
    assert peak > 0.001, f"Silent output {name}"
    return measured, peak


def main():
    catalog = read_catalog()
    scripts = original_scripts()
    assert set(scripts) == {key for key, (kind, _, _) in catalog.items() if kind not in {"soundscape", "music"}}
    expected = {"bed_" + bed: 40.0 for _, bed, _ in catalog.values()}
    beds = len(expected)
    cues = 0
    for name in ("narration", "alternate"):
        data = json.loads((MEDIA / f"{name}.json").read_text())
        assert set(data) == set(scripts)
        for key, script in scripts.items():
            assert [entry["text"] for entry in data[key]] == script, f"Drift in {name}/{key}"
            spoken = 0
            for entry in data[key]:
                file = entry["file"]
                assert file not in expected, f"Repeated clip name {file}"
                expected[file] = entry["seconds"]
                spoken += entry["seconds"]
                cues += 1
            kind, _, minutes = catalog[key]
            minimum = minutes * 60
            if kind == "sleepcast":
                minimum = min(300, 0.85 * minimum)
            assert spoken + 4 <= minimum, f"Script too long for {name}/{key} in {minutes} min"
    actual = {path.stem for path in MEDIA.rglob("*.m4a")}
    assert actual == set(expected), f"Catalog mismatch: {sorted(actual ^ set(expected))}"
    with ThreadPoolExecutor(max_workers=4) as pool:
        stats = list(pool.map(decode, expected.items()))
    print(f"{len(catalog)} sessions, {len(scripts)} scripts, {cues} voice cues, {beds} ambient beds")
    print(f"{len(stats)} AAC files decoded, {sum(t for t, _ in stats):.2f} s of media")
    print(f"Range of per-file peak levels {min(p for _, p in stats):.3f}–{max(p for _, p in stats):.3f}")
    print("Catalog, course membership, script equality, minimum timelines, and payload checks passed.")


if __name__ == "__main__":
    main()
