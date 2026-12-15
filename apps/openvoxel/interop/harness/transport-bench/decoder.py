"""Measure matched traffic bursts, then isolated frame/echo round trips on loopback."""
import argparse
import hashlib
import json
from itertools import islice
import os
from pathlib import Path
import random
import re
import sys
import zlib

import replay
from replay import check, digest, field, frame, var

# Keep the six byte streams aligned with the decoder study. The original
# transport runner still has its own six-case plan and no latency probes.
NAMES = ("time", "wide", "deflate", "deflate-mixed", "wide-zlib", "wide-mixed")
PROBES = 32
BUILDS = ("baseline", "candidate")
PAIRS = range(4, 257, 4)


def payload(size, index, irregular):
    header = b"\x3f" + field(b"Lab")
    if irregular:
        rng = random.Random(5588 + index)
        phrases = [rng.randbytes(16) for _ in range(8)]
        data = b"".join(rng.choice(phrases) + bytes([j % 32]) * 6 + rng.randbytes(2)
                        for j in range((size + 23) // 24))
    else:
        data = bytes([index & 255]) * size
    return header + data[:size - len(header)]


def workload(name):
    check(name in NAMES, "unknown workload")
    if name in replay.CASES:
        case = replay.fixture(name)
        bodies = list(islice(replay.bodies(name), PROBES))
    else:
        width, count, repeats = {
            "deflate-mixed": (2048, 256, 24), "wide-zlib": (65536, 32, 24),
            "wide-mixed": (65536, 32, 12),
        }[name]
        bodies = [payload(width, i, name.endswith("-mixed")) for i in range(count)]
        block = bytearray()
        for body in bodies:
            encoded = zlib.compress(body, 1)
            check(len(body) == width and zlib.decompress(encoded) == body, "fixture round trip")
            block.extend(field(var(width) + encoded))
        case = (bytes(block), b"", repeats, 256, count, width * count, 0)

    # Interleave a distinct barrier after each of the first 32 frames. Use a
    # single write so the timer includes delivery and work on the preceding body.
    threshold = case[3]
    probes = []
    for i, body in enumerate(bodies[:PROBES], 1):
        challenge = b"\0" + var(i)
        echo = frame(challenge, threshold)
        probes.append((frame(body, threshold) + echo, echo, len(body) + len(challenge)))
    check(len(probes) == PROBES, "incomplete probes")
    return case, probes


def distribution(values):
    ordered = sorted(values)
    size = len(ordered)
    check(size and all(type(v) is int and v > 0 for v in ordered), "invalid measurement")
    return {"n": size, **{f"p{p}": ordered[(size * p - 1) // 100] for p in (50, 95, 99)},
            "max": ordered[-1]}


def verify_case(result, index, count, client_cpu, case, probes):
    block, _, repeats, threshold, frames, decoded, _ = case
    rows = result["pairs"]
    check(len(rows) == count, "pair count")
    for i, row in enumerate(rows):
        order = list(BUILDS)
        if (i // 2 + index) % 2:
            order.reverse()
        check(type(row["cpu"]) is int and row["cpu"] == client_cpu and row["order"] == order,
              "unbalanced pair")
        for build in BUILDS:
            metrics = row[build]
            check(type(metrics["probe_ns"]) is list and len(metrics["probe_ns"]) == PROBES,
                  "missing latency sample")
            check(metrics["anonymous_kib"] <= metrics["rss_kib"], "resident memory")

    # A completed join contributes 6 incoming packets (130 decoded bytes),
    # plus one 3-byte setup packet when compression is enabled.
    compressed = threshold is not None
    receipt = {
        "frames_in": 6 + int(compressed) + frames * (repeats + 1) + 2 * PROBES,
        "frames_out": 6 + PROBES,
        "decoded_bytes": (130 + 3 * int(compressed) + decoded * (repeats + 1)
                          + sum(n for _, _, n in probes)),
    }
    expected = {
        "warm_frames": frames + 1, "blocks": repeats, "threshold": threshold,
        "block_sha256": hashlib.sha256(block).hexdigest(), "timed_frames": frames * repeats + 1,
        "timed_echoes": 1, "verified_receipt": receipt,
    }
    actual = {k: result[k] for k in expected}
    check(json.dumps(actual, sort_keys=True) == json.dumps(expected, sort_keys=True), "fixture or receipt")
    values = {}
    for build in BUILDS:
        values[build] = {key: distribution(r[build][key] for r in rows)
                         for key in ("cpu_ns", "elapsed_ns", "rss_kib", "anonymous_kib")}
        values[build]["probe_ns"] = distribution(t for r in rows for t in r[build]["probe_ns"])
    check(result["summary"] == replay.summarize(rows), "CPU summary")
    return values


def sources():
    return {p.name: digest(p) for p in (Path(__file__), Path(replay.__file__))}


def review(report, hashes):
    check(report["kind"] == "loopback-decoder-v1" and report["ok"] is True and
          report["host"] == replay.HOST and report["protocol"] == 47, "study identity")
    check(report["builds"] == hashes and report["sources"] == sources(), "digest mismatch")
    check(all(isinstance(report.get(k), str) and report[k] for k in ("python", "zlib", "kernel")),
          "missing environment")
    check(list(report["cases"]) == list(NAMES), "workload order")
    count = report["pairs_per_case"]
    cpus = report["cpus"]
    check(type(count) is int and count in PAIRS and len(cpus) == 2 and
          all(type(c) is int and c >= 0 for c in cpus) and cpus[0] != cpus[1], "study plan")
    for index, name in enumerate(NAMES):
        result = report["cases"][name]
        check(result["distributions"] == verify_case(
            result, index, count, cpus[1], *workload(name)), "distribution mismatch")


def run(args, hashes):
    check(sys.platform.startswith("linux"), "Linux required")
    allowed = os.sched_getaffinity(0)
    check(len(allowed) == 2 and args.peer_cpu in allowed, "select two CPUs and one peer CPU")
    cpus = [args.peer_cpu, (allowed - {args.peer_cpu}).pop()]
    os.sched_setaffinity(0, {cpus[0]})
    paths = {key: getattr(args, key).resolve(strict=True) for key in BUILDS}
    for key, path in paths.items():
        check(path.is_file() and os.access(path, os.X_OK) and digest(path) == hashes[key],
              key + " executable mismatch")
    report = {"kind": "loopback-decoder-v1", "host": replay.HOST, "protocol": 47,
              "builds": hashes, "sources": sources(), "cpus": cpus, "pairs_per_case": args.pairs,
              "python": sys.version.split()[0], "zlib": zlib.ZLIB_RUNTIME_VERSION,
              "kernel": os.uname().release, "cases": {}}
    with open(args.report, "x", encoding="utf-8", opener=lambda p, flags: os.open(p, flags, 0o600)) as output:
        for index, name in enumerate(NAMES):
            case, probes = workload(name)
            result = replay.run_case(paths, args.pairs, cpus, name, index, case=case, probes=probes)
            result["distributions"] = verify_case(result, index, args.pairs, cpus[1], case, probes)
            report["cases"][name] = result
            print(name, json.dumps(result["summary"]), flush=True)
        check({key: digest(path) for key, path in paths.items()} == hashes, "changed executable")
        check(report["sources"] == sources(), "changed benchmark")
        report["ok"] = True
        json.dump(report, output, separators=(",", ":"))
        output.write("\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    for key in BUILDS:
        parser.add_argument("--" + key, type=Path)
        parser.add_argument("--" + key + "-sha256", required=True)
    parser.add_argument("--pairs", type=int, default=128)
    parser.add_argument("--peer-cpu", type=int)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--review", action="store_true")
    args = parser.parse_args()
    hashes = {key: getattr(args, key + "_sha256") for key in BUILDS}
    check(all(re.fullmatch("[a-f0-9]{64}", h) for h in hashes.values()), "invalid SHA-256")
    if args.review:
        check(args.report.stat().st_size <= 8 << 20, "oversize report")
        data = json.loads(args.report.read_bytes())
        review(data, hashes)
        print(f"Verified {len(NAMES) * data['pairs_per_case']} pairs on CPUs {data['cpus']}")
    else:
        check(args.baseline and args.candidate and args.pairs in PAIRS, "missing builds or invalid pairs")
        run(args, hashes)


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        code = str(error) if type(error) is ValueError else type(error).__name__
        sys.exit(f"Decoder comparison failed ({code}).")
