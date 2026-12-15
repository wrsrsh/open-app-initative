"""Review four balanced decoder runs and print Markdown tables from their raw samples."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

import decoder
from replay import check

LABELS = ("Plain 17 B", "Plain 4 KiB", "Repeated 2 KiB", "Irregular 2 KiB",
          "Repeated 64 KiB", "Irregular 64 KiB")


def verify_series(runs, pins):
    check(len(runs) == 4, "expected four runs")
    check(all(re.fullmatch("[a-f0-9]{64}", pins[k]) for k in decoder.BUILDS)
          and pins["baseline"] != pins["candidate"], "expected two distinct SHA-256 pins")
    cpus = runs[0]["cpus"]
    check([r["cpus"] for r in runs] == [cpus, cpus[::-1], cpus[::-1], cpus], "CPU order")
    seen = set()
    for run in runs:
        for field in ("pairs_per_case", "python", "zlib", "kernel"):
            check(run[field] == runs[0][field], "mismatched " + field)
        rows = [case["pairs"] for case in run["cases"].values()]
        digest = hashlib.sha256(json.dumps(rows, sort_keys=True).encode()).digest()
        check(digest not in seen, "repeated samples")
        seen.add(digest)
        decoder.review(run, pins)


def interval(summary):
    def percent(value):
        text = f"{100 * value:+.2f}"
        return "0.00" if text in ("-0.00", "+0.00") else text

    lo, hi = summary["bootstrap_95"]
    return f"{percent(summary['median_cpu_reduction'])} [{percent(lo)}, {percent(hi)}]"


def pooled(cases, key):
    rows = [pair[key] for case in cases for pair in case["pairs"]]
    frames = cases[0]["timed_frames"]
    echo = decoder.distribution(t for row in rows for t in row["probe_ns"])

    def middle(field):
        return decoder.distribution(row[field] for row in rows)["p50"]

    return [f"{middle('cpu_ns') / frames:.2f}", f"{middle('elapsed_ns') / 1e6:.2f}",
            middle("rss_kib"), middle("anonymous_kib"),
            *(f"{echo[p] / 1000:.2f}" for p in ("p50", "p95", "p99"))]


def tables(runs):
    def row(cells):
        return "| " + " | ".join(cells) + " |"

    cpu = [row(["Traffic", "Run 1", "Run 2", "Run 3", "Run 4"]), row(["---"] + ["---:"] * 4)]
    burst = [row(["Traffic", "CPU ns/frame", "Burst ms", "Median resident KiB", "Median anonymous KiB",
                  "Echo p50 µs", "Echo p95 µs", "Echo p99 µs"]), row(["---"] + ["---:"] * 7)]
    for name, label in zip(decoder.NAMES, LABELS, strict=True):
        cases = [r["cases"][name] for r in runs]
        cpu.append(row([label, *(interval(c["summary"]) for c in cases)]))
        before, after = (pooled(cases, key) for key in decoder.BUILDS)
        burst.append(row([label, *(f"{a} → {b}" for a, b in zip(before, after, strict=True))]))
    return "\n\n".join(("\n".join(cpu), "\n".join(burst)))


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    for key in decoder.BUILDS:
        parser.add_argument("--" + key + "-sha256", required=True)
    parser.add_argument("reports", type=Path, nargs=4)
    args = parser.parse_args()
    runs = []
    for path in args.reports:
        check(path.stat().st_size <= 8 << 20, "oversize report")
        runs.append(json.loads(path.read_bytes()))
    pins = {key: getattr(args, key + "_sha256") for key in decoder.BUILDS}
    verify_series(runs, pins)
    print(tables(runs))


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        reason = str(error) if type(error) is ValueError else type(error).__name__
        sys.exit(f"Decoder series failed ({reason}).")
