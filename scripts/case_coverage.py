"""Audit historical XCUI test results and their named attachments against current Swift test source."""

from __future__ import annotations

import argparse
from collections import Counter, defaultdict
from collections.abc import Mapping
from dataclasses import dataclass, field
from datetime import datetime
import hashlib
import json
import math
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
LABEL = re.compile(r"[A-Za-z0-9][A-Za-z0-9_-]{0,119}")
METHOD = re.compile(r"test[A-Za-z0-9_]+")
SLUG = re.compile(r"open[a-z0-9]+")
RUN = re.compile(r"[a-z]+-\d{2,3}")
SCOPE = ("Historical checkpoint evidence only. Matching names and screenshots cannot establish "
         "that the current build passed or that a whole suite ran together.")


@dataclass
class Plan:
    labels: set[str] = field(default_factory=set)
    uncertain: set[str] = field(default_factory=set)


# Only evaluate the small set of label expressions used by these tests. Never
# infer an expected label from a ticket, a preview or a previous recording.
SWIFT = re.compile(r'//[^\n]*|/\*.*?\*/|""".*?"""|"(?:\\.|[^"\\])*"', re.S)


def masked(text: str, *, comments_only=False) -> str:
    def replace(match):
        token = match[0]
        if comments_only and token.startswith('"'):
            return token
        return re.sub(r"[^\n]", " ", token)
    return SWIFT.sub(replace, text)


def closing(text: str, start: int, left: str, right: str) -> int:
    depth = 0
    for i in range(start, len(text)):
        depth += (text[i] == left) - (text[i] == right)
        if depth == 0:
            return i
    raise ValueError("Unbalanced Swift delimiter")


def arguments(text: str) -> list[str]:
    items = []
    start = depth = 0
    for i, char in enumerate(masked(text)):
        if char in "([{":
            depth += 1
        elif char in ")]}":
            depth -= 1
        elif char == "," and not depth:
            items.append(text[start:i].strip())
            start = i + 1
    if text[start:].strip():
        items.append(text[start:].strip())
    return items


def functions(folder: Path, case: str):
    """Read the test class and its extensions, retaining nested functions in the test body."""
    container = re.compile(r"\b(?:class|extension)\s+" + re.escape(case) + r"\b[^{]*\{")
    signature = re.compile(r"\bfunc\s+(\w+)\s*\(")
    for file in sorted(folder.rglob("*.swift")):
        code = masked(file.read_text(encoding="utf8"), comments_only=True)
        clean = masked(code)
        for group in container.finditer(clean):
            end = closing(clean, group.end() - 1, "{", "}")
            pos = group.end()
            while match := signature.search(clean, pos, end):
                args_end = closing(clean, match.end() - 1, "(", ")")
                begin = clean.index("{", args_end, end)
                pos = closing(clean, begin, "{", "}") + 1
                yield match[1], arguments(code[match.end():args_end]), code[begin + 1:pos - 1]


def calls(body: str, names):
    if not names:
        return
    clean = masked(body)
    pattern = r"(?<![\w.])(?:self\.)?(" + "|".join(map(re.escape, names)) + r")\s*\("
    for match in re.finditer(pattern, clean):
        stop = closing(clean, match.end() - 1, "(", ")")
        yield match[1], arguments(body[match.end():stop]), match.start()


def label_values(expr: str, body: str) -> list[str]:
    literal = re.fullmatch(r'"([A-Za-z0-9_-]+)"', expr)
    if literal:
        return [literal[1]]
    # Enumerated strings in the Things, Tolan and Mercury tours.
    if re.fullmatch(r"\w+", expr):
        loop = re.search(r"for\s*\(\w+,\s*" + expr + r"\)\s+in\s+(\[[^]]*\]|\w+)\.enumerated\(\)", body)
        if loop:
            values = loop[1]
            if not values.startswith("["):
                binding = re.search(r"\blet\s+" + values + r"\s*=\s*(\[[^]]*\])", body)
                values = binding[1] if binding else ""
            if re.fullmatch(r'\[\s*(?:"[A-Za-z0-9_-]+"\s*,?\s*)+\]', values):
                return re.findall(r'"([^"]+)"', values)
    # Flo uses a fixed set of scenarios as lowercased suffixes.
    suffix = re.fullmatch(r'"([\w-]+)"\s*\+\s*(\w+)\.lowercased\(\)', expr)
    if suffix:
        loop = re.search(r"\bfor\s+" + suffix[2] + r"\s+in\s+(\[[^]]*\])", body)
        if loop and re.fullmatch(r'\[\s*(?:"[A-Za-z0-9_-]+"\s*,?\s*)+\]', loop[1]):
            return [suffix[1] + s.lower() for s in re.findall(r'"([^"]+)"', loop[1])]
    pair = re.fullmatch(r'(\w+)\s*==\s*0\s*\?\s*"([\w-]+)"\s*:\s*"([\w-]+)"', expr)
    if pair and re.search(r"\bfor\s+" + pair[1] + r"\s+in\s+0\.\.<2\b", body):
        return [pair[2], pair[3]]
    return []


def source_plan(folder: Path, case: str) -> dict[str, Plan]:
    methods = list(functions(folder, case))
    plans = {}
    raw = {}
    numbered = {}
    helpers = {}
    for name, params, body in methods:
        if "XCTAttachment" in masked(body):
            raw[name] = None
            if params:
                label = re.escape(params[0].partition(":")[0].split()[-1])
                # Accept a literal prefix and a single unmodified name argument.
                prefix = re.search(r'\.name\s*=\s*"([\w-]*)(?:\\\(' + label +
                                   r'\)|"\s*\+\s*' + label + r'\s*\+\s*")--at-', body)
                if prefix:
                    raw[name] = prefix[1]
    for name, params, body in methods:
        if name in raw or METHOD.fullmatch(name):
            continue
        outputs = list(calls(body, raw))
        if not outputs:
            continue
        fmt = re.search(r'String\s*\(\s*format:\s*"([\w-]*)%03d-"', body)
        if fmt and len(outputs) == 1 and raw[outputs[0][0]] is not None:
            numbered[name] = raw[outputs[0][0]] + fmt[1]
        else:
            helpers[name] = (params, body, outputs)

    def add(plan, prefix, expr, body):
        values = label_values(expr, body)
        if prefix is None or not values or not all(LABEL.fullmatch(prefix + v) for v in values):
            plan.uncertain.add("dynamic capture label")
        else:
            for value in values:
                label = prefix + value
                if label in plan.labels:
                    plan.uncertain.add("repeated capture " + label)
                plan.labels.add(label)

    for name, params, body in methods:
        if not METHOD.fullmatch(name) or params:
            continue
        if name in plans:
            plans[name].uncertain.add("duplicate test declaration")
            continue
        plan = plans[name] = Plan()
        if name in raw:
            plan.uncertain.add("inline attachment")
        for fn, args, _ in calls(body, raw.keys() | numbered.keys() | helpers.keys()):
            if fn in raw:
                add(plan, raw[fn], args[0] if args else "", body)
            elif fn in numbered:
                if len(args) >= 2 and args[0].isdigit():
                    add(plan, numbered[fn] + f"{int(args[0]):03d}-", args[1], body)
                else:
                    plan.uncertain.add("dynamic capture number")
            else:
                formals, helper, outputs = helpers[fn]
                fields = [p.split(":")[0].split()[-1] for p in formals]
                for emitter, values, pos in outputs:
                    # Only some calls request the launch or icon prompt capture.
                    flags = {p.split(":")[0].split()[-1] for p in formals if re.search(r":\s*Bool\b", p)}
                    gate = re.findall(r"\bif\s+(\w+)[^{]*\{[^{}]*$", helper[:pos])
                    if gate and gate[-1] in flags:
                        flag = gate[-1]
                        actual = next((a.split(":", 1)[1].strip() for a in args
                                       if re.match(flag + r"\s*:", a)), None)
                        default = formals[fields.index(flag)].partition("=")[2].strip()
                        if (actual or default) == "false":
                            continue
                        if (actual or default) != "true":
                            plan.uncertain.add("conditional capture")
                    expr = values[0] if values else ""
                    if expr in fields:
                        slot = fields.index(expr)
                        expr = args[slot] if slot < len(args) else ""
                    add(plan, raw[emitter], expr, body)
        if not plan.labels and not re.search(r"\b(XCTAssert\w*|require[ds]?|expect|need)\s*\(", masked(body)):
            plan.uncertain.add("no recognized assertions or captures")
    owners = defaultdict(list)
    for name, plan in plans.items():
        for label in plan.labels:
            owners[label].append(name)
    for label, tests in owners.items():
        if len(tests) > 1:
            for name in tests:
                plans[name].uncertain.add("shared capture " + label)
    return plans


def read(path: Path):
    if path.is_symlink():
        raise ValueError("symlinked " + path.name)
    return json.loads(path.read_text(encoding="utf8"))


def valid_file(path: Path, expected) -> bool:
    if not isinstance(expected, str) or not re.fullmatch(r"[a-f0-9]{64}", expected):
        return False
    if path.is_symlink() or path.parent.is_symlink() or not path.is_file() or not path.stat().st_size:
        return False
    with path.open("rb") as handle:
        return hashlib.file_digest(handle, "sha256").hexdigest() == expected


def result_log(folder: Path, case: str, summary: dict, selected: list[str]):
    # Filter on the actual XCTest class. A suite summary, an attachment and
    # an -only-testing argument are each insufficient evidence of a pass.
    path = folder / "test.log"
    if path.is_symlink() or not path.is_file():
        return {}, ["no individual test log"]
    target = re.escape(case)
    pattern = (r"Test Case '-\[(?:" + target + r"\.)?" + target +
               r" (test\w+)\]' (passed|failed|skipped)(?: \((\d+(?:\.\d+)?) seconds?\))?\.?[ \t\r]*$")
    trials = re.findall(pattern, path.read_text(errors="replace", encoding="utf8"), flags=re.MULTILINE)
    events = {name: (state, float(seconds) if seconds else None) for name, state, seconds in trials}
    problems = []
    if any(seconds is not None and not math.isfinite(seconds) for _, seconds in events.values()):
        raise ValueError("invalid case duration")
    if len(events) != len(trials):
        problems.append("multiple results for one test")
    counts = Counter(item[1] for item in trials)
    if not trials or summary.get("totalTestCount") != len(trials) or any(
        summary.get(key + "Tests") != counts[key] for key in ("passed", "failed", "skipped")
    ) or summary.get("expectedFailures", 0):
        problems.append("log and result counts are incomplete or inconsistent")
    if selected and set(selected) != set(events):
        problems.append("selected methods and test log disagree")
    return events, problems


def checked_frames(folder, meta, report, case):
    """Cross-check both manifests and local media, keeping derived frames separate."""
    problems = []
    movie = meta.get("video")
    if (not isinstance(movie, dict) or movie.get("file") != "flow.mp4"
            or movie != report.get("recording") or not valid_file(folder / "flow.mp4", movie.get("sha256"))):
        problems.append("unverified walkthrough")
    source = meta["captures"]
    rows = report["screens"]
    if not isinstance(source, list) or not isinstance(rows, list):
        return {}, ["invalid capture lists"]
    expected = {s["name"]: s for s in source}
    labels = {s["name"] for s in rows}
    if len(expected) != len(source) or len(labels) != len(rows) or set(expected) != labels:
        return {}, ["missing or repeated manifest entries"]
    found = defaultdict(dict)
    last = -1
    for row in rows:
        label = row["name"]
        original = expected[label]
        test = re.fullmatch(re.escape(case) + r"/(test\w+)\(\)", row["test"])
        if not test or not LABEL.fullmatch(label):
            problems.append("invalid test or label")
            continue
        identity = ("test", "file", "sha256", "elapsed", "timestamp", "origin")
        if any(row.get(key) != original.get(key) for key in identity):
            problems.append("capture identity changed for " + label)
            continue
        elapsed = row.get("elapsed")
        if type(elapsed) not in (int, float) or not math.isfinite(elapsed) or elapsed < 0 or elapsed < last:
            problems.append("invalid capture chronology")
        else:
            last = elapsed
        if (not re.fullmatch(r"screens/[A-Za-z0-9_-]+\.(?:png|jpe?g)", row["file"])
                or not valid_file(folder / row["file"], row["sha256"])):
            problems.append("missing or altered image " + label)
            continue
        if row.get("origin") == "recording":
            if not movie or movie.get("sha256") != row.get("recordingSHA256"):
                problems.append("unverified recording frame " + label)
            continue
        if row.get("origin") != "XCTest" or Path(row["file"]).stem != label:
            problems.append("unverified attachment origin " + label)
            continue
        if type(row.get("timestamp")) is not int or row["timestamp"] <= 0:
            problems.append("invalid attachment timestamp " + label)
            continue
        if row.get("exclusionReason"):
            state = "excluded"
        elif row.get("timingReview"):
            state = "timing review"
        else:
            state = "verified"
        found[test[1]][label] = state
    return dict(found), problems


def inspect_run(folder: Path, slug: str, scheme: str):
    """Missing files, bad metadata and partial exports are unknowns, never passes."""
    case = scheme + "UITests"
    info = dict(run=folder.name, start=None, selected=None, reported=set(), issues=[], events={}, frames={},
                confirmedFailures=set())
    try:
        if folder.is_symlink():
            raise ValueError("symlinked checkpoint")
        meta = read(folder / "capture.json")
        if meta.get("name") != folder.name or meta.get("scheme") != scheme:
            raise ValueError("capture identity disagrees with app or run")
        # An archived manifest can tell us a method was attempted. It cannot
        # establish its result, even when the suite summary claims all passed.
        for row in meta.get("captures", []):
            candidate = re.fullmatch(re.escape(case) + r"/(test\w+)\(\)", row.get("test", ""))
            if candidate:
                info["reported"].add(candidate[1])
        selection = meta.get("selected")
        if (not isinstance(selection, list) or any(not METHOD.fullmatch(value) for value in selection)
                or len(set(selection)) != len(selection)):
            info["issues"].append("missing or ambiguous test selection")
            selection = []
        else:
            info["selected"] = selection
        start = datetime.fromisoformat(meta["start"])
        if not start.tzinfo:
            raise ValueError("ambiguous run start time")
        info["start"] = start.timestamp()
        if not (folder / "test.log").is_file():
            info["issues"].append("no individual test log")
            return info
        summary = read(folder / "summary.json")
        events, issues = result_log(folder, case, summary, selection)
        info["events"] = events
        info["issues"].extend(issues)
        # The result and media are independent. A test can fail before the
        # first screenshot or before the comparison export reaches this host.
        if not info["issues"]:
            info["confirmedFailures"] = {name for name, (state, _) in events.items() if state == "failed"}
        if any(seconds is None for _, seconds in events.values()):
            info["issues"].append("missing case duration")
        report = read(folder / "comparison.json")
        if (report["run"], report["app"], report["scheme"]) != (folder.name, slug, scheme):
            raise ValueError("comparison identity disagrees with app or run")
        frames, issues = checked_frames(folder, meta, report, case)
        info["frames"] = frames
        info["issues"].extend(issues)
        if events and frames.keys() - events.keys():
            info["issues"].append("attachments outside individual results")
    except OSError as exc:
        info["issues"].append("unavailable " + Path(exc.filename or folder.name).name)
    except (KeyError, ValueError, TypeError, AttributeError, OverflowError) as exc:
        info["issues"].append("invalid metadata " + str(exc)[:100])
    return info


PRIORITY = ["failed", "partial", "changed", "unseen", "skipped", "unknown", "review", "source"]
MATCHED = {"matched", "assertions-only"}


def assess(name: str, plan: Plan, runs: list[dict]) -> dict:
    """Keep one method in one attempt. Never union frames across reruns."""
    attempts = []
    for run in runs:
        frames = run["frames"].get(name, {})
        event = run["events"].get(name)
        elsewhere = {label: owner for owner, items in run["frames"].items() if owner != name
                     for label in plan.labels.intersection(items)}
        if event or frames or elsewhere or name in run["reported"] or name in (run["selected"] or []):
            attempts.append((run, event, frames, elsewhere))

    record = dict(test=name, expected=sorted(plan.labels), sourceWarnings=sorted(plan.uncertain),
                  lastRun=None, result=None, seconds=None, missing=sorted(plan.labels),
                  extra=[], moved={}, flagged={}, state="unseen")
    if attempts:
        run, event, frames, elsewhere = attempts[-1]
        record.update(lastRun=run["run"], result=event[0] if event else None,
                      seconds=event[1] if event else None,
                      missing=sorted(plan.labels - frames.keys()),
                      extra=sorted(frames.keys() - plan.labels), moved=elsewhere,
                      flagged={k: v for k, v in frames.items() if v != "verified"})
        if name in run["confirmedFailures"]:
            record["state"] = "failed"
        elif run["issues"]:
            record["state"] = "unknown"
        elif event and event[0] != "passed":
            record["state"] = event[0]
        elif record["extra"] or elsewhere:
            record["state"] = "changed"
        elif not event:
            record["state"] = "unknown"
        elif record["missing"]:
            record["state"] = "partial"
        elif record["flagged"]:
            record["state"] = "review"
        else:
            record["state"] = "matched" if plan.labels else "assertions-only"
    if plan.uncertain and record["state"] != "failed":
        record["state"] = "source"
    return record


def app_report(root: Path, slug: str, scheme: str, declared: list[str], allowed_runs=None) -> dict:
    folder = root / "apps" / slug
    plans = source_plan(folder / "UITests", scheme + "UITests")
    if not plans:
        raise ValueError(f"No current XCTest methods under apps/{slug}/UITests")
    # Local results can land before their review notes. Only direct run
    # directories are candidates. Do not unpack or trust archived bundles.
    prefix = "books" if slug == "openapplebooks" else slug.removeprefix("open")
    checkpoints = root / "checkpoints"
    names = set(declared)
    if allowed_runs is None:
        names.update(p.name for p in checkpoints.glob(prefix + "-*")
                     if p.is_dir() and re.fullmatch(prefix + r"-\d{2,3}", p.name))
    else:
        names.intersection_update(allowed_runs)
    if any(not RUN.fullmatch(name) for name in names):
        raise ValueError("Unexpected checkpoint identifier for " + slug)
    runs = [inspect_run(checkpoints / name, slug, scheme) for name in sorted(names)]
    runs.sort(key=lambda run: (run["start"] is None, run["start"] or 0, run["run"]))
    methods = [assess(name, plan, runs) for name, plan in sorted(plans.items())]
    matched = [entry for entry in methods if entry["state"] in MATCHED]
    matched_labels = {label for t in matched for label in t["expected"]}
    planned = {label for plan in plans.values() for label in plan.labels}
    counts = dict(tests=len(methods), matched=len(matched),
                  assertionsOnly=sum(t["state"] == "assertions-only" for t in matched),
                  remaining=len(methods) - len(matched), labels=len(planned), matchedLabels=len(matched_labels))
    audit = []
    for run in runs:
        events = run["events"]
        audit.append(dict(run=run["run"], selected=run["selected"], issues=sorted(set(run["issues"])),
                          results=dict(Counter(state for state, _ in events.values())),
                          retiredTests=sorted((set(events) | run["reported"]) - plans.keys())))
    return dict(scheme=scheme, counts=counts, methods=methods, checkpoints=audit)


def audit(root: Path, apps=(), *, allowed_runs=None):
    """Audit local runs, or only declared runs included in a publication snapshot.

    Pass a flat iterable of names or a mapping of app slug to iterable of names.
    An empty collection permits no runs. None discovers new local folders too.
    """
    root = Path(root)
    if allowed_runs is not None and not isinstance(allowed_runs, Mapping):
        if isinstance(allowed_runs, (str, bytes)):
            raise ValueError("Expected a collection of permitted run names")
        allowed_runs = frozenset(allowed_runs)
    projects = read(root / "docs" / "projects.json")
    histories = read(root / "docs" / "checkpoints.json")
    selected = set(apps) or set(histories)
    unknown = selected - histories.keys()
    if unknown:
        raise ValueError("Unknown iOS app " + ", ".join(sorted(unknown)))
    totals, reports, remaining = Counter(), {}, []
    for slug in sorted(selected):
        scheme = projects[slug]["name"]
        if not SLUG.fullmatch(slug) or not re.fullmatch(r"Open[A-Za-z0-9]+", scheme):
            raise ValueError("Unexpected project identifier")
        permitted = allowed_runs.get(slug, ()) if isinstance(allowed_runs, Mapping) else allowed_runs
        report = app_report(root, slug, scheme, list(histories[slug]["runs"]), permitted)
        reports[slug] = report
        totals.update(report["counts"])
        for entry in report["methods"]:
            if entry["state"] not in MATCHED:
                remaining.append(dict(app=slug, scheme=scheme, test=entry["test"], state=entry["state"],
                                      lastRun=entry["lastRun"], seconds=entry["seconds"],
                                      missing=entry["missing"], priority=1 + PRIORITY.index(entry["state"])))
    remaining.sort(key=lambda item: (item["priority"], -len(item["missing"]), item["app"], item["test"]))
    return dict(schema=1, scope=SCOPE, totals=dict(totals), apps=reports, remainingTests=remaining)


def compact(report: dict) -> dict:
    """Allowlist fields suitable for embedding in an offline review page."""
    def counts(source):
        fields = ("tests", "matched", "assertionsOnly", "remaining", "labels", "matchedLabels")
        result = {key: source[key] for key in fields}
        if any(type(n) is not int or n < 0 for n in result.values()):
            raise ValueError("Invalid method counts")
        return result

    apps = {}
    for slug, app in report["apps"].items():
        if not SLUG.fullmatch(slug):
            raise ValueError("Invalid app identifier")
        invalid_runs = {r["run"] for r in app["checkpoints"] if r["issues"]}
        methods = []
        for row in app["methods"]:
            name, state, run, seconds = row["test"], row["state"], row["lastRun"], row["seconds"]
            if (not METHOD.fullmatch(name) or state not in MATCHED and state not in PRIORITY
                    or run is not None and not RUN.fullmatch(run)):
                raise ValueError("Invalid method identifier, state or run")
            if seconds is not None and (type(seconds) not in (int, float)
                                        or not math.isfinite(seconds) or seconds < 0):
                raise ValueError("Invalid method duration")
            # An attachment can be verified even if a later assertion failed.
            # The totals give credit only to methods passing every check.
            good = set(row["expected"]) - set(row["missing"]) - set(row["flagged"])
            verified = 0 if run is None or run in invalid_runs else len(good)
            methods.append(dict(test=name, state=state, lastRun=run, seconds=seconds,
                                expected=len(row["expected"]), verified=verified))
        apps[slug] = dict(counts=counts(app["counts"]), methods=methods)
    return dict(schema=1, scope=SCOPE, totals=counts(report["totals"]), apps=apps)


def summary(report: dict) -> str:
    lines = [SCOPE, "", f"{'App':20} {'Tests':>6} {'Matched':>8} {'Log only':>9} {'Remain':>7} {'Labels':>13}"]
    counts = [(v["scheme"], v["counts"]) for v in report["apps"].values()]
    for title, row in [*counts, ("All", report["totals"])]:
        labels = f"{row['matchedLabels']}/{row['labels']}"
        lines.append(f"{title:20} {row['tests']:6} {row['matched']:8} {row['assertionsOnly']:9} "
                     f"{row['remaining']:7} {labels:>13}")
    lines += ["", "Matched includes log-only tests. Labels require one complete passing method."]
    for app in report["apps"].values():
        for run in app["checkpoints"]:
            if run["issues"]:
                lines.append(run["run"] + "  " + ", ".join(run["issues"][:3]))
    if report["remainingTests"]:
        lines += ["", "Priority   State     App                 Method"]
        for item in report["remainingTests"]:
            lines.append(f"{item['priority']:8}   {item['state']:9} {item['scheme']:19} {item['test']}")
    return "\n".join(lines)


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT, help="Repository root containing source and checkpoints")
    parser.add_argument("--app", action="append", default=[], help="Limit to one app directory name. Repeatable.")
    parser.add_argument("--declared-only", action="store_true", help="Limit to runs listed in docs/checkpoints.json")
    output = parser.add_mutually_exclusive_group()
    output.add_argument("--json", action="store_true", help="Print machine-readable JSON, including remainingTests")
    output.add_argument("--compact", action="store_true", help="Print allowlisted method status JSON for offline review")
    options = parser.parse_args(argv)
    try:
        allowed = None
        if options.declared_only:
            known = read(options.root / "docs" / "checkpoints.json")
            allowed = {slug: info["runs"] for slug, info in known.items()}
        result = audit(options.root, options.app, allowed_runs=allowed)
        if options.compact:
            print(json.dumps(compact(result), separators=(",", ":"), allow_nan=False))
            return 0
    except (OSError, ValueError, TypeError, KeyError) as exc:
        parser.error(str(exc))
    print(json.dumps(result, indent=2) if options.json else summary(result))
    return 0


if __name__ == "__main__":
    sys.exit(main())
