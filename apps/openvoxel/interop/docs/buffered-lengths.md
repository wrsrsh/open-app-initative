# Buffered short frames · 15 December 2026

[7f2dada](https://github.com/wrsrsh/open-app-initative/commit/7f2dadac936a4524f34123bf202b783f76f1a5da) used **5.81–5.90% less scheduled client CPU** on plain frames with 17-byte bodies than [0ed7493](https://github.com/wrsrsh/open-app-initative/commit/0ed74938e7a608e1b863e6361fa9993ea6551c3e). The gain held across four balanced runs. Compressed 64 KiB and 2 KiB data showed no clear additional gain. Short-session p99 varied between schedules. All tests used isolated loopback fixtures.

## Which binary ran

| Label | Linux x86-64 build | Bytes | SHA-256 |
| --- | --- | ---: | --- |
| A | 0ed7493 · direct bounded inflate | 760,952 | `afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d` |
| B | 7f2dada · single advance for short frames | 761,160 | `c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7` |

The original digest matched at intake. The new build is 208 bytes larger after the buffered reader change. A clean offline kit build reproduced B exactly. Both binaries use Rust 1.100.1 with thin LTO and require only `libgcc_s.so.1` and `libc.so.6` as shared libraries. Every A → B comparison here uses these two digests. The [previous comparison](decoder-study.md) used kit 2 as its baseline. The [kit comparison](../harness/bench-kit/README.md#field-kits-2-and-3-on-15-december-2026) also changes the peer, and the streaming card in the [offline report](results.html) uses a much older client from before output buffering.

## Behavior and parity

When the existing read buffer contains a complete frame with a one-byte length from 1 to 127, the reader borrows its body and advances over both the length and body when the view expires. Zero, wider prefixes and partial frames follow the original reader. Both paths use the same packet parsing, size checks, compression threshold, bounded inflate and checksum validation. No extra reads, new dependencies or unsafe code were added.

- All 159 Rust tests passed across four crates in both debug and release builds, with no failures or skips. Formatting and Clippy passed. The local peer verified 26 events, eight position replies and eight echoes across three sessions.
- Tests cover all 16,256 combinations of positive one-byte lengths and nonnegative one-byte packet IDs. The private differential replay matched 149,760 reads from 2,496 synthetic inputs. The final replay used the exact reader modules from the two Git revisions. An overlapping replay with prefetched and empty buffers compared 249,600 reads, including 38,990 accepts, 210,610 refusals and 105,656,320 decoded bytes. It checked packet IDs, body bytes, counters, errors and the exact unread remainder.
- The unchanged writer matched 2,364 frames byte for byte across 34,899,212 wire bytes and agreed on 214 refusals. The corruption checks matched 10,324 truncations and 6,912 mutations, of which 3,397 remained valid and 3,515 failed. A further 50,688 round trips passed.

## Protocol receipts

The [offline report](results.html) retains **1,255/1,255** cases and the same 104 names. All release rows match A. Of those names, 84 reached Play entry on 53 wire IDs, seven reached early offline login and 13 stopped at first reply. The matrix rows below sum to that total. The other studies overlap. All expected outcomes matched, including deliberate refusals and interruptions.

| Set | Cases passed | Connections | Peer checks |
| --- | ---: | ---: | --- |
| Matrix · primary codecs | 144 | 144 | 48 mapped IDs |
| Matrix · supplemental layouts | 18 | 18 | Separate schema fixtures |
| Matrix · stress | 359 | 359 | Complete and interrupted exchanges |
| Matrix · aliases | 294 | 427 | 84 names selected explicitly and automatically |
| Matrix · early | 138 | 138 | IPv4 and IPv6 |
| Matrix · greetings | 284 | 262 | 22 pre-connect refusals |
| Matrix · Go | 18 | 18 | 776–778 on both address families |
| Separate · protocol 39 | 162 | 162 | 81 per address family |
| Separate · Quarry | 48 | 288 | 24 IDs, 144 pongs, 96 joins including 48 reconnects, 48 full-server refusals |
| Separate · Node library | 147 | 196 | 49 codec labels on 48 IDs, 98 Play entries, 147 exact echoes |
| Separate · default timers | 6 | 8 | Four Play entries, six exact echoes, gaps of 4.000846–4.005990 s |
| Separate · native telemetry | 86 | 86 | 56 clean completions and 30 planned interruptions |

For 1.3.1, 1.3.2 and numeric 39, the peer received EOF without further bytes after all 18 challenges and six disconnects. Each complete reply reported `response_sent`, `login` and `play` as false. All 126 incomplete prefixes and 12 slow replies produced the expected errors. Observed closes for the slow cases took 1,809–1,852 ms against a 1,800 ms client deadline. The focused suite adds no login coverage.

Quarry confirmed 144 positions and 144 echoes, across 96 joins, 88 with compression. Its focus subset passed 6/6 on 4, 108 and 485. Node confirmed 98 positions, 24 configurations, 96 compression negotiations and 54 compressed sessions carrying 294 deflated frames. Its smoke and advertised subsets passed 18/18 and 90/90. Its codec for 108 is a prerelease. The socket audits matched the reports. All three auditors for greetings, Quarry and Node rejected A and kit 2 as pins for B's reports.

The [native column tracker](../native-addon/COLUMNS.md) processed 17,230 events across 53 IDs. It emitted 288 deltas with 2,575 additions and 2,575 removals. The monitor harness independently enumerated the expected column sets. An interrupted stream could not produce a success summary. This consumer does not load terrain or run JVM archives.

## CPU, memory and echo latency

The shared Xeon Platinum 8488C Linux VM used Python 3.14.4, zlib 1.3.1 and Node 26.13.1. The [decoder benchmark](../harness/transport-bench/README.md#compare-decoders) verified 48 traced connections separately. Four untraced runs passed 6,144 pairs and 12,288 client receipts. Peer CPUs were 4, 5, 5 and 4. The other CPU ran both builds in balanced order. Each cell gives the median paired CPU reduction in percent and a 95% bootstrap interval from 5,000 resamples with seed 303. Positive values favor B.

| Traffic | Run 1 | Run 2 | Run 3 | Run 4 |
| --- | ---: | ---: | ---: | ---: |
| Plain 17 B | +5.81 [+5.68, +5.94] | +5.87 [+5.76, +6.03] | +5.84 [+5.70, +6.02] | +5.90 [+5.69, +6.13] |
| Plain 4 KiB | +0.18 [-0.66, +0.83] | -0.75 [-1.77, +0.43] | -0.56 [-1.36, +0.82] | -1.00 [-2.13, -0.24] |
| Repeated 2 KiB | +0.07 [-0.20, +0.42] | +0.17 [-0.07, +0.40] | +0.14 [-0.12, +0.43] | +0.05 [-0.29, +0.51] |
| Irregular 2 KiB | +0.12 [-0.09, +0.27] | +0.17 [-0.03, +0.40] | +0.14 [-0.10, +0.38] | +0.10 [-0.13, +0.23] |
| Repeated 64 KiB | +0.01 [-0.20, +0.26] | +0.14 [-0.08, +0.49] | +0.02 [-0.18, +0.26] | +0.17 [-0.17, +0.36] |
| Irregular 64 KiB | +0.04 [-0.09, +0.20] | +0.02 [-0.14, +0.17] | -0.05 [-0.17, +0.10] | +0.09 [-0.05, +0.22] |

B used less CPU in 996 of 1,024 pairs on plain 17-byte bodies. The 4 KiB plain result in run 4 favored A. A new four-run study of just that workload gave −0.27%, +0.23%, +0.65% and −0.65%. All four intervals included zero. Over the 1,024 new pairs the median was −0.02% [−0.54%, +0.59%]. B used less CPU in 511 pairs. This was inconclusive.

The next table pools untrimmed observations across the original four assignments. Each build contributed 1,024 processes and 32,768 echo probes per workload. CPU uses the median scheduled runtime divided by timed frames. Burst time is the wall time of that interval. The peer measured individual echoes after the burst. Memory was sampled while the client was still connected.

| Traffic | CPU ns/frame | Burst ms | Median resident KiB | Median anonymous KiB | Echo p50 µs | Echo p95 µs | Echo p99 µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Plain 17 B | 41.79 → 39.37 | 33.02 → 31.10 | 2676 → 2680 | 168 → 168 | 22.91 → 22.82 | 277.82 → 243.65 | 444.61 → 435.67 |
| Plain 4 KiB | 667.17 → 669.36 | 37.17 → 37.34 | 2680 → 2684 | 172 → 172 | 24.83 → 24.77 | 339.60 → 332.30 | 469.88 → 469.79 |
| Repeated 2 KiB | 2889.00 → 2887.18 | 47.53 → 47.50 | 2752 → 2752 | 180 → 180 | 26.39 → 26.41 | 308.62 → 308.80 | 463.68 → 460.81 |
| Irregular 2 KiB | 8287.04 → 8280.37 | 51.14 → 51.09 | 2752 → 2752 | 180 → 180 | 33.05 → 33.13 | 375.58 → 378.44 | 493.45 → 502.79 |
| Repeated 64 KiB | 9830.54 → 9821.17 | 7.65 → 7.65 | 2812 → 2812 | 240 → 240 | 33.05 → 33.03 | 52.07 → 51.79 | 79.34 → 80.41 |
| Irregular 64 KiB | 92027.19 → 92040.33 | 35.62 → 35.64 | 2836 → 2836 | 264 → 264 | 132.64 → 131.61 | 505.03 → 500.18 | 614.42 → 615.07 |

Median anonymous memory was unchanged. The two plain workloads used 4 KiB more median resident memory. Irregular 2 KiB echo p99 increased by 9.34 µs. A bulk throughput improvement does not imply lower single-message latency.

A separate [six-workload run](../harness/transport-bench/README.md) used peer CPUs 2, 3, 3 and 2 with builds alternating on 4 and 5. All 768 pairs passed. The pooled paired CPU reductions were +5.90% on time updates, +2.98% on mixed packets, +3.64% on short uncompressed frames with compression negotiated, +1.29% on wide frames, +0.01% on deflate and −0.04% on response-heavy traffic. The last three intervals included zero.

## Streamed output

Protocol 47 delivered position and keepalive pairs to [both output modes](../harness/performance/STREAM.md). Each comparison checked exact wire replies and identical output bytes after normalizing elapsed time. Each size had 24 runs of 32 measured pairs per mode. Eight runs used CPUs 2 and 3, eight used 4 and 5, and eight reversed the binary arguments and CPU sequence on 4 and 5.

A 1,024-round comparison on CPUs 4 and 5 initially favored A by 0.52% in stream CPU. Reversing the arguments favored B by 0.91%. The table shows the median of 24 within-run median paired percentage reductions. Brackets give 95% bootstrap intervals over runs. All intervals include zero.

| Rounds | Stream duration | Stream CPU | Final JSON duration | Final JSON CPU |
| ---: | ---: | ---: | ---: | ---: |
| 1,024 | +0.18 [−0.04, +0.48] | +0.09 [−0.23, +0.51] | +0.01 [−0.22, +0.15] | +0.51 [−0.34, +0.86] |
| 2,048 | +0.10 [−0.37, +0.51] | +0.18 [−0.64, +0.45] | +0.08 [−0.19, +0.15] | +0.32 [−0.07, +0.57] |

For comparison, B was faster in all 52 paired streams against the historical pre-buffering client `bf924fa3f6d3280d7f62c850134b7df3640cd6dec7a8a3346d2f063418aa099f`. The report's 26.6% and 27.4% changes compare marginal medians with that older baseline. They cannot be attributed to handling the frame length.

## Session timing

The [paced study](../harness/performance/README.md#compare-two-releases) used CPUs 2 and 3 and build order A B B A B A A B. Both 60-connection rehearsals passed their socket audits. All 6,400 measured sessions and 640 warmups passed. Each build contributed 3,200 network process peaks. The no-network control had 160 observations per build and median wall time of 3,522 → 3,606 µs.

| Peak RSS, KiB | p50 | p95 | p99 | Maximum |
| --- | ---: | ---: | ---: | ---: |
| A | 2700 | 3084 | 3088 | 3148 |
| B | 2700 | 3080 | 3088 | 3148 |

Durations are microseconds. Each join or first-echo cell has 160 sessions per build, so p99 is the second slowest observation. The 3,680 later pairs per build and protocol exclude the preceding 15 ms pacing wait. The offline report uses the first B run alone, including its 17,204 µs maximum join time.

| Protocol | Join p50 | Join p99 | Through first echo p50 | Through first echo p99 | Later pairs p50 | Later pairs p99 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 5 | 440 → 451 | 3486 → 1293 | 496 → 499 | 8013 → 1029 | 524 → 481 | 777 → 767 |
| 47 | 599 → 603 | 5275 → 1184 | 801 → 808 | 6729 → 2673 | 588 → 549 | 890 → 966 |
| 764 | 789 → 806 | 3952 → 10909 | 806 → 810 | 9644 → 10599 | 515 → 490 | 767 → 830 |
| 775 | 840 → 836 | 10084 → 1639 | 853 → 863 | 18465 → 10259 | 516 → 485 | 830 → 772 |
| 778 | 791 → 795 | 1518 → 17204 | 936 → 939 | 3831 → 17997 | 581 → 554 | 1392 → 895 |

On protocol 778, B took over 2 ms in six of 160 entry sessions. All six included over 1 ms between peer acceptance and entry write. Through the first echo, four of 160 exceeded 2 ms. All four had a pre-entry window over 1 ms, and three also had a first pair over 1 ms. Neither the small samples nor the overlapping timers identify a cause.

### Back-to-back sessions

The [short-session follow-up](../harness/performance/README.md#follow-up-a-short-session-tail) kept the same five protocols and omitted paced soaks. It rotated the protocols and modes, paired A and B adjacently, then reversed which build went first. Each run had 22,500 measured sessions per build. The two runs on CPUs 2 and 3 passed all 90,000 measured sessions. The rehearsal's 90 connections, 1,800 warmups and 6,000 measured startup controls are separate.

Each cell below uses the nearest rank in 1,500 sessions per build. Status uses the client's ping timer. Join and keepalive use the client's entire session through the named checkpoint. All values are microseconds.

| Protocol | Operation | Run 1 p50 | Run 1 p95 | Run 1 p99 | Run 2 p50 | Run 2 p95 | Run 2 p99 |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 5 | status | 53 → 53 | 72 → 71 | 110 → 119 | 53 → 53 | 73 → 74 | 136 → 143 |
| 5 | join | 335 → 336 | 452 → 448 | 639 → 553 | 333 → 334 | 454 → 453 | 599 → 629 |
| 5 | keepalive | 406 → 407 | 534 → 544 | 648 → 669 | 403 → 404 | 537 → 544 | 644 → 689 |
| 47 | status | 53 → 53 | 73 → 73 | 141 → 145 | 53 → 53 | 75 → 73 | 139 → 120 |
| 47 | join | 486 → 484 | 637 → 618 | 795 → 784 | 483 → 484 | 621 → 627 | 757 → 750 |
| 47 | keepalive | 717 → 713 | 901 → 900 | 1083 → 1086 | 715 → 715 | 918 → 911 | 1296 → 1208 |
| 764 | status | 53 → 53 | 72 → 73 | 130 → 136 | 53 → 53 | 72 → 73 | 128 → 133 |
| 764 | join | 626 → 626 | 792 → 802 | 1033 → 990 | 629 → 628 | 816 → 786 | 1242 → 940 |
| 764 | keepalive | 682 → 683 | 880 → 886 | 1126 → 1099 | 692 → 689 | 866 → 884 | 1049 → 1135 |
| 775 | status | 53 → 53 | 74 → 76 | 134 → 139 | 53 → 53 | 72 → 73 | 122 → 126 |
| 775 | join | 686 → 684 | 859 → 868 | 1031 → 1045 | 684 → 683 | 851 → 840 | 1055 → 1048 |
| 775 | keepalive | 739 → 740 | 956 → 938 | 1171 → 1129 | 740 → 741 | 931 → 928 | 1500 → 1358 |
| 778 | status | 53 → 54 | 72 → 73 | 137 → 152 | 53 → 53 | 71 → 72 | 154 → 132 |
| 778 | join | 634 → 636 | 801 → 792 | 1336 → 940 | 631 → 630 | 775 → 795 | 1063 → 1175 |
| 778 | keepalive | 822 → 828 | 1045 → 1052 | 1279 → 1340 | 819 → 821 | 1020 → 1027 | 1230 → 1246 |

These counts include every duration strictly above 8 ms. Each network count covers 7,500 measured sessions per build and mode. Help covers 1,500 no-network controls per build.

| Run | Status | Join | Through first echo | Help |
| --- | ---: | ---: | ---: | ---: |
| 1 | 0 → 0 | 3 → 1 | 5 → 2 | 1 → 1 |
| 2 | 1 → 2 | 4 → 1 | 3 → 4 | 1 → 1 |

The high paced p99 on 778 did not recur at the same scale. The session through the first echo still showed a higher p99 for B in both back-to-back runs. Over both runs, 14 of B's 3,000 such sessions exceeded 2 ms, compared with nine for A. Of those 14, eleven had over 1 ms before the entry write and two had a first position-and-echo window over 1 ms. Those counts may overlap.

The [window review](../harness/performance/README.md#locate-long-sessions) reproduced each count from the full receipts. To test sensitivity to CPU placement and run order, we repeated the 90,000 measured sessions with CPUs 4 and 5, running the reversed schedule first. Both completed without a failure. The table highlights the two protocols with large paced p99 values. “Before entry” and “First pair” count intervals over 1 ms within client sessions over 2 ms.

| Group | Order | p50 µs | p99 µs | Over 2 ms | Before entry | First pair | Pair p99 µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 764 join | reverse | 606 → 606 | 871 → 963 | 2 → 5 | 2 → 3 | — | — |
| 764 keepalive | reverse | 661 → 665 | 993 → 1043 | 6 → 5 | 4 → 2 | 0 → 0 | 273 → 282 |
| 778 join | reverse | 608 → 607 | 944 → 853 | 8 → 3 | 4 → 3 | — | — |
| 778 keepalive | reverse | 797 → 795 | 1182 → 1314 | 7 → 9 | 5 → 7 | 2 → 2 | 542 → 495 |
| 764 join | forward | 608 → 607 | 934 → 954 | 8 → 10 | 8 → 7 | — | — |
| 764 keepalive | forward | 667 → 667 | 1039 → 963 | 2 → 4 | 0 → 2 | 1 → 0 | 283 → 270 |
| 778 join | forward | 608 → 607 | 953 → 941 | 9 → 9 | 8 → 8 | — | — |
| 778 keepalive | forward | 796 → 793 | 1229 → 1301 | 5 → 12 | 4 → 9 | 0 → 1 | 490 → 510 |

For 778 through the first echo, B took over 2 ms in 21 of 3,000 sessions on CPUs 4 and 5. Of those 21, 16 included over 1 ms before the entry write. Three included a first pair over 1 ms. Across the four cold runs, session p99 rose 61, 16, 132 and 72 µs respectively. These observations include process scheduling and peer work. Each p99 used the 16th slowest of 1,500 durations.

### Focused protocol 778 follow-up

The [first-echo comparison](../harness/performance/ECHO.md) isolated 778. The two builds ran in adjacent pairs with both orders represented in every four launches. Each run contributed 10,000 measured sessions per build, with 200 separate warmups in total per run. The independent rehearsal verified 12 connections on each of five protocol IDs. No other protocol or no-network control ran between 778 pairs in this follow-up.

| Run | CPUs | Session p50 | p95 | p99 | p99 change [95%] | First pair p99 | Over 2 ms |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 2, 3 | 775 → 774 | 949 → 952 | 1374 → 1358 | -16 [-162, +104] | 524 → 529 | 64 → 58 |
| 2 | 4, 5 | 728 → 729 | 889 → 894 | 1197 → 1184 | -13 [-134, +117] | 478 → 474 | 63 → 56 |
| 3 | 4, 5 | 738 → 738 | 894 → 897 | 1130 → 1150 | +20 [-49, +107] | 487 → 498 | 50 → 55 |
| 4 | 2, 3 | 752 → 753 | 917 → 920 | 1299 → 1235 | -64 [-201, +82] | 510 → 517 | 62 → 58 |

Here the change is B minus A in microseconds, so positive values mean **longer** p99. The 95% intervals use 5,000 matched resamples of contiguous 100-pair blocks. Resampling the preceding cold trials in 30-pair blocks also produced intervals spanning zero in all four runs. The order, sample size, CPU placement and shared host limit generalization.

All 80,000 measured sessions passed, with no unexpected failures. The larger comparison did not reproduce a consistent p99 increase. Session p99 changed by −16, −13, +20 and −64 µs. All four intervals included zero. Across 40,000 observations per build, A recorded 239 sessions over 2 ms and B recorded 227. The medians differed by at most 1 µs within each run. Treat the tail as inconclusive. The timing windows do not isolate decoder latency.

## Reproduce and verify

Use Bash from `apps/openvoxel/interop` on the private Linux host. Preserve the existing runs. The scripts beside those runs record the commands and affinity selections, including the peer, process and socket checks. They refer to their original output paths. Use fresh directories for new measurements.

```bash
set -euo pipefail
umask 077
ck="$(cd ../../../checkpoints && pwd)"
lab="$ck/interop-session-20261215"
runs="$lab/frame-study/next-evidence"
BASELINE="$lab/frame-study/bin/control"
CANDIDATE="$runs/voxel-link"
BASELINE_SHA256=afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d
CANDIDATE_SHA256=c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7
cargo build --release --locked --offline --bin voxel-link
printf '%s  %s\n' "$BASELINE_SHA256" "$BASELINE" "$CANDIDATE_SHA256" "$CANDIDATE" | sha256sum -c -
cmp target/release/voxel-link "$CANDIDATE"
cmp "$ck/interop-kit-03/voxel-link-linux-x86_64/bin/voxel-link" "$CANDIDATE"
(cd "$lab/frame-study/current-parity" && sha256sum --quiet -c SHA256SUMS)
d=harness/transport-bench
pins=(--baseline-sha256 "$BASELINE_SHA256" --candidate-sha256 "$CANDIDATE_SHA256")
python3 -B "$d/tables.py" "${pins[@]}" "$lab/next-confirm"/?-peer-?.json | cmp - "$lab/next-confirm/reviewed-tables.md"
unset NODE_OPTIONS DEBUG
export NODE_PATH="$ck/interop-peer-npm/node_modules" UV_THREADPOOL_SIZE=1
p=harness/performance
node "$p/compare.cjs" "$BASELINE_SHA256" "$CANDIDATE_SHA256" "$lab/next-sessions"/[1-8]-*.json | cmp - "$lab/next-session-review/summary.json"
for group in next-cold next-cold-cross; do
  for name in forward reverse; do
    f="$lab/$group/$name.json"
    node "$p/cold.cjs" "${pins[@]}" --review --report "$f" | cmp - "$lab/$group/$name.summary.json"
    node "$p/windows.cjs" "$BASELINE_SHA256" "$CANDIDATE_SHA256" "$f" | cmp - "$lab/windows-final/$group/$name.json"
  done
done
```

The study excluded two exploratory builds. One consumed the prefix separately and showed a smaller short-frame improvement. Another changed event serialization but increased CPU on compressed data in its pilot. Neither is in B. All reported comparisons use fresh runs after selecting the reader.

The [server replay](loopback-validation.md#repeat-with-the-private-lab-inputs) accepts the B digest above. Use `export EXPECTED_SHA256="$CANDIDATE_SHA256" cpus=4,5` before the commands. The [page reducer](../harness/report/README.md#reproduce-the-current-page) checks all 16 inputs. The [monitor replay](../harness/monitor/README.md) needs the B digest and the [matching extension](../native-addon/COLUMNS.md#verification).

For a new CPU series, continue with the variables above. The separate 4 KiB check used the same `wide` fixture and 256 pairs per assignment. The standard six-workload comparison also used [replay.py](../harness/transport-bench/replay.py) with 32 pairs per assignment.

```bash
out=$(mktemp -d "$ck/lengths.XXXXXXXX")
builds=(--baseline "$BASELINE" --candidate "$CANDIDATE")
i=0
for peer in 4 5 5 4; do
  i=$((i+1))
  f="$out/$i-peer-$peer.json"
  taskset -c 4,5 timeout 600s python3 -B "$d/decoder.py" "${builds[@]}" "${pins[@]}" --peer-cpu "$peer" --pairs 256 --report "$f"
  taskset -c 4,5 python3 -B "$d/decoder.py" --review "${pins[@]}" --report "$f"
done
python3 -B "$d/tables.py" "${pins[@]}" "$out"/?-peer-?.json
```

| Evidence in the private session directory | Exact Bash record |
| --- | --- |
| Locked build, release tests and parity | `next-build.sh`, `next-release.sh`, `next-parity.sh`, `current-parity.sh` |
| Matrix, greetings and independent servers | `next-live-verified.sh`, `next-early.sh`, `next-loopback.sh`, `next-subsets.sh`, `current-loopback.sh` |
| Native telemetry, aggregate and offline browser | `next-monitor.sh`, `next-reduction.sh`, `new-page.sh` |
| Decoder, separate plain recheck and six workloads | `next-confirm.sh`, `next-wide.sh`, `next-transport.sh` |
| Streaming, CPU crossover and reversed arguments | `next-stream-verified.sh`, `next-stream-cross.sh`, `next-stream-reverse.sh` |
| Paced and back-to-back sessions | `next-sessions.sh`, `next-cold.sh`, `next-cold-cross.sh` |
| Independent percentile and window checks | `next-stats-checked.sh`, `window-replay-final.sh` |
| Focused first echo | `next-echo-smoke.sh`, `next-echo.sh`, `next-echo-tests.sh`, `echo-independent.py` |
| Offline kit | `kit3-first.sh`, `kit3-repro.sh`, `kit3-check.sh`, `kit3-bench.sh` |

The table identifies the saved reports for build B by SHA-256. A fresh run can change ports, durations and report bytes.

| Report | SHA-256 |
| --- | --- |
| Matrix and focused aggregate | `9720300c919c434a09010648aa50928b1b37204e69ed9eda89dee79fff1eed54` |
| Protocol 39 | `ee7b514115d1ec273bcaf51b1ff703c1381cf931e47bef8b579169aa8cf9c02f` |
| Greeting baseline | `842ec93c18ee38a5e2b9b9c0a85715c5a3f3297b69da24a284d0e943bb4ce3af` |
| Quarry | `38c36c350b7f69908d35d3c3e3b49d9ad25a5830665fe9de381c2a4278dff573` |
| Node | `fd36b4461522e1d6b780a65434b9e6ad11e7388bab5725bd1b30d6513fd32244` |
| Node default timers | `fa10aabff46f1d1498564aa995fc4e162c52d4c83d59a28a11a7933275e07bc0` |
| Native tracker | `0e526068666e7083676b2e0e826e3fb154c8d30d7fac6578652badca00079868` |

No account, authentication response, public or retail server, loaded world, player input, rendering or unmodified JVM archive was exercised. See the [capability matrix](../mod-report/capabilities.md) for what the artifact checks actually established.
