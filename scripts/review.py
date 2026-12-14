"""Rebuild the offline review page from the recorded checkpoints in the journals.

Only named comparisons, scoring metadata and checked public links belong in the
page. The source images, screenshots, test logs and movies stay in the review
bundles shared on the matching Hug issues.
"""
from __future__ import annotations

import json
import math
from pathlib import Path
import re
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
REPO = "https://github.com/wrsrsh/open-app-initative"


def read_json(path):
    return json.loads(path.read_text(encoding="utf-8"))


def public_link(value):
    if not isinstance(value, str) or not value.startswith("https://") or len(value) > 600:
        return ""
    address = urlsplit(value)
    if not address.hostname or address.query or address.username or address.password:
        return ""
    if any(piece in address.hostname for piece in ("amazonaws.com", ".local", "localhost", "linearusercontent")):
        return ""
    if not re.fullmatch(r"[a-z0-9.-]+", address.hostname):
        return ""
    return value


def ticket_number(value):
    if not re.fullmatch(r"HUG-[1-9][0-9]+", value):
        raise ValueError("Unexpected issue identifier")
    return int(value.split("-")[1])


def score(value):
    if value is None:
        return None
    if not isinstance(value, (int, float)) or not math.isfinite(value) or not 0 <= value <= 100:
        raise ValueError("Invalid comparison score")
    return round(value, 2)


def ticket_list(folder):
    index = read_json(folder.parents[1] / "docs/hug.json")[folder.name]
    project = index["url"]
    if not re.fullmatch(r"https://linear\.app/taicu/project/[\w-]+", project):
        raise ValueError("Missing project URL for " + folder.name)
    ids = [ticket_number(t) for t in index["issues"]]
    labels = [row["title"] for row in read_json(folder / "docs/issues.json")]
    if len(set(ids)) != len(ids) or len(ids) != len(labels):
        raise ValueError((folder.name, len(ids), len(labels)))
    return project, ids[-1], list(zip(ids[:-1], labels[:-1]))


def index_run(slug, name, root):
    if not re.fullmatch("[a-z]+-[0-9]{2,3}", name):
        raise ValueError("Unexpected run identifier")
    directory = root / "checkpoints" / name
    measures = read_json(directory / "comparison.json")
    meta = read_json(directory / "capture.json")
    status = read_json(directory / "summary.json")
    if measures["app"] != slug or measures["run"] != name or meta["name"] != name:
        raise ValueError("Incorrect run metadata")
    lookup = {}
    feature_path = directory / "issues/index.json"
    if feature_path.is_file():
        for issue in read_json(feature_path)["issues"]:
            number = ticket_number(issue["ticket"])
            for label in issue["captures"]:
                lookup.setdefault(label, set()).add(number)
    times = {}
    entries = []
    s = measures["summary"]
    for frame in measures["screens"]:
        key = frame["name"]
        if not re.fullmatch(r"[A-Za-z0-9._-]+", key):
            raise ValueError((name, key))
        test = frame.get("test", "").split("/")[-1].removesuffix("()")
        pos = frame.get("elapsed")
        if pos is not None and (pos < 0 or frame.get("timingReview")):
            pos = None
        times[key] = pos
        ref = frame.get("reference") or frame.get("visualReference") or frame.get("rejectedReference")
        entries.append([key, ref, score(frame.get("score")), pos,
                        public_link(frame.get("source")), sorted(lookup.get(key, ())),
                        test, frame.get("biggestColorGap") or frame.get("visualReason") or frame.get("exclusionReason")])
    flows = []
    for flow in measures.get("flows", []):
        alignment = flow.get("alignment") or []
        labels = [row.get("capture") for row in alignment if row.get("capture")]
        linked = sorted({ticket for key in labels for ticket in lookup.get(key, ())})
        sequence = flow.get("sequence") or []
        flows.append([flow["name"], flow["inOrder"], flow["count"], score(flow.get("orderedScore")),
                      public_link(flow.get("url")), linked, sequence, labels])
    motion = []
    for interval in (measures.get("motion") or {}).get("intervals", []):
        key = interval["name"]
        motion.append([key, interval["reference"], score(interval["frameMean"]), times.get(key),
                       public_link(interval.get("source")), sorted(lookup.get(key, ())),
                       score(interval.get("changeScore")), interval.get("samples")])
    passed, failed = status["passedTests"], status["failedTests"]
    if len(entries) != s["captures"] or len(flows) != s["flows"]:
        raise ValueError("Capture or journey count changed for " + name)
    return dict(id=name, selected=bool(meta.get("selected")), passed=passed, failed=failed,
                total=passed + failed + status.get("skippedTests", 0),
                paired=s["paired"], mean=score(s.get("mean")), matched=s["archiveMatched"],
                references=s["archiveTotal"], kind=s.get("referenceSet", "archive"),
                gaps=s.get("unmatchedArchive", []), complete=s["completeOrderedFlows"],
                screens=entries, flows=flows, motion=motion,
                fingerprints={f["name"]: f.get("referenceSHA256") for f in measures["screens"]})


def recovery_summary(runs):
    """Use the most recent full recording and only its later, compatible retests.

    Runs arrive newest first. Never concatenate partial journeys. A flow must
    already have a complete ordered match within one test in one recording.
    """
    base_index = next((i for i, run in enumerate(runs) if not run["selected"]), None)
    if base_index is None:
        return None
    base = runs[base_index]
    if not base["references"]:
        return None

    def catalog(run):
        rows = {}
        for name, ref, value, *_ in run["screens"]:
            if not ref or not ref.isdigit() or value is None:
                continue
            fingerprint = run["fingerprints"].get(name)
            if ref in rows and fingerprint and rows[ref][0] and rows[ref][0] != fingerprint:
                raise ValueError("Different sources for reference " + ref)
            rows.setdefault(ref, (fingerprint, name))
        return rows

    def order(run):
        return [(f[0], f[2], f[4], f[6]) for f in run["flows"]]

    def complete(run):
        return {i for i, f in enumerate(run["flows"]) if f[1] == f[2] and f[2] > 0}

    seen = catalog(base)
    universe = set(seen) | set(base["gaps"])
    if len(universe) != base["references"] or len(seen) != base["matched"]:
        return None
    done = complete(base)
    gained, excluded = [], []
    sources = [base["id"]]
    for current in reversed(runs[:base_index]):
        rows = catalog(current)
        if not rows:
            continue
        same = (current["kind"] == base["kind"]
                and order(current) == order(base)
                and current["references"] == len(universe)
                and current["matched"] == len(rows)
                and (set(rows) | set(current["gaps"])) == universe
                and all(rows[k][0] and rows[k][0] == seen[k][0] for k in rows.keys() & seen.keys()))
        if not same:
            excluded.append(current["id"])
            continue
        sources.append(current["id"])
        for key in sorted(rows.keys() - seen.keys()):
            gained.append(["Screens", key, current["id"], rows[key][1]])
        seen.update(rows)
        extra = complete(current) - done
        for idx in sorted(extra):
            title = current["flows"][idx][0]
            gained.append(["Flows", title, current["id"], title])
        done.update(extra)
    return dict(base=base["id"], sources=sources, excluded=excluded, gained=gained,
                matched=len(seen), total=len(universe), completed=len(done),
                flows=len(base["flows"]), missing=sorted(universe - seen.keys()),
                incomplete=[f[0] for idx, f in enumerate(base["flows"]) if idx not in done])


def add_changes(runs):
    """Compare with the last observation of the same state and reference bytes."""
    previous = {}
    for run in reversed(runs):
        fingerprints = run.pop("fingerprints")
        current = {}
        changes = []
        for i, row in enumerate(run["screens"]):
            name, reference, value = row[:3]
            digest = fingerprints.get(name)
            if value is None or not reference or not digest:
                continue
            if not re.fullmatch(r"[a-f0-9]{64}", digest):
                raise ValueError("Unexpected reference checksum")
            identity = name, reference, digest
            if identity in current:
                raise ValueError("Ambiguous repeated screen name")
            if identity in previous:
                old_id, old_value = previous[identity]
                changes.append([i, old_id, old_value, round(value - old_value, 2)])
            current[identity] = run["id"], value
        run["changes"] = changes
        previous.update(current)


def records(root=ROOT):
    projects = read_json(root / "docs/projects.json")
    notes = read_json(root / "docs/checkpoints.json")
    releases = read_json(root / "scripts/games/releases.json")
    apps = []
    for slug, app in projects.items():
        if not re.fullmatch("open[a-z]+", slug):
            raise ValueError("Bad project slug")
        folder = root / "apps" / slug
        project, issue, tickets = ticket_list(folder)
        info = dict(slug=slug, name=app["name"], about=app["summary"], project=project,
                    issue=issue, tickets=tickets, guide=f"{REPO}/blob/main/apps/{slug}/docs/atlas.md")
        if app.get("original"):
            info["games"] = [[key.split("/")[1], value["sha256"], value["bytes"], value[app["name"].lower()]]
                             for key, value in reversed(list(releases.items()))]
            info["runs"] = []
        else:
            plan = notes[slug]
            if ticket_number(plan["issue"]) != issue:
                raise ValueError("Review issue changed for " + slug)
            info["status"] = plan["status"]
            info["runs"] = [dict(index_run(slug, name, root), note=text)
                            for name, text in reversed(list(plan["runs"].items()))]
            info["coverage"] = recovery_summary(info["runs"])
            add_changes(info["runs"])
        apps.append(info)
    return apps


def append_history(apps, root=ROOT):
    """Include only public test metadata from the same runs as the recording picker."""
    if __package__:
        from . import case_coverage
    else:
        import case_coverage
    published = {app["slug"]: {r["id"] for r in app["runs"]} for app in apps if "games" not in app}
    audit = case_coverage.compact(case_coverage.audit(root, allowed_runs=published))
    if audit["schema"] != 1 or set(audit["apps"]) != set(published):
        raise ValueError("Test-history projects differ from published recordings")
    for app in apps:
        if "games" in app:
            continue
        slug = app["slug"]
        app["tests"] = public_tests(audit["apps"][slug]["methods"], published[slug])
    return audit["totals"]


def public_tests(methods, runs):
    columns = ("test", "state", "lastRun", "expected", "verified", "seconds")
    states = {"failed", "partial", "changed", "unseen", "skipped", "unknown",
              "review", "source", "matched", "assertions-only"}
    result = []
    seen = set()
    for row in methods:
        name, state, run, expected, verified, seconds = (row[k] for k in columns)
        if not isinstance(name, str) or not re.fullmatch(r"test[A-Za-z0-9_]+", name) or name in seen:
            raise ValueError("Invalid or repeated test in the public review")
        if state not in states or (run is not None and run not in runs):
            raise ValueError("Unpublished attempt or unknown test result")
        if type(expected) is not int or type(verified) is not int or not 0 <= verified <= expected:
            raise ValueError("Invalid test label count")
        if seconds is not None and (type(seconds) not in (float, int) or not math.isfinite(seconds) or seconds < 0):
            raise ValueError("Invalid test duration")
        seen.add(name)
        result.append({key: row[key] for key in columns})
    return result


def render(data, template):
    if template.count("<!--DATA-->") != 1:
        raise ValueError("Expected one embedded data block")
    text = json.dumps(data, separators=(",", ":"), ensure_ascii=False, allow_nan=False)
    text = text.replace("<", r"\u003c").replace(">", r"\u003e").replace("&", r"\u0026")
    text = text.replace('],["', '],\n["')
    return template.replace("<!--DATA-->", text)


if __name__ == "__main__":
    apps = records()
    history = append_history(apps)
    print(history["matched"], "of", history["tests"], "tests with historical passes")
    page = render(apps, (ROOT / "scripts/review.html").read_text(encoding="utf-8"))
    (ROOT / "docs/review.html").write_text(page, encoding="utf-8")
    runs = [run for app in apps for run in app["runs"]]
    print(len(apps), "apps,", len(runs), "runs,", sum(len(run["screens"]) for run in runs), "observations")
