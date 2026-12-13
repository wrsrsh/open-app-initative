"""Verify the November 2026 Flo evidence index, independently of application tests."""

import argparse
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
REF = BASE / "references"
DOC = BASE / "docs"


def check(condition, context):
    if not condition:
        raise SystemExit(f"Atlas mismatch: {context}")


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def png_size(path):
    with path.open("rb") as source:
        header = source.read(24)
    check(header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR", path.name)
    return tuple(int.from_bytes(header[i:i+4], "big") for i in (16, 20))


def verify():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--require-images", action="store_true",
                        help="Also check local PNG headers and associated OCR records.")
    args = parser.parse_args()
    atlas = (DOC / "atlas.md").read_text(encoding="utf-8")
    issues = read(DOC / "issues.json")
    screens = read(REF / "screens.json")["screens"]
    flows = read(REF / "flows.json")["flows"]
    frames = read(REF / "flow-frames.json")
    motion = read(REF / "motion.json")
    check(len(screens) == 358 and len(flows) == len(frames) == 70, "manifest sizes")
    check(atlas.count("## Screen guide\n") == 1, "screen guide heading")
    check(not re.search(r"[\w.+-]+@[\w.-]+\.[a-zA-Z]+", atlas + str(issues)), "email in prose")
    check(len(set(s["url"] for s in screens)) == len(screens), "duplicate screen URL")
    check(len(set(f["url"] for f in flows)) == len(flows), "duplicate flow URL")

    # Compare ordered placements, including repeated screens, to the corrected source map.
    rows = [line for line in atlas.splitlines() if line.startswith('| <a id="f')]
    check(len(rows) == len(flows), "flow rows")
    by_url = {}
    memberships = defaultdict(list)
    observations = []
    for number, (flow, row) in enumerate(zip(flows, rows), 1):
        url = flow["url"]
        check(flow["number"] == number and url.startswith("https://mobbin.com/flows/"), number)
        observed = frames[url.rsplit("/", 1)[1]]
        ids = [frame["screen"] for frame in observed]
        check(len(ids) == flow["count"], f"frame count in flow {number}")
        sequence = " → ".join(f"[{n:03}](#s{n:03})" for n in ids)
        check(row == f'| <a id="f{number}"></a>{number} | [{flow["name"]}]({url}) | {sequence} |',
              f"frame order or link in flow {number}")
        by_url[url] = ids
        observations.extend(observed)
        for n in dict.fromkeys(ids):
            memberships[n].append(number)
    check(len(observations) == 413 and set(memberships) == set(range(1, 359)), "placements")
    check(sum(o["margin"] < 1.5 for o in observations) == 54, "source matching margins")
    check(Counter(o["identity"] for o in observations) ==
          {"thumbnail": 410, "visually-matched": 3}, "matching methods")
    check({f'{o["screen"]:03}' for o in observations if o["identity"] == "visually-matched"}
          == set(motion) == {"043", "124", "126"}, "motion correspondence")

    entries = re.findall(r'^(<a id="s\d{3}"></a>.+)\n\n([^\n]+)', atlas, re.M)
    check(len(entries) == len(screens), "numbered entries")
    check(len(set(body for _, body in entries)) == len(screens), "duplicate screen description")
    sizes = Counter()
    for number, (screen, (header, body)) in enumerate(zip(screens, entries), 1):
        label = f"{number:03}"
        url = screen["url"]
        check(screen["number"] == number and url.startswith("https://mobbin.com/screens/"), label)
        local = f"mobbin/screens/{label}.png"
        links = " · ".join(f"[Flow {f}](#f{f})" for f in memberships[number])
        check(header == f'<a id="s{label}"></a>**[{label}]({url})** · [PNG](../references/{local}) · {links}',
              f"screen, source or backlink {label}")
        check(len(body.split()) >= 12, f"incomplete screen narrative {label}")
        if args.require_images:
            sizes[png_size(REF / local)] += 1
            check(isinstance(read(REF / f"mobbin/ocr/{label}.json"), list), f"OCR {label}")
    if args.require_images:
        check(sizes == {(1179, 2676): 241, (1180, 2676): 117}, "screenshot dimensions")

    for label, expected in {"043": (14.5333, 18), "124": (4.7833, 10), "126": (7.9, 16)}.items():
        clip = motion[label]
        samples = clip["frames"]
        check((clip["durationSeconds"], len(samples)) == expected, f"clip {label}")
        check((clip["width"], clip["height"]) == (720, 1560), f"source dimensions {label}")
        check(clip["url"] == screens[int(label) - 1]["url"], f"motion URL {label}")
        previous = -1
        for i, sample in enumerate(samples):
            check(sample["file"] == f"{i:03}.png" and
                  previous < sample["seconds"] < clip["durationSeconds"], f"sample {label}/{i}")
            previous = sample["seconds"]
            if args.require_images:
                path = REF / "mobbin" / "motion" / label / sample["file"]
                check(png_size(path) == (368, 792), f"thumbnail dimensions {label}/{i}")

    # Each issue links its own complete ordered set of unique screens, even when flows overlap.
    covered = set()
    for issue in issues:
        check(set(issue) == {"milestone", "title", "description", "reference"}, "issue keys")
        desc = issue["description"]
        check(re.findall(r"^### (.+)$", desc, re.M) ==
              ["Acceptance", "Evidence", "Reference flows", "Screens"], issue["title"])
        linked = re.findall(r"\((https://mobbin.com/flows/[^)]+)\)", desc)
        check(linked and linked[0] == issue["reference"] and set(linked) <= set(by_url), issue["title"])
        covered.update(linked)
        ids = dict.fromkeys(n for u in linked for n in by_url[u])
        wanted = " · ".join(f'[{n:03}]({screens[n-1]["url"]})' for n in ids)
        check(desc.split("### Screens\n\n")[-1] == wanted, f'screen coverage for {issue["title"]}')
    check(covered == set(by_url), "issue flow coverage")
    check(len(set(i["title"] for i in issues)) == len(issues), "duplicate issue titles")
    milestones = len(set(i["milestone"] for i in issues))
    check(6 <= milestones <= 8, "milestone grouping")
    print(f"Verified {len(entries)} descriptions, {len(rows)} flows, {len(observations)} placements, "
          f"44 motion samples, {len(issues)} issues and {milestones} milestones.")
    print("Reference PNG headers and OCR checked." if args.require_images else "Manifest-only check.")
    print("App behavior and visual similarity require separate runtime evidence.")


if __name__ == "__main__":
    verify()
