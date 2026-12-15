# Measure loopback transport CPU

Compare two trusted `voxel-link` executables on an isolated Linux machine with Python 3.11+, `/proc` scheduler accounting and three available CPUs. This offline check needs no Python packages, accounts, third-party server or game data. It uses a fixed dummy name, protocol 47 and ephemeral IPv4 listeners on `127.0.0.1`. There is one child and one listener at a time.

## Run

From the repository root, set `BASELINE` to the trusted baseline executable. To build the candidate, use the same Rust toolchain, release profile and locked offline crates as the baseline. Keep artifacts and reports private. The example uses available CPU IDs 5, 6 and 7. Select three valid IDs for your system.

```sh
set -eu
umask 077
app=apps/openvoxel/interop
work=$(mktemp -d "$PWD/checkpoints/transport.XXXXXXXX")
export CARGO_TARGET_DIR="$work/target"
python3 -B -m unittest discover -s "$app/harness/transport-bench"
taskset -c 5-7 cargo build -j 3 --release --frozen --offline \
  --manifest-path "$app/Cargo.toml" --bin voxel-link
candidate="$CARGO_TARGET_DIR/release/voxel-link"
sha256sum "$BASELINE" "$candidate"
```

The default baseline SHA-256 is `a3a4135dfab7c55c34ae00b89dfe1ccad585ccb6739e3e2ce9b2114d7f074671`. For another approved baseline pass `--baseline-sha256 HEX`. Set `CANDIDATE_SHA256` to the independently approved candidate digest. A binary hash identifies a build and provides no sandbox. Use stable, trusted files throughout the run.

```sh
taskset -c 5-7 timeout 180s python3 "$app/harness/transport-bench/replay.py" \
  --baseline "$BASELINE" --candidate "$candidate" \
  --candidate-sha256 "$CANDIDATE_SHA256" --pairs 24 \
  --report "$work/comparison.json"
```

The script verifies both hashes before opening any socket. Reports use exclusive creation with mode 0600. Only exit 0 with `ok: true` in the completed JSON counts as a valid comparison. Choose 4 to 32 pairs in steps of four. Four pairs provide a functional check. For a separate socket audit, add `strace -f -qq -e trace=socket,bind,listen,connect -o "$work/network.log"` immediately before `python3` and use a new report filename. Expect 12 ephemeral binds and 12 loopback connects per pair. Use untraced runs for timing.

## Workloads

Every session verifies handshake and profile bytes, Play settings and a position echo. One whole block plus a negative keepalive warms the client. The timed region repeats that same precomputed block and ends with a positive keepalive. Every reply must match exactly. The server then sends a disconnect and compares final frame counts, decoded bytes, position, echo count and the entire receipt except session duration. Benchmark blocks contain only synthetic clock updates, inert bytes and signed control messages.

| Case | Frames per block | Timed blocks | Input |
| --- | ---: | ---: | --- |
| `time` | 4096 | 192 | Plain 17-byte clock updates |
| `mixed` | 4096 | 152 | Clock updates and 201-byte bodies, with a signed echo every 257 frames |
| `wide` | 512 | 48 | Plain 4096-byte bodies |
| `wrapped` | 4096 | 128 | 64-byte bodies carrying the uncompressed marker |
| `deflate` | 512 | 32 | Deflated 2048-byte bodies |
| `responses` | 256 | 64 | Consecutive signed echo requests, every reply checked |

Body sizes include the packet ID. All except `time` and `wide` negotiate a 256-byte compression threshold. The final timed keepalive adds one frame per workload.

## Interpret the report

The first available CPU runs the Python peer. The other two alternate between pairs. Both builds run on the same CPU within a pair, with balanced execution order. Once the single-threaded client sleeps after each barrier reply, the harness reads field one of `/proc/PID/schedstat`. The difference measures scheduled client CPU nanoseconds, excluding connection setup, warmup, teardown, waiting and peer CPU. `elapsed_ns` separately measures wall time from the first timed send to the final echo. Seven-second session deadlines and shorter socket timeouts bound each exchange.

The report retains every pair, fixture hashes and verified counters. `median_cpu_reduction` is the median of `1 − candidate / baseline` across paired CPU durations. Positive values favor the candidate. `bootstrap_95` is a descriptive percentile interval from 5,000 paired resamples using seed 303. Treat intervals spanning zero as inconclusive and allow for shared-machine noise. These figures concern synthetic local packet handling. They cannot establish internet latency or rendering performance.

## Compare decoders

`decoder.py` keeps the protocol 47 exchange, CPU barriers and limits above. It needs two available CPUs and readable child `/proc/PID/smaps_rollup`. Both executable hashes are mandatory. Here A is the Linux kit built from `62c3d66` and B is the tested decoder from `0ed7493`. Point `BASELINE` and `CANDIDATE` at stable, independently trusted copies. Run in Bash from the client directory. Replace the pins only for a separately verified build.

```bash
set -euo pipefail
umask 077
lab=$(mktemp -d "$PWD/../../../checkpoints/decoder.XXXXXXXX")
EXPECTED_SHA256=afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d
d=harness/transport-bench
pins=(--baseline-sha256 8f684c8342a0951184ae8a6004ab166fddaf39cc91df696c8516476e281fbf68 --candidate-sha256 "$EXPECTED_SHA256")
builds=(--baseline "$BASELINE" --candidate "$CANDIDATE")
out="$lab/decoder"
mkdir "$out"
i=0
for peer in 4 5 5 4; do
  i=$((i+1))
  f="$out/$i-peer-$peer.json"
  taskset -c 4,5 timeout 600s python3 -B "$d/decoder.py" "${builds[@]}" "${pins[@]}" --peer-cpu "$peer" --pairs 256 --report "$f"
  taskset -c 4,5 python3 -B "$d/decoder.py" --review "${pins[@]}" --report "$f"
  sha256sum "$f"
done
```

The selected peer CPU stays fixed for one report. Both clients use the other CPU sequentially with order balanced every four pairs. Set `--pairs` to a multiple of four from 4 to 256. Rehearse once under the tracer described above with four pairs in a separate file. Expect 48 connects and 48 ephemeral listeners. Keep traced values out of the timing study.

| Case | Body bytes | Frames per block | Timed blocks | Data |
| --- | ---: | ---: | ---: | --- |
| `time` | 17 | 4096 | 192 | Plain clock |
| `wide` | 4096 | 512 | 48 | Plain repeated |
| `deflate` | 2048 | 512 | 32 | Compressed repeated |
| `deflate-mixed` | 2048 | 256 | 24 | Compressed irregular |
| `wide-zlib` | 65536 | 32 | 24 | Compressed repeated |
| `wide-mixed` | 65536 | 32 | 12 | Compressed irregular |

The four compressed cases use level 1 zlib and threshold 256. Irregular data interleaves seeded phrases, runs and variable suffixes. Compare the generated block hashes before comparing reports from different Python or zlib installations.

After the bulk timer stops, the peer sends each of the first 32 data frames with a distinct keepalive in a single write. It measures time until the exact reply, including Python, scheduling and loopback. The peer checks all receipt fields, byte counts and EOF. Each report contains nearest-rank p50, p95, p99 and maximum for the raw samples. A 256-pair report gives 8,192 echo samples per build per workload, clustered within 256 processes. These samples share the same connection within a process.

The final resident and anonymous KiB readings are live snapshots after the probes. For process peaks and cold session latency, use the [session harness](../performance/README.md). Review regenerates fixtures, checks build and source pins, counts, order and receipt counters, and recomputes statistics. Keep the original script revision and the private report checksum to detect later changes.

### Recreate the decoder tables

From the same Bash session, keep the order of the four reports. The new file contains paired CPU reductions and pooled measurements with one rounding step. Its rows can be compared directly with [the decoder study](../../docs/decoder-study.md).

```bash
set -o noclobber
python3 -B "$d/tables.py" "${pins[@]}" "$out"/{1-peer-4,2-peer-5,3-peer-5,4-peer-4}.json > "$out/tables.md"
```

The reviewer rejects duplicated sample sets, changes in the Python, zlib or kernel versions, unequal pair counts and an unbalanced CPU assignment. It checks every report against the build pins and reruns the single-report verifier. Each confidence interval stays with its own run. The second table combines all raw samples per build and workload before taking nearest ranks. Burst time spans the timed writes through the final echo. CPU time comes from the child scheduler counters. Dividing its p50 by the number of timed frames includes the final barrier.

## Replay the kit 3 and 4 codecs offline

Run from `apps/openvoxel/interop` in a Git checkout with objects for
`7f2dadac936a4524f34123bf202b783f76f1a5da` and
`f188a2c597f96919a53987155a616c1e96ed74c0` and the locked Cargo dependencies
already present. No private inputs are needed. The recorded environment
was Linux x86_64, Rust 1.100.1, Python 3.14.4 and zlib 1.3.1. The corpus
depends on the compressed bytes. The transcript includes Rust error text.
A different toolchain can therefore fail an exact replay.

```bash
set -euo pipefail
python3 -B -m unittest discover -s harness/transport-bench
rustfmt --edition 2024 --config skip_children=true --check harness/transport-bench/parity.rs
python3 -B harness/transport-bench/parity.py
```

[The runner](parity.py) generates 2,496 zlib streams from the same synthetic
payload functions used by the CPU study. These include uniform, irregular
and stored data between 64 bytes and 64 KiB before compression. It checks
the SHA-256 of the 1,060,536-byte corpus, each revision's manifest, lockfile
and `wire.rs` before compiling that revision. It disables Git lazy fetching
and uses separate temporary Cargo targets with `--release --locked --offline`.
The [driver](parity.rs) exercises the codec modules under the two recorded
profiles. The resulting programs are test drivers. Use the server and
[release sweep](../../docs/release-sweep.md) harnesses to check the packaged
client executables.

| Check per revision | Required result |
| --- | --- |
| 20 cases per zlib stream, each direct and via four buffered reads | 38,990 accepts, 210,610 errors and 105,656,320 decoded bytes |
| ID and payload widths across compression thresholds and frame limits | 2,364 identical frames, 34,899,212 wire bytes and 214 matching errors |
| Truncated and single-bit changes across four buffer widths | 10,324 prefixes rejected, 3,397 changed frames accepted and 3,515 rejected |
| Repeated frames across 32 KiB refills | 50,688 frames decoded with exact bodies, counters and no remainder |

The driver checks each buffered result against the direct read, including
any unread suffix split across two slices. A read record stores the direct
packet ID and payload or exact error kind and message, the unread suffix
and the decoded byte count. A write record stores the complete frame or the
error. For repeated frames the driver stores the encoded frame once per
series and checks every decoded result. The runner compares both binary
transcripts directly and then checks the recorded digest. A partial result,
a nonzero exit or two identically wrong transcripts fail the run.

The recorded transcript is 60,093,441 bytes with SHA-256
`8e8273e2ffc9b52af72fd6afa42fd059f2382bed5d0ba25bcc809f9337a621b8`.
Only a successful review emits the JSON summary. Temporary sources,
binaries and transcripts are removed on normal return and handled errors.
