"""Validate a Mobbin app export. Keep third-party media outside source control."""
import argparse
import hashlib
import json
import re
import zipfile
from pathlib import Path
from PIL import Image
from io import BytesIO


def unpack(archive: Path) -> dict:
    out = archive.parent / "screens"
    out.mkdir(exist_ok=True)
    metadata = {}
    with zipfile.ZipFile(archive) as files:
        if sum(f.file_size for f in files.infolist()) > 8 * 1024**3:
            raise ValueError("Unexpectedly large export")
        for f in files.infolist():
            if f.is_dir() or f.filename.startswith("__MACOSX/"):
                continue
            match = re.search(r" (\d+)\.png$", f.filename, re.I)
            if not match or f.file_size > 60 * 1024**2:
                raise ValueError(f"Unexpected entry {f.filename!r}")
            i = int(match[1])
            if i in metadata or i < 1:
                raise ValueError(f"Invalid or duplicate index {i}")
            blob = files.read(f)
            with Image.open(BytesIO(blob)) as image:
                if image.format != "PNG":
                    raise ValueError(f"Expected a PNG at {i}")
                w, h = image.size
                image.verify()
            safe = f"{i:03d}.png"
            metadata[i] = dict(number=i, file=safe, width=w, height=h, sha256=hashlib.sha256(blob).hexdigest())
            (out / safe).write_bytes(blob)
    if not metadata or set(metadata) != set(range(1, 1 + len(metadata))):
        raise ValueError("Missing screens or empty export")
    data = {"release": archive.stem, "count": len(metadata), "screens": [metadata[i] for i in sorted(metadata)]}
    (archive.parent / "export.json").write_text(json.dumps(data, indent=2) + "\n")
    return data


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archives", nargs="+", type=Path)
    for archive in parser.parse_args().archives:
        result = unpack(archive.resolve())
        print(result["release"], result["count"], "screens")
