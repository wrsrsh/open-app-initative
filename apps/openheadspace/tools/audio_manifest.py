"""Generate the on-device integrity manifest for bundled tracks."""

from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path

MEDIA = Path(__file__).resolve().parents[1] / "Sources" / "Resources"
TARGET = MEDIA / "AudioIntegrity.json"


def manifest(root=MEDIA):
    files = sorted(root.glob("*.m4a"))
    if not files:
        raise ValueError("No bundled audio found")
    entries = {}
    for path in files:
        with path.open("rb") as handle:
            entries[path.stem] = hashlib.file_digest(handle, "sha256").hexdigest()
    return json.dumps(entries, indent=2, sort_keys=True) + "\n"


if __name__ == "__main__":
    cli = argparse.ArgumentParser()
    cli.add_argument("--write", action="store_true")
    text = manifest()
    if cli.parse_args().write:
        TARGET.write_text(text)
    if not TARGET.exists() or text != TARGET.read_text():
        raise SystemExit("Audio payload changed. Check the catalog and run audio_manifest.py --write.")
    print("Verified", len(json.loads(text)), "bundled tracks")
