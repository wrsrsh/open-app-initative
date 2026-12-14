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

from build import EXECUTABLES, NAME, PAYLOAD, ROOT, check, manifest, sha


RELEASES = {"1.8.8": (47, 6, 2), "1.20.4": (765, 10, 3), "26.4": (778, 10, 3)}


def inspect(archive, expected):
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
            check(item.name.startswith(NAME + "/") and rel in PAYLOAD | {"SHA256SUMS"}
                  and item.isfile() and 0 < item.size < 16_000_000, "unexpected member")
            check(item.mode == (0o755 if rel in EXECUTABLES else 0o644), "wrong member permissions")
            files[rel] = tar.extractfile(item).read()
    check(set(files) == PAYLOAD | {"SHA256SUMS"}, "incomplete kit")
    check(files.pop("SHA256SUMS") == manifest(files), "manifest mismatch")
    return {name: sha(files[name]) for name in sorted(EXECUTABLES)}


def invoke(cwd, *args, status=0):
    # Supply a fictional shell identity so Bash doesn't query the system name
    # service for a missing USER in this deliberately minimal environment.
    env = {"PATH": "/usr/bin:/bin", "LC_ALL": "C", "HOME": str(cwd), "TMPDIR": str(cwd),
           "USER": "offline-demo", "LOGNAME": "offline-demo", "SHELL": "/bin/bash"}
    result = subprocess.run(args, cwd=cwd, env=env, input=b"", capture_output=True, timeout=15)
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


def archive_report(home, work):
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


def verify_demo(home, label, trace):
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
    if trace:
        detail["syscalls"] = audit_trace(trace)
        detail["traceSHA256"] = sha(trace.read_bytes())
    return detail


def exercise(archive, work, report_dir, trace):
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
    for label in RELEASES:
        log = report_dir / f"trace-{label}.log" if trace else None
        checked[label] = verify_demo(home, label, log)
    invoke(work, home / "demo", "unsupported", status=2)
    archive_report(home, work)

    # These mutations are confined to the disposable extraction.
    sums = home / "SHA256SUMS"
    original = sums.read_bytes()
    sums.write_bytes(original.split(b"\n", 1)[1])
    invoke(home, "./verify", status=1)
    sums.write_bytes(original)
    note = home / "START-HERE.txt"
    note.write_bytes(note.read_bytes() + b"changed")
    invoke(home, "./demo", status=1)
    check(set(p.relative_to(home).as_posix() for p in home.rglob("*") if p.is_file())
          == PAYLOAD | {"SHA256SUMS"}, "unexpected runtime files")
    return {"releases": checked, "selfTestEvents": 26, "unsupportedMetadata": True,
            "rejectedTruncation": True, "rejectedShortManifest": True, "rejectedTamper": True}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive", type=Path, required=True)
    parser.add_argument("--sha256", required=True, help="trusted archive SHA-256")
    parser.add_argument("--out", type=Path, required=True, help="new private evidence directory")
    parser.add_argument("--trace", action="store_true", help="require Linux strace for one set")
    args = parser.parse_args()
    os.umask(0o077)
    archive, out = args.archive.resolve(strict=True), args.out.resolve()
    check(not out.is_relative_to(ROOT), "place evidence outside the interop sources")
    hashes = inspect(archive, args.sha256)
    out.mkdir(mode=0o700)
    report = {"archiveSHA256": args.sha256, "bytes": archive.stat().st_size, "executables": hashes}
    for case in ("plain", "path with spaces"):
        with tempfile.TemporaryDirectory(prefix=case, dir=out) as d:
            report[case] = exercise(archive, Path(d), out, args.trace and case == "path with spaces")
    check(sha(archive.read_bytes()) == args.sha256, "input changed during test")
    report["passed"] = True
    (out / "verification.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("Verified two fresh extractions and six CLI sessions with both readers.")


if __name__ == "__main__":
    main()
