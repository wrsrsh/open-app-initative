#!/usr/bin/env python3
"""Validate repeated wire_bench runs before reporting distributions."""
import argparse
import hashlib
import json
from pathlib import Path
from statistics import median
import re


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def validated(value):
    if not isinstance(value, int) or value <= 0:
        raise ValueError("positive integer required")
    return value


def process_time(path):
    data = path.read_text()
    def select(key):
        matches = [s.partition(":")[2].strip() for s in data.splitlines()
                   if s.strip().startswith(key + ":")]
        if len(matches) != 1:
            raise ValueError("missing or ambiguous process counter " + key)
        return matches[0]
    if select("Exit status") != "0":
        raise ValueError("benchmark did not complete")
    return dict(peak_rss_kib=validated(int(select("Maximum resident set size (kbytes)"))),
                user_seconds=float(select("User time (seconds)")),
                system_seconds=float(select("System time (seconds)")))


def trials(sample):
    if sample.get("scope") != "in-memory codec only":
        raise ValueError("unexpected workload")
    tests = {}
    for row in sample["samples"]:
        key = row["case"]
        if key in tests or not re.fullmatch("[a-z0-9_]+", key):
            raise ValueError("duplicated or invalid benchmark case")
        for name in ("payload_bytes", "corpus_frames", "wire_bytes"):
            validated(row[name])
        if [item["op"] for item in row["results"]] != ["encode", "decode"]:
            raise ValueError("missing operation")
        for item in row["results"]:
            ns = validated(item["elapsed_ns"])
            count = validated(item["count"])
            if item["frames_per_second"] != count * 1_000_000_000 // ns:
                raise ValueError("throughput does not match count and elapsed time")
            if item["timed_individually"] != 2048:
                raise ValueError("latency sample size")
            if not 0 <= item["p50_ns"] <= item["p95_ns"] <= item["p99_ns"]:
                raise ValueError("inverted percentiles")
        tests[key] = row
    if set(tests) != {"control", "position", "plain_4k", "zlib_4k_pattern",
                      "zlib_4k_entropy", "zlib_64k_pattern"}:
        raise ValueError("incomplete corpus")
    return tests


def combine(folder):
    files = sorted(folder.glob("run-*.json"))
    if len(files) < 3:
        raise ValueError("need at least three complete repeats")
    repeats, cases = [], []
    for path in files:
        number = int(path.stem.removeprefix("run-"))
        data = json.loads(path.read_text())
        cases.append(trials(data))
        timing = folder / f"time-{number}.txt"
        repeats.append(dict(trial=number, sha256=digest(path), **process_time(timing),
                            samples=data["samples"]))
    if {r["trial"] for r in repeats} != set(range(1, len(files)+1)):
        raise ValueError("unexpected trial labels")
    summary = []
    for label, first in cases[0].items():
        spec = {k: v for k, v in first.items() if k != "results"}
        if any(any(row[label][k] != value for k, value in spec.items()) for row in cases):
            raise ValueError("corpus changed between repeats")
        for index in (0, 1):
            rows = [r[label]["results"][index] for r in cases]
            if len({r["count"] for r in rows}) != 1:
                raise ValueError("trial length changed")
            counters = {}
            for name in ("frames_per_second", "p50_ns", "p95_ns", "p99_ns"):
                values = [row[name] for row in rows]
                counters[name] = dict(min=min(values), median=median(values), max=max(values))
            summary.append(dict(**spec, op=rows[0]["op"], count=rows[0]["count"], **counters))
    return dict(scope="Single-threaded in-memory Rust frame codec. Excludes network, game, graphics and start-up.",
                method="One thousand twenty-four warmups. Bulk throughput and 2048 individually timed calls measured separately. Medians are across trials, including the median of each trial’s percentile. Clock overhead retained.",
                trials=len(files), peak_rss_kib=max(r["peak_rss_kib"] for r in repeats),
                binary_sha256=digest(folder/"wire_bench"), build=(folder/"build.txt").read_text().splitlines(),
                aggregate=summary, observations=repeats)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    args = parser.parse_args()
    result = combine(args.folder)
    target = args.folder / "metrics.json"
    body = json.dumps(result, indent=2, ensure_ascii=False) + "\n"
    with target.open("x", encoding="utf8") as fp:
        fp.write(body)
    print("SHA256", digest(target), "Peak process RSS (KiB)", result["peak_rss_kib"])
    for sample in result["aggregate"]:
        rate = sample["frames_per_second"]
        print(sample["case"], sample["op"], rate["median"], (rate["min"], rate["max"]),
              sample["p50_ns"]["median"], sample["p99_ns"]["median"])
