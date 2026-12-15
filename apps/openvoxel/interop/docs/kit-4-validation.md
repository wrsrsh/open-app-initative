# Voxel Link on Linux · kit 4 verification

On 16 December 2026 (IST), the Rust client from [f188a2c](https://github.com/wrsrsh/open-app-initative/commit/f188a2c597f96919a53987155a616c1e96ed74c0) passed
**1,255 of 1,255 expected outcomes** on the local Linux x86_64 host `obl`.
These include planned errors and interrupted connections. All network
fixtures were isolated on numeric loopback addresses. The measurements say
nothing about public servers, authenticated accounts, playable worlds, input
or rendering.

| Selection | Names | Wire groups | Furthest confirmed exchange |
| --- | ---: | ---: | --- |
| 1.7.2 through 26.4 | 84 | 53 | Play entry, position reply and keepalive echo |
| 1.0.0 through 1.2.5 | 7 | 4 | Early offline login and an immediate signed echo |
| 1.3.1 through 1.6.4 | 13 | 9 | First challenge or disconnect only |

The [offline report](results.html) identifies the codecs exercised on each
modern wire ID and the exact kit command for each release. The 66 groups use
65 distinct numbers. In particular, a Play session for 1.8.8 provides no
Play evidence for 1.4.2 even though both use 47.

## Executables and source

The handoff's `afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d`
is the [original decoder](decoder-study.md) from `0ed7493`. At intake,
`main` was `8643e67`. It already contained the [buffered short-frame
reader](buffered-lengths.md) from `7f2dada`, and its build matched kit 3
exactly. The profile check and packet ID changes below produced new binaries.
Historical measurements stay with the executable that produced them.

| Linux build on Rust 1.100.1 | Bytes | Executable SHA-256 |
| --- | ---: | --- |
| `7f2dada` at intake | 761,160 | `c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7` |
| [a3b2cdb](https://github.com/wrsrsh/open-app-initative/commit/a3b2cdb41dc3ca9565337fcd4e0cf58990f7c9f6) profile validation | 761,408 | `90f0ade1cb470a762f3524668b3f3a4b3d9747742fa5360e89fa40100d35710e` |
| [f188a2c](https://github.com/wrsrsh/open-app-initative/commit/f188a2c597f96919a53987155a616c1e96ed74c0) packet IDs and release profile | 756,120 | `ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8` |

The final build matched a fresh Cargo target and both offline
[kit 4 builds](../kit/README.md#revision-4-verification). All eight Rust
programs matched the deployed files byte for byte. Kit packaging is at
[a0d701b](https://github.com/wrsrsh/open-app-initative/commit/a0d701bed925795828c3e3c8d0361529af0f6a92) and the per-selector archive verification is at [0c6937f](https://github.com/wrsrsh/open-app-initative/commit/0c6937f8ed3a46e145e8c5b2e3f3b4db502007f0).
A third offline build used a clean Git export of
[be181a3](https://github.com/wrsrsh/open-app-initative/commit/be181a3b0f433fbe5edb002bf4966f4e1ed9f185)
in a directory with a space in its name. The trace contained zero socket,
bind, listen or connect calls. The archive and all eight programs matched
byte for byte. The extracted kit passed the live demo, planner, selected
checks at 1.3.1, 1.4.2 and 1.8.8, and the full sweep.

The tarball is private. Its SHA-256 is
`04fcc1a1772eb4bfd8ce2f4b9a3874417d959b33dc186047c0a7d63e0e22ee09`.

### Use the installed kit on obl

```bash
set -euo pipefail
cd ~/Developer/open-app-initative/checkpoints/interop-kit-04
echo "04fcc1a1772eb4bfd8ce2f4b9a3874417d959b33dc186047c0a7d63e0e22ee09  voxel-link-linux-x86_64.tar.gz" | sha256sum -c -
cd voxel-link-linux-x86_64
./verify
./demo
./demo --plan
./demo --check 1.3.1
./demo --check 1.4.2
./demo --check 1.8.8
./demo --all
```

## Release evidence

The primary matrix comprises 144 protocol-peer checks, 18 supplementary
checks, 359 stress cases, 294 selector cases, 138 early exchanges, 18 Go
checks and 284 greeting cases. The selector plan verified 84 explicit and
84 automatic selections, one control and 125 negative cases. The Go peer
covered IDs 776–778. **The studies below overlap this matrix.**

| Separate study | Passed | What the other end saw |
| --- | ---: | --- |
| [Protocol 39](../harness/greeting/README.md#protocol-39-first-replies) | 162/162 | 81 connections per family. Every complete reply ended with EOF and no further client bytes. |
| [Both formats at 47](../harness/greeting/PROTOCOL47.md) | 154/154 | 86 connects including auto-detection. Another 72 checks stopped before TCP. |
| [Framed challenges at 47](../harness/greeting/PROTOCOL47.md#framed-authentication-at-the-compression-transition) | 292/292 | 252 incomplete inputs, 28 malformed frames and 12 complete authentication requests. Zero responses. |
| Automatic deadline at 47 | 8/8 | 16 TCP connections, four complete authentication refusals and four incomplete frames timed out. |
| [Rust CLI sweep](release-sweep.md) | 792/792 | 960 connections, 336 positions, 336 Play echoes, 14 early echoes and 208 authentication stops without a reply. |
| [Quarry](../harness/independent-server/README.md) | 48/48 | 24 IDs on both families, 288 connections, 144 status pongs, 96 accepted joins including 48 reconnects, 48 expected full-server refusals, 144 positions and 144 echoes. |
| [Node library](../harness/library-server/README.md) | 147/147 | 49 labels on 48 IDs, 196 connections, 98 Play entries, 24 configurations, 98 positions, 147 exact keepalives and 294 compressed frames. |
| Node default timers | 6/6 | Eight connections. Six exact keepalives with observed intervals of 4,000,172–4,004,545 µs. |
| [Paced sessions](../harness/endurance/README.md#match-a-report-to-the-sockets) | 11/11 | Seven concurrent sessions plus one EOF and one timeout each at 47 and 778. |
| [Native column tracker](../native-addon/COLUMNS.md) | 86/86 | 17,230 events on 53 IDs, including 30 planned errors. |

For **1.3.1, 1.3.2 and numeric 39**, the Python peer saw 18 complete
challenges and six disconnects in total. All 24 CLI results had
`response_sent`, `login` and `play` set to false. All 126 proper prefixes of
the short examples ended in `UnexpectedEof`. Twelve slow replies timed out
after 1,817–1,854 ms on a single 1,800 ms client deadline. The unchanged
284-case plan separately recorded 262 connects, 22 local refusals and no
unexpected failures.

The [47 comparison](https://github.com/wrsrsh/open-app-initative/commit/2d0331edaa699b329e5c6c6d34135593ff347d5b) checked
actual handshakes with each ephemeral port and compared them again with only
that port masked. On the intake binary two cases failed because automatic
selection tried status before rejecting a malformed profile. In a separate
64-case comparison with a deliberately silent peer and a 100 ms deadline,
the intake build made 32 connections. The new one made zero and rejected all
64 names locally. Median automatic rejection time changed from 111.541 to
2.731 ms under tracing. This measures a deliberately invalid invocation.
The [compression regression](https://github.com/wrsrsh/open-app-initative/commit/bec4b97d75d0e5914f4a82b95e186a9306b17ad4) is one Rust
integration test that launches 292 client processes. The
[shared deadline check](https://github.com/wrsrsh/open-app-initative/commit/57649191b7f1abf6c90c10ba2f7c82cabc57db4e)
adds eight automatic selections on 16 connections. Four timed out after the
peer delayed status and withheld a checksum byte. With immediate status
all four complete frames were refused. The peer saw no authentication
response in any of these cases. Two additional traced runs measured
601–603 ms between connects and 302–308 ms from the second connect to
process exit in the delayed cases, on one 900 ms budget.

The [Rust peer](https://github.com/wrsrsh/open-app-initative/commit/b4f749b8a3c6607adfe0700f8b79c399116632b8) repeated each name
individually in two clean kit extractions. Its aggregate receipt
(`acb70923e2926e58688016c85a5db3d52926cafcdc537d6bb79f6a870d05ff18`)
matched the standalone peer. Separate traces verified all 104 launcher
commands. Eighteen malformed or untrusted invocations opened no socket.
The reviewer rejected 140 altered reports, pins and traces. A valid control
passed and 16 deliberately faulty client behaviors failed as intended.

### Independent server coverage

Quarry and Node overlap on 22 modern IDs. Quarry adds 4 and 485. ID 108
used Quarry's 1.9.1 label and Node's 1.9.1-pre2 codec. Node resolves 1.7 to
1.7.10 and has two labels at 763. Neither library covered 776–778. The Go
checks for those numbers are already in the primary matrix. Quarry's
six-case focus, Node's 18-case smoke and its 90 advertised-codec cases also
passed, all as overlapping subsets.

The [page verifier](https://github.com/wrsrsh/open-app-initative/commit/7ba084cbae4a7a988ac102071c153e0ba226bbe1) reran the server
receipt and socket auditors with the client pin. It checked 29 input
digests. The aggregate SHA-256 is
`63a152701fda4e009505f4bb0ee8258eeeca357d1279cc376bbcdf470212ac2f`.
The [reproduction steps](../harness/report/README.md#reproduce-the-current-page)
matched the embedded bytes and passed seven offline Chromium widths from
320 to 1,440 pixels. The [provenance check](../harness/provenance/README.md)
caught two stale source hashes in the historical inventory. After reviewing
the two file changes, [062eaeb](https://github.com/wrsrsh/open-app-initative/commit/062eaeb5c3f3ccd5caff93e61d7ce11c3e9ce6fd) updated those hashes and added separate
kit 4 receipts. Both client recordings reproduced the same 104 names and
all 954 packet registrations, with 578 present and 376 absent.

## Concurrent sessions and native tools

The [socket audit](https://github.com/wrsrsh/open-app-initative/commit/a9ce0f0346b71cabc016bd32b9de7b0e2f4cea7f) matched each client
to its assigned listener in both the smoke and paced runs. Each had eleven
connections. Substituted reports, traces and pins failed all six negative
checks. The smoke plan verified 596 events, 287 position replies, 287 echoes
and 24 pongs.

During the paced run, IDs 4, 47, 340, 764, 769, 777 and 778 each completed
2,101 position and keepalive pairs in 215.106–215.680 seconds. The peer
counted **29,436 events, 14,707 position replies, 14,707 echoes and 1,052
pongs**. The other four processes stopped on the planned interruptions.
Sampled RSS peaks across the seven long sessions ranged from 2,740 to
3,124 KiB. Within each process the median in the last sample window equaled
the first. This finite run cannot exclude slower growth. The paced report
SHA-256 is `7041451450dee935edfa413ce25f7092b877c36fa45c690566f505be21c6556f`.

The [native observer test](../harness/monitor/README.md#check-native-column-tracking)
compared independent sets of candidate columns against the stream. The
monitor verified 8,518 positions and 8,518 echoes. All 288 deltas matched,
with 2,575 additions and 2,575 removals. This is an original Rust coordinate
tracker with no terrain, rendering or class loading.

We verified the three [published artifact hashes](../mod-report/published-artifacts.md)
and used the kit's inspector and planner on each archive and on all three
together. All eight processes finished without child processes or network
calls. The eight outputs matched the prior inspection byte for byte.
The combined plan had 37 scoped checks and six missing required providers.
**Unmodified Fabric Loader 0.16.14, Sodium 0.8.15 for Fabric 1.21.1 and
OptiFine 26.3 HD U K3 remain unsupported.** The [capability matrix](../mod-report/capabilities.md)
identifies the Java class loading, transformations and host interfaces the
archives expect. None of the archives was executed.

## Repeat the checks

The [source checks](handoff.md#start-here) ran with Cargo's lockfiles and
offline caches in all four crates. Both debug and release passed 168 tests
in 28 targets, with zero failures or skips in each profile. Formatting and
Clippy passed, including release Clippy with warnings denied. The Rust
`local_peer` example verified 26 events, eight position replies and eight
echoes across three sessions. The test fixtures passed 131 Python, 60 Node
and four Go tests with all private inputs enabled. The traced offline Go
build made no network calls and reproduced the tested peer exactly.

For a new private run on `obl`, export
`EXPECTED_SHA256=ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8`
and `cpus=2,3` before following the
[greeting and server steps](loopback-validation.md#repeat-with-the-private-lab-inputs).
Use the [47 steps](../harness/greeting/PROTOCOL47.md#run-and-audit)
and [Rust sweep](release-sweep.md) for their independent runs. Keep every
new run in a separate directory. The [report guide](../harness/report/README.md#reproduce-the-current-page)
explains how the historical and current inputs are kept apart.

To verify the existing private receipts in place, start with the same build
including all examples. The following Bash commands check the two server
suites, client and tool digests, greeting traces, the release sweep, monitor
replay, concurrent sessions and provenance. Each regenerated audit must
match its saved output byte for byte.

```bash
set -euo pipefail
cd ~/Developer/open-app-initative/apps/openvoxel/interop
ck=$(cd ../../../checkpoints && pwd)
lab="$ck/interop-end-to-end-20261215"
m="$lab/shipped"
export EXPECTED_SHA256=ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8
export NODE_PATH="$ck/interop-peer-npm/node_modules" UV_THREADPOOL_SIZE=1
unset NODE_OPTIONS DEBUG
echo "$EXPECTED_SHA256  $m/voxel-link" | sha256sum -c -
echo "63a152701fda4e009505f4bb0ee8258eeeca357d1279cc376bbcdf470212ac2f  $m/servers.json" | sha256sum -c -
sha256sum -c --quiet "$m/rust-check.sha256"
cmp target/release/voxel-link "$m/voxel-link"
for suite in protocol-39 baseline; do
  base="$m/greeting-$suite"
  python3 -B harness/greeting/audit.py --suite "$suite" --sha256 "$EXPECTED_SHA256" \
    "$base/report.json" "$base/network.log" | cmp - "$base/audit.json"
done
base="$m/greeting-protocol-47"
python3 -B harness/greeting/protocol47.py --sha256 "$EXPECTED_SHA256" \
  --report "$base/report.json" --trace "$base/network.log" | cmp - "$base/audit.json"
base="$m/sweep"
python3 -B kit/sweep.py --sha256 "$EXPECTED_SHA256" \
  --report "$base/report.json" --trace "$base/network.log" | cmp - "$base/audit.json"
cmp "$base/report.json" "$lab/kit-selectors-4/sweep.json"
for suite in focus all; do
  base="$m/quarry/$suite"
  python3 -I -S -B harness/independent-server/verify.py --client-sha256 "$EXPECTED_SHA256" \
    "$base.json" "$base.trace" | cmp - "$base.audit.json"
done
for suite in all defaults; do
  base="$m/node-verified/$suite"
  node harness/library-server/audit.cjs --client-sha256 "$EXPECTED_SHA256" \
    "$base.json" "$base.network.log" | cmp - "$base.audit.json"
done
for mode in smoke paced; do
  base="$m/endurance-sealed/$mode"
  node harness/endurance/audit.cjs "$base.json" "$base.trace" "$EXPECTED_SHA256" \
    | cmp - "$base.audit.json"
done
base="$m/columns-verified"
node harness/audit.cjs "$base/all.json" "$base/network.log" | cmp - "$base/audit.json"
for suite in peer stress supplement; do
  base="$m/live/$suite"
  node harness/audit.cjs "$base.json" "$base-sockets.log" | cmp - "$base.audit.json"
done
python3 -B harness/provenance/audit.py --checkpoints "$ck" --kit-4 "$m" --full \
  | cmp - "$lab/provenance/kit4-full.json"
echo "Verified kit 4 recordings and audits."
```

The private run directory is `checkpoints/interop-end-to-end-20261215`
(UTC date). The command files record the actual invocations. Many create
exclusive outputs, so read them before using any part in a fresh directory.

| Evidence | Command files relative to the private run |
| --- | --- |
| Builds, identity of all eight binaries, local demo and harness tests | `test-after-auto.sh`, `intake.sh`, `final-fixtures.sh` |
| Main peers, greetings and two published server implementations | `ship-47.sh`, `ship-servers.sh`, `shipped/loopback.sh`, `ship-subsets.sh` |
| CLI challenges, shared deadline and release sweep | `auth-deadline.sh`, `observe-deadline.sh`, `ship-sweep.sh` |
| Concurrent streams, column sets and artifacts | `ship-long-sealed.sh`, `ship-monitor.sh`, `ship-artifacts.sh` |
| Archive builds, independent extraction and selector checks | `kit4-build.sh`, `kit4-repro.sh`, `kit4-confirmed.sh`, `kit-releases.sh`, `remote-rebuild.sh` |
| Provenance and offline page | `provenance-confirm.sh`, `replay-page-delivery.sh` |

[Replay the codecs offline](../harness/transport-bench/README.md#replay-the-kit-3-and-4-codecs-offline)
to compare the exact errors and bytes from the two Git revisions.
The [replay tool](https://github.com/wrsrsh/open-app-initative/commit/1e8306ad2403dfa38e835320a04046e64f77aaae)
regenerated the private synthetic corpus without reading the recordings.
Its 60,093,441-byte output matched across both profiles. Earlier run
directories remain intact. The [packet and session study](packet-ids.md)
compares the three pinned executables, including CPU regressions,
resident memory and first-echo timing.
