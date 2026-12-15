# Focused first-echo timing

After the [short-session study](README.md#follow-up-a-short-session-tail), repeat a single protocol with a larger sample. This harness keeps the same peer codec, checks the same control exchanges and runs the same Rust command under GNU time. Each process gets a fresh numeric loopback listener. The timer covers the session through the first keepalive response. Its endpoints differ from the peer's first position-and-echo interval.

## Design

Choose one of 5, 47, 764, 775 or 778. Each group of four fresh processes runs A B B A or B A A B. The order switches after every group. `--reverse` changes which order comes first. After 50 warmup groups, the runner measures 5,000 groups for **10,000 sessions per build**, exactly 2,500 in each of the four positions. The 99th percentile uses rank 9,900. The independent smoke plan has one warmup group and two measured groups. Never include the traced rehearsal in timing results.

The runner verifies both executable digests before launching either program and again before writing its report. Every exchange must match the selected release's peer receipt and client output. An unexpected failure aborts the study. Review verifies codec metadata, order, slot, cycle, timings, frame counts, decoded bytes and every reported quantile from the individual observations. Reports use exclusive creation and mode 0600. Keep them private.

## Repeat on Linux

Use the [cached peer packages and schemas](README.md), two trusted executables and an empty directory. The commands below use the private baseline and candidate copies from [the short-frame comparison](../../docs/buffered-lengths.md). Run in Bash from `apps/openvoxel/interop`. Keep the four timed runs sequential.

```bash
set -euo pipefail
umask 077
ck="$(cd ../../../checkpoints && pwd)"
out="$ck/interop-session-20261215/next-sessions"
work=$(mktemp -d "$ck/echo.XXXXXXXX")
schemas="$ck/interop-peer-schemas"
unset NODE_OPTIONS DEBUG
export NODE_PATH="$ck/interop-peer-npm/node_modules" UV_THREADPOOL_SIZE=1
p=harness/performance
pins=(--baseline-sha256 afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d --candidate-sha256 c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7)
builds=(--baseline "$out/baseline" --candidate "$out/candidate" --schemas "$schemas")
sha256sum "$out/baseline" "$out/candidate" "$p"/{echo,cold,run,stats,windows,fixture}.cjs harness/stress/{link,flow}.cjs harness/audit.cjs "$schemas"/778.json > "$work/sources.sha256"
for id in 5 47 764 775 778; do
  flags=()
  if test "$id" = 764; then flags+=(--reverse); fi
  taskset -c 2,3 timeout 60s strace -f -qq -e signal=none -e trace=socket,bind,listen,connect -o "$work/$id.network.log" node "$p/echo.cjs" "${pins[@]}" "${builds[@]}" --protocol "$id" "${flags[@]}" --smoke --report "$work/$id.smoke.json"
  node harness/audit.cjs "$work/$id.smoke.json" "$work/$id.network.log" | tee "$work/$id.audit.json"
  node "$p/echo.cjs" "${pins[@]}" --review --report "$work/$id.smoke.json" > "$work/$id.summary.json"
  ECHO_SMOKE="$work/$id.smoke.json" node --test "$p/echo.test.cjs"
done
i=0
for cpus in 2,3 4,5 4,5 2,3; do
  i=$((i+1))
  flags=()
  if (( i % 2 == 0 )); then flags+=(--reverse); fi
  f="$work/run-$i"
  sha256sum --quiet -c "$work/sources.sha256"
  taskset -c "$cpus" timeout 400s node "$p/echo.cjs" "${pins[@]}" "${builds[@]}" --protocol 778 "${flags[@]}" --report "$f.json"
  taskset -c "$cpus" node "$p/echo.cjs" "${pins[@]}" --review --report "$f.json" > "$f.summary.json"
  sha256sum --quiet -c "$work/sources.sha256"
  sha256sum "$f.json" "$f.summary.json"
done
```

## Estimate p99 uncertainty

A rare delay can dominate a percentile. After reviewing the four reports above, this optional standard-library calculation resamples adjacent pairs in contiguous blocks of 100 pairs. Each block contains 50 complete groups with balanced build order. For each draw the two builds use the same block indices. A positive change means a longer p99 in B. These are descriptive intervals for one shared host, sensitive to cadence and block size.

```bash
python3 -B - "$work" <<'PY'
import json
import sys
from pathlib import Path

from collections import Counter
import math
import random


def p99_change(pairs, width):
    """Resample matched blocks. Return B minus A at the nearest-rank p99."""
    n = len(pairs)
    assert n > 0 and n % width == 0
    blocks = n // width
    rank = n - math.ceil(.99 * n) + 1
    columns = [sorted(((pair[j], i // width) for i, pair in enumerate(pairs)),
                      reverse=True) for j in (0, 1)]

    def quantile(values, counts):
        remaining = rank
        for value, block in values:
            remaining -= counts[block]
            if remaining <= 0:
                return value
        raise AssertionError("missing observations")

    rng = random.Random(303)
    changes = []
    for _ in range(5000):
        counts = Counter(rng.choices(range(blocks), k=blocks))
        a, b = (quantile(column, counts) for column in columns)
        changes.append(b - a)
    changes.sort()
    a, b = (column[rank - 1][0] for column in columns)
    return a, b, b - a, changes[124], changes[4874]


for index in range(1, 5):
    report = json.loads((Path(sys.argv[1]) / f"run-{index}.json").read_bytes())
    assert report["kind"] == "paired-echo"
    rows = [t for t in report["protocols"][0]["tests"] if t["cycle"] >= 0]
    assert len(rows) == 20000
    pairs = []
    for i in range(0, len(rows), 2):
        pair = {t["build"]: t["metrics"]["sessionUs"] for t in rows[i:i+2]}
        pairs.append((pair["baseline"], pair["candidate"]))
    before, after, change, low, high = p99_change(pairs, 100)
    assert before == report["summaryUs"]["baseline"]["session"]["p99"]
    assert after == report["summaryUs"]["candidate"]["session"]["p99"]
    print(index, before, after, change, low, high)
PY
```

The output is the run number, A p99, B p99, B minus A and the lower and upper 95% limits, all times in microseconds. Use the raw reports from a single run directory. This calculation does not replace the two-pin review.
