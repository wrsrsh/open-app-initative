#!/usr/bin/env python3
"""Exercise a trusted sealed kit twice in empty directories on Linux."""

import argparse
from collections import Counter
import json
import os
from pathlib import Path
import re
import subprocess
import tarfile
import tempfile
import zipfile

import sweep
from build import EXECUTABLES, NAME, PAYLOAD, ROOT, check, manifest, sha


RELEASES = {"1.8.8": (47, 6, 2), "1.20.4": (765, 10, 3), "26.4": (778, 10, 3)}


ORIGINAL = "9da9934daa522a2e1413a4290ef0f10f48199fb2fad8d08c09e8456b4d34f456"
FIELD = "7f048ced25a823d369f23ab3d4236668fcc58b2de0c389e27714e017470cab88"
TRACKER = "27d75a270bd6563b178a49a849553ae0ae088c7f7de9f187f2aa0338485934c6"
RELEASE = "04fcc1a1772eb4bfd8ce2f4b9a3874417d959b33dc186047c0a7d63e0e22ee09"
PAIRS = {
    ORIGINAL: ("a3a4135dfab7c55c34ae00b89dfe1ccad585ccb6739e3e2ce9b2114d7f074671",
               "0ca3f5b756fc21b8e830dad2ac982786901716027c476f4fa69fdeab223ba3da"),
    FIELD: ("8f684c8342a0951184ae8a6004ab166fddaf39cc91df696c8516476e281fbf68",
            "c5ef985e1b1b30f748f23978bad37ae3bc17f5005d101d868a394e330629c19b"),
    TRACKER: ("c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7",
              "5300c035359cfa63d006f3d7f91470f9e92f1dd022575773bb886cee85552f9d"),
    RELEASE: ("ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8",
              "b4c78553a3387f80336a682439c22b95f0e9d8b2b8ca9be74539e56794d670fe"),
}
SWEEP = "2517cd4b9605faf917a93678ef2cfdd018a104417a087bf2aa0a156edf21c9d1"
COLUMNS = "f7919cd8afd996de9e4349b8d32f7d389dd5497aaf3f1eeab14920c9da3e900f"
PLAN = "9b1482963c74ad3804599a9991e0c15784366c088b415e2478cd5fe5190e5b5e"


def payload_for(expected):
    # Only exact archive digests can select historical inventories.
    if expected not in (ORIGINAL, FIELD, TRACKER):
        return PAYLOAD
    tracker = PAYLOAD - {"bin/release_sweep"}
    if expected == TRACKER:
        return tracker
    field = tracker - {"bin/column_interest"}
    if expected == FIELD:
        return field
    return field - {"bin/voxel-mod-plan", "workshop.json"}


def require_pair(expected, hashes, local_rebuild):
    pair = (hashes["bin/voxel-link"], hashes["bin/local_peer"])
    if expected in PAIRS:
        check(pair == PAIRS[expected], "wrong client and peer pairing")
        if expected != ORIGINAL:
            check(hashes.get("bin/voxel-mod-plan") == PLAN, "wrong planner")
        if expected in (TRACKER, RELEASE):
            check(hashes.get("bin/column_interest") == COLUMNS, "wrong column tracker")
        if expected == RELEASE:
            check(hashes.get("bin/release_sweep") == SWEEP, "wrong release sweep")
        return
    check(local_rebuild, "unknown kit digest, use --local-rebuild only for your trusted build")
    # A local build on another host can legitimately produce new hashes. Never
    # accept a combination drawn from two different published releases.
    check(pair == PAIRS[RELEASE] or all(
        client != pair[0] and peer != pair[1] for client, peer in PAIRS.values()
    ), "mixed release pair")


def inspect(archive, expected, local_rebuild=False):
    payload = payload_for(expected)
    executables = EXECUTABLES & payload
    check(sha(archive.read_bytes()) == expected, "wrong archive checksum")
    names = set()
    files = {}
    with tarfile.open(archive) as tar:
        for item in tar:
            check(item.name not in names, "repeated member")
            names.add(item.name)
            check((item.mtime, item.uid, item.gid) == (0, 0, 0), "noncanonical metadata")
            if item.name in (NAME, NAME + "/bin", NAME + "/notices"):
                check(item.isdir() and item.mode == 0o755, "unexpected directory")
                continue
            rel = item.name.removeprefix(NAME + "/")
            check(item.name.startswith(NAME + "/") and rel in payload | {"SHA256SUMS"}
                  and item.isfile() and 0 < item.size < 16_000_000, "unexpected member")
            check(item.mode == (0o755 if rel in executables else 0o644), "wrong member permissions")
            files[rel] = tar.extractfile(item).read()
    check(set(files) == payload | {"SHA256SUMS"}, "incomplete kit")
    check(files.pop("SHA256SUMS") == manifest(files), "manifest mismatch")
    hashes = {name: sha(files[name]) for name in sorted(executables)}
    require_pair(expected, hashes, local_rebuild)
    return hashes


def invoke(cwd, *args, status=0, stdin=b"", timeout=15):
    # Supply a fictional shell identity so Bash doesn't query the system name
    # service for a missing USER in this deliberately minimal environment.
    env = {"PATH": "/usr/bin:/bin", "LC_ALL": "C", "HOME": str(cwd), "TMPDIR": str(cwd),
           "USER": "offline-demo", "LOGNAME": "offline-demo", "SHELL": "/bin/bash"}
    result = subprocess.run(args, cwd=cwd, env=env, input=stdin, capture_output=True, timeout=timeout)
    check(result.returncode == status, f"{Path(args[0]).name} exited with {result.returncode}")
    return result.stdout


def audit_trace(trace):
    counts = Counter()
    for line in trace.read_text().splitlines():
        match = re.match(r"^\s*\d+\s+(socket|listen|bind|connect)\(", line)
        check(match, "unrecognized network trace")
        op = match[1]
        counts[op] += 1
        if op == "socket":
            check("socket(AF_INET, SOCK_STREAM" in line, "unexpected socket type")
        elif op in ("bind", "connect"):
            check('sin_addr=inet_addr("127.0.0.1")' in line, "non-loopback endpoint")
    check(counts == {"socket": 8, "bind": 4, "listen": 4, "connect": 4},
          "unexpected number of socket calls")
    return dict(counts)


def archive_report(home, work, include_plan):
    # Only inert synthetic JSON. Keep this fixture outside the distribution.
    sample = work / "test declaration.zip"
    with zipfile.ZipFile(sample, "x", compression=zipfile.ZIP_DEFLATED) as z:
        z.writestr("fabric.mod.json", json.dumps(
            {"schemaVersion": 1, "id": "kit_check", "name": "Local sample", "version": "1.0.0"}))
    inspector = home / "bin/voxel-mod-report"
    doc = json.loads(invoke(work, inspector, "--json", "--", sample))
    check(doc["summary"]["inspected"] == doc["summary"]["unsupported"] == 1,
          "synthetic metadata did not produce an unsupported result")
    bad = work / "incomplete.zip"
    bad.write_bytes(b"PK")
    rejected = json.loads(invoke(work, inspector, "--json", "--", bad, status=1))
    check(rejected["summary"]["rejected"] == 1, "incomplete archive was not rejected")
    if include_plan:
        planner = home / "bin/voxel-mod-plan"
        # Test the report path independently of any canned declaration.
        mixed = invoke(work, inspector, "--json", "--", sample, bad, status=1)
        report = json.loads(invoke(work, planner, "--json", stdin=mixed))
        check([r["compatibility"] for r in report["inputs"]]
              == ["unsupported", "not_assessed"], "report pipeline changed outcomes")
        invoke(work, planner, "--json", stdin=b'{"report_version":1}', status=1)


def plan_summary(plan):
    expected = {"inputs": 5, "unsupported": 3, "undetermined": 1, "not_assessed": 1,
                "missing_required": 2, "missing_optional": 1, "unknown_predicates": 1}
    check(plan["plan_version"] == plan["source_report_version"] == 1,
          "unexpected planner version")
    check(all(plan["summary"][k] == v for k, v in expected.items()), "wrong review totals")
    check([row["compatibility"] for row in plan["inputs"]]
          == ["unsupported"] * 3 + ["not_assessed", "undetermined"], "changed input outcomes")
    check(plan["required_reference_cycles"] == [{"environment": "client", "inputs": [1, 2]}],
          "wrong reference cycle")
    return expected


def verify_plan(home, work, trace):
    args = ["./demo", "--plan"]
    if trace:
        args = ["strace", "-f", "-qq", "-e", "signal=none", "-e",
                "trace=socket,bind,listen,connect", "-o", trace, *args]
    output = invoke(home, *args).decode()
    check("NATIVE PORT REVIEW   |   5 inputs" in output
          and "Required reference cycle (client)   #1, #2" in output, "plan preview missing")
    planner = home / "bin/voxel-mod-plan"
    example = home / "workshop.json"
    result = plan_summary(json.loads(invoke(work, planner, "--json", example)))
    result["reportRoundTrip"] = True
    if trace:
        check(trace.read_bytes() == b"", "plan demo made an unexpected socket call")
        result["socketCalls"] = 0
    saved = work / "new report.txt"
    invoke(work, planner, "--output", saved, example)
    before = saved.read_bytes()
    check(saved.stat().st_mode & 0o777 == 0o600 and b"5 inputs" in before, "unsafe saved plan")
    invoke(work, planner, "--output", saved, example, status=2)
    check(saved.read_bytes() == before, "saved plan was overwritten")
    return result


def verify_demo(home, label, trace, columns):
    args = ["./demo"] if label == "26.4" else ["./demo", label]
    if trace:
        args = ["strace", "-f", "-qq", "-e", "signal=none", "-e",
                "trace=socket,bind,listen,connect", "-o", trace, *args]
    output = invoke(home, *args).decode()
    protocol, count, replies = RELEASES[label]
    events = [s for s in output.splitlines() if s.startswith(f"LINK p={protocol} ")]
    check(len(events) == count and "event=join" in events[0]
          and "event=disconnect final=true" in events[-1], "missing monitor event")
    check(f"PASS   {count} events observed, {replies} position replies" in output,
          "missing observer and peer confirmation")
    detail = {"protocol": protocol, "events": count, "repliesEach": replies}
    tracked = [s for s in output.splitlines() if s.startswith("Columns at radius ")]
    if columns:
        changes, total = (2, 25) if label == "1.8.8" else (4, 50)
        check(tracked == [f"Columns at radius 2   {changes} changes, {total} added, "
                          f"{total} removed. No terrain loaded."], "wrong column summary")
        detail["columns"] = {"radius": 2, "changes": changes, "added": total, "removed": total}
    else:
        check(not tracked, "unexpected column summary")
    if trace:
        detail["syscalls"] = audit_trace(trace)
        detail["traceSHA256"] = sha(trace.read_bytes())
    return detail


def sweep_command(work, args, network=None):
    if network is not None:
        args = ["strace", "-f", "-qq", "-e", "signal=none", "-e",
                "trace=socket,bind,listen,getsockname,connect", "-o", network, *args]
    return invoke(work, *args, timeout=90 if "--all" in args else 15)


def verify_sweep(home, work, report_dir, trace):
    pin = sha((home / "bin/voxel-link").read_bytes())
    executable = home / "bin/release_sweep"
    output = invoke(work, home / "demo", "--all", timeout=60).decode()
    check(output.splitlines() == [
        "Kit checksums match.",
        "PASS   792 checks across 104 release names on IPv4 and IPv6 loopback",
        "84 names reached Play entry, 7 reached offline login, 13 stopped at the first reply.",
        "Matched 336 position replies, 336 Play echoes and 14 early echoes.",
        "208 authentication stops, zero responses. All peers were synthetic.",
        f"Client SHA-256   {pin}",
    ], "wrong full sweep summary")
    for args in [("--check",), ("--check", "--all"), ("--all", "extra"),
                 ("--check", "47"), ("--check", "127.0.0.1"), ("--check", "auto")]:
        invoke(work, home / "demo", *args, status=2)
    invoke(work, home / "demo", "--check", "1.0.99", status=1)
    client = home / "bin/voxel-link"
    invoke(work, executable, client, "0" * 64, "--all", status=1)
    network = report_dir / "trace-sweep.log" if trace else None
    raw = sweep_command(work, [executable, client, pin, "--all", "--json"], network)
    rows = sweep.receipt(raw, pin)
    result = {"names": len(rows), "checks": sum(row["checks"] for row in rows),
              "reportSHA256": sha(raw), "selectors": [row["release"] for row in rows]}
    # The canonical roster is checked before using labels as arguments or paths.
    counts, traces = Counter(), {}
    for row in rows:
        label = row["release"]
        path = report_dir / f"trace-check-{label}.log" if trace else None
        text = sweep_command(work, [home / "demo", "--check", label], path)
        sweep.verify_selection(text, row, pin)
        if trace:
            data = path.read_bytes()
            counts.update(sweep.audit_cases(data.decode("ascii"), [row]))
            traces[label] = sha(data)
    if trace:
        result["syscalls"] = sweep.audit(network.read_text(), rows)
        check(dict(counts) == result["syscalls"], "selector traces differ from full sweep")
        result["selectorSyscalls"] = dict(counts)
        result["selectorTraceSHA256"] = traces
        result["traceSHA256"] = sha(network.read_bytes())
        (report_dir / "sweep.json").write_bytes(raw)
    executable.chmod(0o644)
    invoke(home, "./demo", "--all", status=1)
    executable.chmod(0o755)
    invoke(home, "./verify")
    return result


def exercise(archive, work, report_dir, trace, payload):
    destination = work / "empty"
    destination.mkdir()
    check(not list(destination.iterdir()), "extraction path not empty")
    invoke(destination, "tar", "-xzf", archive)
    home = destination / NAME
    invoke(work, home / "verify")
    versions = json.loads(invoke(home, "./bin/voxel-link", "versions", "--json"))
    check(versions["ok"] and versions["versions"] and versions["legacy"], "missing protocols")
    local = json.loads(invoke(home, "./bin/local_peer"))
    check(local["ok"] and local["synthetic"] and local["client_events_checked"],
          "local demo did not check client events")
    sessions = local["sessions"]
    check(len(sessions) == 3 and sum(len(s["events"]) for s in sessions) == 26,
          "wrong number of peer events")
    checked = {}
    columns = "bin/column_interest" in payload
    for label in RELEASES:
        log = report_dir / f"trace-{label}.log" if trace else None
        checked[label] = verify_demo(home, label, log, columns)
    invoke(work, home / "demo", "unsupported", status=2)
    include_plan = "bin/voxel-mod-plan" in payload
    archive_report(home, work, include_plan)
    plan = None
    if include_plan:
        log = report_dir / "trace-plan.log" if trace else None
        plan = verify_plan(home, work, log)

    # These mutations are confined to the disposable extraction.
    release_check = None
    if "bin/release_sweep" in payload:
        release_check = verify_sweep(home, work, report_dir, trace)
    if columns:
        tracker = home / "bin/column_interest"
        tracker.chmod(0o644)
        invoke(home, "./verify", status=1)
        tracker.chmod(0o755)
        invoke(home, "./verify")
    sums = home / "SHA256SUMS"
    original = sums.read_bytes()
    sums.write_bytes(original.split(b"\n", 1)[1])
    invoke(home, "./verify", status=1)
    sums.write_bytes(original)
    note = home / "START-HERE.txt"
    note.write_bytes(note.read_bytes() + b"changed")
    invoke(home, "./demo", status=1)
    check(set(p.relative_to(home).as_posix() for p in home.rglob("*") if p.is_file())
          == payload | {"SHA256SUMS"}, "unexpected runtime files")
    return {"releases": checked, "planner": plan, "sweep": release_check,
            "selfTestEvents": 26, "unsupportedMetadata": True,
            "rejectedTruncation": True, "rejectedShortManifest": True, "rejectedTamper": True}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--sha256", required=True, help="trusted archive SHA-256")
    parser.add_argument("--out", type=Path, required=True, help="new private evidence directory")
    parser.add_argument("--trace", action="store_true", help="require Linux strace for one set")
    parser.add_argument("--local-rebuild", action="store_true",
                        help="allow a trusted local revision 4 rebuild with a different digest")
    args = parser.parse_args()
    os.umask(0o077)
    archive, out = args.archive.resolve(strict=True), args.out.resolve()
    check(not out.is_relative_to(ROOT), "place evidence outside the interop sources")
    hashes = inspect(archive, args.sha256, args.local_rebuild)
    out.mkdir(mode=0o700)
    report = {"archiveSHA256": args.sha256, "bytes": archive.stat().st_size, "executables": hashes}
    for case in ("plain", "path with spaces"):
        with tempfile.TemporaryDirectory(prefix=case, dir=out) as d:
            report[case] = exercise(archive, Path(d), out, args.trace and case == "path with spaces",
                                    payload_for(args.sha256))
    check(sha(archive.read_bytes()) == args.sha256, "input changed during test")
    report["passed"] = True
    (out / "verification.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("Verified two fresh extractions and six CLI sessions with all packaged readers.")
    if report["plain"]["sweep"]:
        print("Both extractions passed all 792 release checks and all 104 individual selectors.")


if __name__ == "__main__":
    main()
