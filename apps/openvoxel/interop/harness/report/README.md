# Verified release coverage

Run this reducer from the repository root after completing the [independent server](../README.md), [supplement](../SUPPLEMENT.md), [release-name](../aliases/README.md), [stress](../stress/README.md), [early](../legacy/README.md) and [timing](../performance/README.md) checks with one executable. Keep the original reports private.

```sh
h=apps/openvoxel/interop/harness/report
python3 -B "$h/collect.py" --live checkpoints/interop-live-07 \
  --early checkpoints/interop-early-01 \
  --timing checkpoints/interop-performance-series-02 \
  --out aggregate.json
python3 -B -m unittest discover -s "$h" -v
```

Use an unused destination. Supply `VOXEL_REPORT_DIR` pointing to a private copy of the checkpoint root to enable replay and disagreement tests on the listed directory names. Other run names are supported by the command line. It reads the following UTF-8 JSON files.

| Option | Files |
| --- | --- |
| `--live` | `versions.json` from the CLI, `peer.json`, `supplement.json`, `stress.json`, `aliases-final.json` |
| `--early` | `report.json`, `audit.json` |
| `--timing` | `report.json` |

The reducer compares the native client digest across every report that supplies one. It checks the early report against its audit, confirms the 108 schema overlap and keeps the two wire families numbered 47 separate. The status and echo checks use peer observations. Both explicit and automatic selection must succeed for every modern release. An immediate early echo is never counted as a Play entry. Every timeline and benchmark column comes from measured samples. Warmup cycles are excluded. The 50th, 95th and 99th percentiles are the 20th, 38th and 40th sorted values of each 40-sample group.

The minimal invocation above expects a passing baseline with 953 checks. That includes 144 independent, 18 supplementary, 359 stress, 294 label and 138 earlier exchanges. The timing samples are separate. A disagreement stops publication. Keep and investigate the original failing reports. They contain more information than the aggregate, including ephemeral port numbers and local fixture bytes. The output contains a SHA-256 fingerprint for each input, the binary digest, fixed category names, numbers and validated release labels.

A mapped release name is an alias within its protocol family. No game distribution was launched. The fixtures do not establish a real account login, rendering or compatibility with server-specific plugins.

## Additional cross-checks

The [independent Go peer](../secondary/README.md) contributes 18 cases on 26.2, 26.3 and 26.4. Its `report.json` and `audit.json` must identify the same client as the base set. Both IP families need one status, keepalive and disconnect case for each wire number. Check that all 18 session traces pass the Go peer verifier before reducing the reports.

With the [paired streaming comparison](../performance/STREAM.md) available, include the two files `reproduction-1024.json` and `reproduction-2048.json`. The two studies use 28 and 24 pairs. The reducer requires the same baseline and candidate, recomputes the medians and faster-pair counts, and checks the complete number of output lines. The timing comparisons are separate from the 971 protocol cases.

```sh
python3 -B apps/openvoxel/interop/harness/report/collect.py \
  --live checkpoints/interop-live-08 --early checkpoints/interop-early-02 \
  --timing checkpoints/interop-performance-series-03 \
  --secondary checkpoints/interop-secondary-02 \
  --stream checkpoints/interop-optim-notebooks/records \
  --out optimized.json
```

For all private replay tests set `VOXEL_REPORT_DIR` to a directory containing both the baseline and the additional named run directories. The independent summary can be circulated without the private trace logs or raw socket records.

## Verifying the first legacy reply

The [greeting harness](../greeting/README.md) adds 284 cases on the 13 legacy names without offline login. Use `--greeting` with its private directory containing `report.json`, `audit.json` and `network.log`. The reducer replays the Linux socket trace through the verifier, checks both digests and reconciles each selector with the release index. It requires both initial response types on both loopback addresses for all 13 labels and all nine numbers. It publishes no peer data.

The aggregate keeps `stage` at `status` for these rows. An additional `greeting` flag means the separate check observed a challenge and a disconnect without sending any response. A first reply cannot be counted as a successful login.

The complete example for Rust client `0ed7493` has 1,255 checks, of which 22 new cases intentionally end before a socket connects. An absent or inconsistent receipt stops publication. The prior 953 and 971 case configurations remain available without this option.

```sh
python3 -B apps/openvoxel/interop/harness/report/collect.py \
  --live checkpoints/interop-live-11 \
  --early checkpoints/interop-early-05 \
  --timing checkpoints/interop-performance-series-06 \
  --secondary checkpoints/interop-secondary-05 \
  --greeting checkpoints/interop-greeting-03 \
  --stream checkpoints/interop-stream-11 \
  --out with-greetings.json
```

### Inspect protocol 39 separately

Pass `--protocol-39` alongside `--greeting` to include the [focused first-reply study](../greeting/README.md#protocol-39-first-replies). The counts overlap the primary study. The reducer rechecks the socket log for each plan, expects both reports to use the same executable, verifies all three selectors on each address family and requires the old releases to remain at first reply. It saves the extra results under `protocol39` and two more input hashes under `sources`. The main count stays at 1,255.

For the original decoder, set `FOCUS` to the private directory with its focused report, network log and audit. This example uses the original lab directory names. The optional environment paths enable all replay tests for those reports. Each subsequent build needs a complete matching input set.

```bash
set -euo pipefail
umask 077
h=apps/openvoxel/interop/harness/report
out=$(mktemp -d "$PWD/checkpoints/coverage.XXXXXXXX")
VOXEL_REPORT_DIR="$PWD/checkpoints" VOXEL_PROTOCOL39_DIR="$FOCUS" python3 -B -m unittest discover -s "$h" -v
python3 -B "$h/collect.py" \
  --live checkpoints/interop-live-11 --early checkpoints/interop-early-05 \
  --timing checkpoints/interop-performance-series-06 --secondary checkpoints/interop-secondary-05 \
  --greeting checkpoints/interop-greeting-03 --protocol-39 "$FOCUS" \
  --stream checkpoints/interop-stream-11 --out "$out/aggregate.json"
sha256sum "$out/aggregate.json"
```

Run `python3 -B "$h/check_page.py"` with Playwright and local Chromium to check the [published offline page](../../docs/results.html). Add `--chromium /absolute/path/to/chrome-headless-shell` for an existing browser outside the default cache. With `--source /path/to/aggregate.json`, the check also requires byte equality with the exact input sealed into that page. Fresh measurements have distinct hashes. The browser stays offline throughout the seven viewport checks.

### Additional release checks

Pass `--protocol-47` with the [format selection study](../greeting/PROTOCOL47.md)
and `--sweep` with the [Rust release sweep](../../docs/release-sweep.md).
Each directory needs `report.json`, `network.log` and `audit.json`. Both
options require the greeting baseline. The reducer reruns the corresponding
trace reviewers, checks the client digest and compares the two protocol 47
groups and every release name, ID and stage against the existing rows. These
154 and 792 checks stay separate from the 1,255-case matrix, as do the 162
protocol 39 checks. They overlap. The kit commands on each release use names
to disambiguate the two formats at 47.

### Server libraries by wire ID

`--servers QUARRY LIBRARY` adds the [Quarry](../independent-server/README.md)
and [Node](../library-server/README.md) checks as a pair. For Quarry supply
`all.json`, `all.audit.json` and `all.trace`. For Node supply `all.json`,
`all.audit.json`, `all.network.log` and the corresponding three files named
`defaults.*`. The reducer runs the repository's Python and Node reviewers
offline with the same explicit client digest. The review needs Node 22+
but no server packages. It compares both Quarry families, the library's pinned
codec plan and the default timers, then records nine additional hashes. The
published page omits the private socket addresses and process details.

Rows describe tested codecs for a modern wire ID. The early 1.4.2 row at 47
cannot inherit 1.8 results. ID 108 used a stable Quarry codec and a prerelease
Node codec. Node's `1.7` resolves to `1.7.10`. The two Node labels sharing 763
are preserved. The 22 IDs exercised by both suites, two additional Quarry IDs
(4 and 485) and 26 other Node IDs leave 776–778 to the independent Go fixture.
The release and case counts stay unchanged.

### Reproduce the current page

Use this Bash command from the repository root. Point `run` at a private directory containing the complete set for one build, including its own traced greeting and Go reports. Keep the original runs intact. The timing input is the first full candidate run of the balanced series. The stream input compares against the older client from before output buffering.

```bash
set -euo pipefail
umask 077
run="$PWD/checkpoints/interop-end-to-end-20261215/shipped"
out=$(mktemp -d "$PWD/checkpoints/coverage.XXXXXXXX")
h=apps/openvoxel/interop/harness/report
VOXEL_REPORT_DIR="$PWD/checkpoints" \
VOXEL_PROTOCOL39_DIR="$PWD/checkpoints/interop-session-20261215/greeting-protocol-39" \
VOXEL_EXTENDED_DIR="$run" python3 -B -m unittest discover -s "$h" -v
python3 -B "$h/collect.py" --live "$run/live" --early "$run/early" \
  --greeting "$run/greeting-baseline" --protocol-39 "$run/greeting-protocol-39" \
  --protocol-47 "$run/greeting-protocol-47" --sweep "$run/sweep" \
  --servers "$run/quarry" "$run/node-verified" \
  --secondary "$run/secondary" --timing "$run/timing" --stream "$run/stream-reference" \
  --out "$out/aggregate.json"
echo "63a152701fda4e009505f4bb0ee8258eeeca357d1279cc376bbcdf470212ac2f  $out/aggregate.json" | sha256sum -c -
chromium="$HOME/.cache/ms-playwright/chromium_headless_shell-1243/chrome-headless-shell-linux64/chrome-headless-shell"
.venv/bin/python -B "$h/check_page.py" --chromium "$chromium" --source "$out/aggregate.json"
```

The digest above pins a reduction of the saved input bytes. A fresh measurement has its own timestamps, ports, timings and source hashes. The HTML should only embed an aggregate verified against its own client SHA-256. The final browser check compares the embedded bytes and exercises the release filters offline.
