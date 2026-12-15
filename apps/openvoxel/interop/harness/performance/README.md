# Loopback latency and peak resident memory

This harness measures a trusted local `voxel-link` release on a shared Linux VM. It opens one numeric IPv4 loopback connection at a time, each on a new ephemeral listener. No discovery, accounts, remote hosts, world data, rendering or JVM are needed. The timings include a Node.js peer, Linux scheduling and loopback transport. They describe these control exchanges only.

## Repeat the study

Use the pinned Node.js packages from the [independent peer setup](../README.md) and the checksummed [778 community schema](../SUPPLEMENT.md). Make GNU time available at `/usr/bin/time`. The short rehearsal additionally needs `strace`. Use a fresh output directory and the same trusted release build for both stages. Commands below start at the repository root.

```sh
set -eu
umask 077
export NODE_PATH="$PWD/checkpoints/interop-peer-npm/node_modules"
h=apps/openvoxel/interop/harness
p="$h/performance"
schemas=checkpoints/interop-peer-schemas
out=checkpoints/interop-performance-local
mkdir "$out"
cp apps/openvoxel/interop/target/release/voxel-link "$out/voxel-link"
sha256sum "$out/voxel-link" "$p"/*.cjs > "$out/sources.sha256"

strace -f -qq -e trace=socket,bind,listen,connect -o "$out/network.log" \
  node "$p/run.cjs" --smoke --client "$out/voxel-link" \
    --schemas "$schemas" --report "$out/smoke.json"
node "$h/audit.cjs" "$out/smoke.json" "$out/network.log"
PERF_REPORT="$out/smoke.json" node --test "$p/performance.test.cjs"

node "$p/run.cjs" --client "$out/voxel-link" \
  --schemas "$schemas" --report "$out/report.json"
node "$p/review.cjs" "$out/report.json" > "$out/metrics.tsv"
PERF_REPORT="$out/report.json" node --test "$p/performance.test.cjs"
sha256sum -c "$out/sources.sha256"
sha256sum "$out/report.json" "$out/metrics.tsv" "$out/smoke.json" "$out/network.log"
```

The rehearsal uses one warm-up and two measured cycles for 60 traced network sessions. Keep rehearsal numbers out of the performance results. The full run uses the same fixture and per-connection address assertions without a system-call tracer. Each client has a four-second deadline. The study stops starting samples at 150 seconds, and a failed process, mismatched reply or invalid metric interrupts the run. Only a complete validated report can be written. Reports use exclusive creation.

## Study design

The [stress harness](../stress/README.md) supplies the peer's independent packet codecs, challenge generator and expected positions. The timing fixture uses whole writes and fixed, minimal configuration data. This is a typed fixture. The separate [full server check](../README.md) covers the independent server itself.

| Protocol | Peer | Position response | Configuration |
| --- | --- | --- | --- |
| 5 | Prismarine 1.7.10 | Position and stance | None, uncompressed |
| 47 | Prismarine 1.8.8 | Position | None |
| 764 | Prismarine 1.20.2 | Teleport ID | Single registry |
| 775 | Prismarine 26.1 | Teleport ID | Per-registry format |
| 778 | Pinned 26.4 proposal | ID, position and rotation | Staged compression and per-registry format |

Compression starts at 16 bytes where enabled. Protocol 778 uses the raw zero value for previous game mode, as documented in the supplement. All commands specify a numeric protocol. There is no automatic version detection. No timed session opens multiple connections.

The full plan compiles the peer codecs, runs four complete warm-up cycles (indices −4 through −1) and then runs 40 measured cycles (0 through 39). Each cycle first runs a no-network `--help` control. It then visits every protocol and operation, rotating their order each cycle. Every visit starts a fresh GNU time process and native CLI. Only the prepared peer codecs and the Node.js process persist. All 80 warm-up sessions and four warm-up controls remain in the raw JSON. The 800 measured sessions form 20 groups of 40, and the 40 measured controls form their own group.

| Operation | Completion criterion |
| --- | --- |
| `status` | Requested version and player counts match, and the native client validates the ping nonce |
| `join` | `--until join` returns after one decoded Play entry, without controls |
| `keepalive` | `--until keepalive` completes one position confirmation and one exact nonce echo |
| `soak` | `--until disconnect` completes 24 such pairs, then a valid peer disconnect |

Peer checks include the exact handshake address and port, version, name on joins, ordered packets, individual position responses, echo values, decoded byte and frame counts, client state and final pose. The reviewer rechecks the stored samples and recalculates the distributions. It cannot independently reconstruct the wire bytes from the report. The traced rehearsal checks socket types, addresses and port order.

## Reading the output

The TSV contains one distribution for each available metric and group. Times use microseconds. The empirical quantiles use nearest rank, `ceil(p × n)` with one-based ranks. For 40 samples, p50, p95 and p99 are ranks 20, 38 and 40. **The p99 here is the observed maximum** for a 40-session group. Every valid observation remains in the sample. No outlier trimming, interpolation or baseline subtraction is applied.

| Metric | Measurement boundary |
| --- | --- |
| `pingUs` | Rust status timer, from nonce creation after the status JSON has been read to receipt of the pong frame |
| `sessionUs` | Rust join timer, from preparation of login data before connecting to completion of the requested operation |
| `socketUs` | Peer connection callback through the peer socket close event, including shutdown |
| `launchToAcceptUs` | Node launch request to the peer connection callback, including process launch, client initialization and TCP setup |
| `wallUs` | Node execution request through the GNU time callback, including launch, wrapper, output and exit. The help control also includes help formatting |
| `listenUs` | Peer listener setup before launching the client |
| `acceptToInfoUs`, `acceptToPongUs` | Peer acceptance to the prepared status response and to the queued pong respectively |
| `acceptToHelloUs`, `fixtureHelloToWriteUs` | Acceptance to decoded login start, then peer validation and preparation of the success write |
| `successToAckUs` | Peer login success write to decoded login acknowledgement, where required |
| `configurationUs` | Peer receipt of login acknowledgement to decoded configuration acknowledgement, including server work |
| `acceptToJoinWriteUs` | Peer acceptance to preparation of the Play entry write. This ends before the client decodes the entry |
| `firstPairUs` | Peer write of the first encoded pair to receipt and decoding of both replies, including player-loaded where required |
| `laterPairsUs` | Same window for the 23 subsequent pairs per soak, pooled over 40 sessions. These 920 observations share connections |
| `fixtureWaitUs` | Sum of the peer's actual inter-pair waits, including timer overshoot. Requested wait is 23 × 15 ms per soak |
| `peakKiB` | GNU time `%M` for that native command on Linux, including library pages. It excludes the Node peer and is neither heap size nor memory growth |

These windows overlap. Adding or subtracting their percentile values does not yield a client-only processing time. The paced session includes fixture waits. Pair windows exclude the waits but retain client, kernel and peer decoding work. The command control estimates process overhead under a different workload. It cannot isolate the cost of a single fork or exec. Peak RSS describes these short process lifetimes. Shared machine load and scheduling may vary between runs.

The status and session timers are defined in [transport.rs](../../src/transport.rs) and [session.rs](../../src/session.rs). See the Linux references for [GNU time](https://man7.org/linux/man-pages/man1/time.1.html) and [resource units](https://man7.org/linux/man-pages/man2/getrusage.2.html).

## Compare two releases

Use two trusted binaries from the same toolchain. Record their SHA-256 values independently. Repeat the traced rehearsal for each, then run eight full untraced reports in the order A B B A B A A B. Keep the same tool versions, inputs, CPU selection and environment. With the variables from above, use the following Bash commands in a fresh directory containing `baseline` and `candidate`. Set `BASELINE_SHA256` and `CANDIDATE_SHA256` before starting.

```bash
set -euo pipefail
unset NODE_OPTIONS DEBUG
export UV_THREADPOOL_SIZE=1
printf '%s  %s\n' "$BASELINE_SHA256" "$out/baseline" "$CANDIDATE_SHA256" "$out/candidate" > "$out/sources.sha256"
sha256sum "$p"/*.cjs "$h"/stress/{link,flow}.cjs "$h/audit.cjs" "$schemas"/778.json >> "$out/sources.sha256"
sha256sum -c --quiet "$out/sources.sha256"
for build in baseline candidate; do
  f="$out/$build"
  taskset -c 2,3 timeout 165s strace -f -qq -e trace=socket,bind,listen,connect -o "$f.network.log" node "$p/run.cjs" --smoke --client "$f" --schemas "$schemas" --report "$f.smoke.json"
  node "$h/audit.cjs" "$f.smoke.json" "$f.network.log" | tee "$f.audit.json"
  PERF_REPORT="$f.smoke.json" node --test "$p/performance.test.cjs" > "$f.test.log"
done
i=0
for build in baseline candidate candidate baseline candidate baseline baseline candidate; do
  i=$((i+1))
  f="$out/$i-$build"
  echo "Round $i $build"
  taskset -c 2,3 timeout 165s node "$p/run.cjs" --client "$out/$build" --schemas "$schemas" --report "$f.json"
  node "$p/review.cjs" "$f.json" > "$f.tsv"
  PERF_REPORT="$f.json" node --test "$p/performance.test.cjs" > "$f.test.log"
  sha256sum -c --quiet "$out/sources.sha256"
  sha256sum "$f.json" "$f.tsv"
done
PERF_FULL_REPORT="$out/1-baseline.json" node --test "$p/compare.test.cjs"
node "$p/compare.cjs" "$BASELINE_SHA256" "$CANDIDATE_SHA256" "$out"/[1-8]-*.json > "$out/comparison.json"
sha256sum "$out/comparison.json"
```

`compare.cjs` replays the receipts and summary in each report. It checks the order, non-overlapping run times, host description, peer codecs, package versions and timer. Keep machine load and scheduling variability in mind. Each build contributes 3,200 measured sessions and 160 no-network controls. The reviewer pools the raw samples for each protocol and operation before computing percentiles. It excludes all warmups. There are 160 values per group, with p99 at rank 159, and 3,680 later response pairs per soak group. The overall peak RSS distribution covers only the network sessions.

## Follow up a short-session tail

The four-operation plan interleaves each group with paced soaks. A separate follow-up runs fresh status, join and keepalive processes without a soak. It keeps the same codecs, four-second deadlines, wire checks, client clocks and GNU time. It alternates two builds at each operation, rotates protocol and operation order, and starts each cycle with two help controls. A reversed round flips the order of every pair.

Use the same verified setup, binaries and pins as above. The rehearsal traces 90 connections and stays out of both timing runs. Full runs each use 30 warm-up cycles and 1,500 measured cycles. That gives each build 22,500 measured network sessions plus 1,500 controls per round. For every protocol and operation, each build goes first in exactly 750 of the measured pairs.

```bash
set -euo pipefail
work="$out/cold"
mkdir "$work"
pins=(--baseline-sha256 "$BASELINE_SHA256" --candidate-sha256 "$CANDIDATE_SHA256")
builds=(--baseline "$out/baseline" --candidate "$out/candidate" --schemas "$schemas")
taskset -c 2,3 timeout 60s strace -f -qq -e trace=socket,bind,listen,connect -o "$work/smoke.network.log" node "$p/cold.cjs" "${pins[@]}" "${builds[@]}" --smoke --report "$work/smoke.json"
node "$h/audit.cjs" "$work/smoke.json" "$work/smoke.network.log" | tee "$work/audit.json"
node "$p/cold.cjs" "${pins[@]}" --review --report "$work/smoke.json" > "$work/smoke.summary.json"
sha256sum "$work"/*
COLD_SMOKE="$work/smoke.json" node --test "$p/cold.test.cjs"
sha256sum "$out/baseline" "$out/candidate" "$p"/*.cjs "$h"/stress/{link,flow}.cjs "$h"/audit.cjs "$schemas"/778.json > "$work/sources.sha256"
for run in forward reverse; do
  opts=()
  if test "$run" = reverse; then opts+=(--reverse); fi
  echo "Measuring $run"
  f="$work/$run.json"
  taskset -c 2,3 timeout 630s node "$p/cold.cjs" "${pins[@]}" "${builds[@]}" "${opts[@]}" --report "$f"
  taskset -c 2,3 node "$p/cold.cjs" "${pins[@]}" --review --report "$f" > "$work/$run.summary.json"
  sha256sum -c --quiet "$work/sources.sha256"
  sha256sum "$f" "$work/$run.summary.json"
done
```

Each review recomputes counts and nearest-rank distributions from all the measured rows after checking sequence, client and peer counters, build order and hashes. The p99 rank is 1,485 of 1,500. `above2ms` and `above8ms` count observations strictly above the threshold. The primary durations are `pingUs` for status and `sessionUs` for the two login modes. The keepalive group also reports the peer's `firstPairUs` window. Keep each run separate from the paced plan. Different scheduling and connection cadence can materially affect the tails on a shared host.

## Locate long sessions

Use the [peer timing reviewer](windows.cjs) after a cold run with the same pins and local peer dependencies. It replays the report through the full validator before reading times. It only reads private JSON and does not launch a client. These commands use the Bash variables from the cold study.

```bash
COLD_SMOKE="$work/smoke.json" node --test "$p/cold.test.cjs" "$p/windows.test.cjs"
for run in forward reverse; do
  file="$work/$run.json"
  sha256sum "$file"
  node "$p/windows.cjs" "$BASELINE_SHA256" "$CANDIDATE_SHA256" "$file" > "$work/$run.windows.json"
done
```

Match `reportSHA256` to the file just reviewed. Each full output has 20 groups, one per protocol, login mode and build, with 1,500 observations per group. Smoke inputs retain their smoke label and only two measured observations per group. Each output excludes warmups, status and startup controls.

| Field in `intervalsUs` | Timed by the peer |
| --- | --- |
| `beforeEntry` | Accept through preparation of the Play entry packet |
| `hello` | Accept through reading login start |
| `prepareSuccess` | Login start through preparation of login success |
| `acknowledgement` | Success write through receipt of login acknowledgement, where required |
| `configuration` | Acknowledgement through receipt of the configuration reply, where required |
| `prepareEntry` | Remainder before entry write, including the success write on older protocols |
| `firstPair` | First control write through receipt of both replies in keepalive mode |

The middle five rows partition `beforeEntry`. Negative remainders fail review. Each interval includes its distribution and `over1msInSessionsOver2ms`, the number of times it exceeded 1,000 µs during a client session longer than 2,000 µs. The same session can appear in multiple counts. The peer and Rust timers cover different endpoints, so subtracting one from the other cannot isolate client processing.

For a larger sample of one protocol through its first keepalive, use the [focused 10,000-session comparison](ECHO.md). Its back-to-back schedule excludes status, standalone joins and startup controls.
