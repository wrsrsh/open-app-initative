"""Check the study without a device, a network request, or a Photos library.

Run with --require-archive to require a separately acquired Mobbin screen cache.
"""
import hashlib
import json
from pathlib import Path
import re
import sys

base = Path(__file__).resolve().parents[1]
docs = base / "docs"
references = base / "references"
resources = base / "Sources" / "Resources"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify(condition, message):
    if not condition:
        raise ValueError(message)


atlas = (docs / "atlas.md").read_text(encoding="utf-8")
credits = (docs / "credits.md").read_text(encoding="utf-8")
screens = read(references / "screens.json")["screens"]
flows = read(references / "flows.json")["flows"]
frame_map = read(references / "flow-frames.json")
manifest = read(references / "manifest.json")
local = manifest["screens"]
pairs = read(docs / "pairs.json")
issues = read(docs / "issues.json")
test = (base / "UITests" / "OpenPhotosUITests.swift").read_text(encoding="utf-8")

for body in [atlas, credits]:
    for reference in re.findall(r"\]\(([^)#]+)\)", body):
        if not reference.startswith(("https://", "http://")):
            verify((docs / reference).exists(), f"Missing linked file {reference}")

verify(len(screens) == 128 and len(flows) == 52, "Unexpected archive revision")
for screen in screens:
    marker = f"**[{screen['number']:03d} · "
    rows = [line for line in atlas.splitlines() if line.startswith(marker)]
    verify(len(rows) == 1 and screen["url"] in rows[0], f"Incorrect screen {marker}")
for flow in flows:
    row = next((line for line in atlas.splitlines() if line.startswith(f"| {flow['number']}. ")), "")
    verify(flow["url"] in row, f"Missing direct flow URL {flow['number']}")
    frames = frame_map[flow["url"].split("/")[-1]]
    sequence = [int(key) for key in re.findall(r"\[(\d{3})\]\(", row)]
    verify(len(sequence) == flow["count"], f"Unexpected frame count {flow['number']}")
    for position, frame in enumerate(frames):
        expected = 122 if (flow["number"], position) == (50, 2) else int(frame["screen"])
        verify(sequence[position] == expected, f"Flow {flow['number']}, frame {position + 1}")
print(f"Atlas checked against {len(screens)} screen URLs and {len(flows)} ordered flows")

verify(len(local) == 34, "Stock capture count changed")
for screen in local:
    path = references / screen["path"]
    verify(digest(path) == screen["sha256"], f"Stock screenshot changed {path.name}")
    with path.open("rb") as source:
        header = source.read(24)
    size = (int.from_bytes(header[16:20], "big"), int.from_bytes(header[20:24], "big"))
    verify(size == (manifest["width"], manifest["height"]), f"Wrong stock dimensions {path.name}")

media = read(resources / "sample-library.json")
verify(len(media) == 36 and len(set(p["file"] for p in media)) == 36, "Unexpected fixture count")
audio = sorted(resources.glob("*.m4a"))
icon = resources / "Assets.xcassets" / "AppIcon.appiconset" / "OpenPhotos.png"
for path in [resources / photo["file"] for photo in media] + audio + [icon, resources / "OrbitExample.mp4"]:
    verify(digest(path) in credits, f"Attribution or hash missing for {path.name}")
for row in media:
    verify(row["source"] in credits, f"Source missing for {row['file']}")
print(f"Verified hashes for {len(local)} stock captures, {len(media)} library fixtures, the audible edit sample, {len(audio)} soundtracks and the icon")

labels = re.findall(r'\brecord\("([^"]+)"', test)
verify(len(labels) == len(set(labels)) == len(pairs), "Duplicate or missing screenshot label")
verify(list(pairs) == labels, "Pair keys are out of order or differ from UI attachments")
native = {item["path"] for item in local}
verify(native.issubset(pairs.values()), "Every Apple runtime screen needs a named test step")
archive = {f"{item['number']:03d}" for item in screens}
verify(all(value in native | archive for value in pairs.values()), "Unknown screenshot target")
cache = references / "mobbin" / "screens"
if "--require-archive" in sys.argv or cache.is_dir():
    for number in sorted(archive):
        verify((cache / f"{number}.png").stat().st_size > 500, f"Missing archive image {number}")
    print(f"Checked {len(archive)} local archive image files")
else:
    print("Mobbin screen cache omitted. URLs and pair targets checked.")
milestones = {issue["milestone"] for issue in issues}
verify(len(milestones) == 5 and len(issues) >= 12, "Incomplete issue inventory")
verify(len(set(issue["title"] for issue in issues)) == len(issues), "Duplicate issue title")
for issue in issues:
    verify(issue["reference"] in atlas, f"Missing issue anchor {issue['title']}")
    verify("https://mobbin.com/flows/" in issue["description"], f"Missing flow evidence {issue['title']}")
print(f"{len(labels)} declared screenshot attachments, {len(issues)} issues and {len(milestones)} milestones")
print("This is a static consistency check. It does not execute the UI or measure visual similarity.")
