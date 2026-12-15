# Packet IDs, compression and session timing

[Kit 4](kit-4-validation.md) trades a small increase in CPU time on two
compressed workloads for faster short controls and repeated 2 KiB frames.
On the shared Linux host `obl`, its 17-byte plain frames required
**1.89–2.06% less scheduled CPU** than kit 3. Repeated 2 KiB used
**1.95–2.35% less**. Irregular 2 KiB used **0.35–0.63% more** and repeated
64 KiB used **0.62–0.80% more**. Plain 4 KiB and irregular 64 KiB remain
inconclusive. These are ranges across four paired runs per workload.
There is no single overall percentage without a representative traffic mix.

## Executables

Measurements below compare A → B except for the explicitly marked C → B
study and the historical output buffering comparison. All paths used
isolated numeric loopback. No new host or server distribution was needed.

| Key | Revision | Linux x86_64 executable SHA-256 |
| --- | --- | --- |
| A · kit 3 | [7f2dada](https://github.com/wrsrsh/open-app-initative/commit/7f2dadac936a4524f34123bf202b783f76f1a5da) | `c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7` |
| B · kit 4 | [f188a2c](https://github.com/wrsrsh/open-app-initative/commit/f188a2c597f96919a53987155a616c1e96ed74c0) | `ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8` |
| C · kit 2 | `62c3d66` | `8f684c8342a0951184ae8a6004ab166fddaf39cc91df696c8516476e281fbf68` |

We built the measured client on `x86_64-unknown-linux-gnu` with Rust
and Cargo 1.100.1, LLVM 23.1.5, thin LTO and one codegen unit by default.
The release profile strips debug information. The ELF dynamic entries
for B list only `libgcc_s.so.1` and `libc.so.6`. The client has no JVM
dependency. The Python and Node runtimes belong to the test peers.

We first measured the profile validation change in `a3b2cdb`
(`90f0ade1cb470a762f3524668b3f3a4b3d9747742fa5360e89fa40100d35710e`) against A
on CPUs 6 and 7. Its four runs used 3.09–3.35% more scheduled CPU on
repeated 2 KiB traffic and 0.60–0.99% more on irregular 2 KiB traffic.
The new name check runs before automatic detection, outside the timed
burst. We did not infer a direct cost for that check from a binary comparison.

The subsequent trials varied the placement of uncommon errors, packet ID
reading and the [Cargo release profile for a single dependency](https://doc.rust-lang.org/cargo/reference/profiles.html#overrides).
B reads the first packet ID byte directly when it is 0–127. Wider and
incomplete IDs go through the existing signed VarInt reader. The change
comes after the length, compression, bounded expansion, checksum and
terminator checks. B also marks three error helpers cold and sets
`opt-level = 2` and `codegen-units = 4` for `miniz_oxide`. Dependencies
and the lockfile are unchanged. B is 5,040 bytes smaller than A.
We retained the improvement on short control traffic with the tradeoffs
above. These comparisons measure the combined changes.

The prototype used for the A → B burst measurements was identical to B
byte for byte. An intermediate checkout omitted two cold hints. It produced
a different digest and is excluded. We compared the source, restored the two
attributes and reproduced B in a clean target and both kit builds. The
original [decoder](decoder-study.md) and [buffered lengths](buffered-lengths.md)
measurements retain their own pins.

## Byte and error parity

[The new tests](../tests/codec.rs) compared every two-byte body in both
plain and zero-marker frames to the general field reader. All 131,072
outcomes matched, including 98,304 accepted values. Another 405 round
trips crossed the one-byte ID boundary in three compression modes.

The original private replay agreed on 149,760 reads from 2,496 synthetic
inputs. An overlapping replay with prefetched buffers agreed on 249,600
reads. Use the [offline reproducer](../harness/transport-bench/README.md#replay-the-kit-3-and-4-codecs-offline)
to check the larger plan directly from the two revisions.

```bash
python3 -B harness/transport-bench/parity.py
```

Each profile accepted 38,990 reads and rejected 210,610. Both decoded
105,656,320 bytes. Packet IDs, bodies, errors, counters and unread suffixes
agreed. The writers emitted the same 2,364 frames (34,899,212 bytes) and
the same 214 refusals. All 10,324 prefixes were rejected. The 6,912
one-bit changes gave 3,397 accepts and 3,515 errors. All 50,688 consecutive
frames survived refills. Both transcripts matched the pinned SHA-256
`8e8273e2ffc9b52af72fd6afa42fd059f2382bed5d0ba25bcc809f9337a621b8`.
These are source-level checks. The [wire receipts](kit-4-validation.md#release-evidence)
cover the actual CLI, including incomplete compressed authentication frames.

## Scheduled CPU and burst measurements

The [transport peer](../harness/transport-bench/README.md#compare-decoders)
uses protocol 47, a warmup block and a verified barrier at each end of the
timed region. We ran 256 pairs per workload in each of four runs, six
workloads, **6,144 pairs per comparison**. Peer CPU order was 0, 1, 1, 0.
Both builds used the other logical CPU in each pair, with execution order
balanced within groups of four pairs. Each comparison also had a separate
traced rehearsal with 48 listeners and 48 connects. No traced samples
contributed to timing.

The first table for each comparison gives the median of paired CPU
reductions in percent, computed as `100 × (1 − B / baseline)`.
**Positive means B used less CPU.** Brackets give descriptive 95%
percentile intervals from 5,000 paired bootstrap samples per run, seed 303.
A run crossing zero or a change of direction across runs precludes a
consistent gain. CPU comes from the client scheduler counter. Elapsed burst
time also includes waiting and peer activity.

The second table pools raw samples across the four runs before taking
nearest ranks. Each cell uses 1,024 processes per build and workload.
After each burst there were 32 individually verified echo probes per
process, or 32,768 samples per cell. Echoes on one connection are
correlated. The memory values are post-probe snapshots from
`smaps_rollup`. No outliers were discarded.

### A → B · current change

| Traffic | Run 1 | Run 2 | Run 3 | Run 4 |
| --- | ---: | ---: | ---: | ---: |
| Plain 17 B | +1.99 [+1.79, +2.19] | +2.00 [+1.86, +2.20] | +2.06 [+1.85, +2.25] | +1.89 [+1.75, +2.11] |
| Plain 4 KiB | +1.11 [+0.24, +2.25] | +0.71 [-0.51, +1.33] | +0.33 [-0.39, +1.30] | -0.45 [-1.41, +1.13] |
| Repeated 2 KiB | +2.08 [+1.79, +2.39] | +2.35 [+2.11, +2.69] | +1.95 [+1.79, +2.19] | +2.19 [+1.96, +2.43] |
| Irregular 2 KiB | -0.46 [-0.74, -0.24] | -0.35 [-0.49, -0.18] | -0.47 [-0.67, -0.32] | -0.63 [-0.81, -0.36] |
| Repeated 64 KiB | -0.64 [-0.99, -0.46] | -0.75 [-1.03, -0.52] | -0.80 [-0.99, -0.63] | -0.62 [-0.87, -0.43] |
| Irregular 64 KiB | +0.20 [+0.01, +0.30] | +0.34 [+0.11, +0.54] | +0.45 [+0.14, +0.64] | +0.12 [-0.03, +0.30] |

| Traffic | CPU ns/frame | Burst ms | Median resident KiB | Median anonymous KiB | Echo p50 µs | Echo p95 µs | Echo p99 µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Plain 17 B | 39.68 → 38.88 | 31.34 → 30.70 | 2676 → 2672 | 168 → 168 | 22.91 → 22.86 | 266.07 → 240.09 | 437.18 → 441.31 |
| Plain 4 KiB | 673.36 → 666.23 | 37.50 → 37.35 | 2684 → 2676 | 172 → 172 | 24.77 → 24.74 | 324.12 → 327.25 | 458.90 → 468.50 |
| Repeated 2 KiB | 2902.43 → 2837.41 | 47.75 → 46.69 | 2752 → 2748 | 180 → 180 | 26.37 → 26.26 | 295.08 → 289.41 | 451.38 → 449.74 |
| Irregular 2 KiB | 8327.37 → 8361.91 | 51.36 → 51.57 | 2752 → 2748 | 180 → 180 | 33.05 → 32.84 | 367.67 → 364.23 | 494.51 → 489.28 |
| Repeated 64 KiB | 9772.94 → 9848.76 | 7.61 → 7.67 | 2812 → 2808 | 240 → 240 | 33.09 → 33.00 | 52.19 → 52.39 | 84.17 → 86.19 |
| Irregular 64 KiB | 92303.87 → 92004.66 | 35.69 → 35.61 | 2836 → 2832 | 264 → 264 | 129.83 → 129.30 | 495.02 → 492.47 | 617.91 → 613.56 |

Anonymous memory medians were unchanged and resident medians differed by
4–8 KiB. The echo p99 rose in both plain cases and repeated 64 KiB, and
fell in the other three cases. The irregular 64 KiB CPU intervals are
positive in three runs. The fourth includes zero. We leave the result open.

### C → B · direct comparison to kit 2

| Traffic | Run 1 | Run 2 | Run 3 | Run 4 |
| --- | ---: | ---: | ---: | ---: |
| Plain 17 B | +7.95 [+7.80, +8.14] | +7.79 [+7.59, +8.04] | +7.96 [+7.78, +8.18] | +7.88 [+7.73, +8.08] |
| Plain 4 KiB | +1.57 [+0.34, +2.75] | +0.33 [-0.44, +1.36] | +1.12 [+0.13, +2.26] | +0.58 [-0.63, +1.71] |
| Repeated 2 KiB | +10.00 [+9.77, +10.17] | +10.09 [+9.82, +10.36] | +10.03 [+9.70, +10.25] | +9.75 [+9.53, +10.01] |
| Irregular 2 KiB | +3.49 [+3.33, +3.76] | +3.40 [+3.25, +3.62] | +3.48 [+3.33, +3.57] | +3.60 [+3.50, +3.74] |
| Repeated 64 KiB | +3.19 [+3.02, +3.45] | +3.00 [+2.76, +3.23] | +3.37 [+2.95, +3.57] | +3.11 [+2.84, +3.38] |
| Irregular 64 KiB | +0.14 [0.00, +0.30] | +0.16 [-0.01, +0.28] | +0.28 [+0.12, +0.43] | +0.09 [-0.07, +0.27] |

| Traffic | CPU ns/frame | Burst ms | Median resident KiB | Median anonymous KiB | Echo p50 µs | Echo p95 µs | Echo p99 µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Plain 17 B | 42.03 → 38.70 | 33.19 → 30.57 | 2624 → 2672 | 168 → 168 | 22.71 → 22.68 | 302.96 → 298.12 | 455.75 → 459.66 |
| Plain 4 KiB | 675.79 → 669.28 | 38.01 → 37.73 | 2628 → 2676 | 172 → 172 | 24.76 → 24.78 | 353.98 → 357.40 | 479.21 → 484.34 |
| Repeated 2 KiB | 3138.31 → 2829.45 | 51.60 → 46.56 | 2812 → 2748 | 264 → 180 | 26.52 → 26.18 | 336.03 → 354.53 | 469.39 → 482.13 |
| Irregular 2 KiB | 8622.42 → 8318.31 | 53.17 → 51.33 | 2812 → 2748 | 264 → 180 | 33.39 → 33.17 | 378.29 → 397.27 | 496.48 → 521.70 |
| Repeated 64 KiB | 10114.43 → 9797.57 | 7.88 → 7.63 | 2876 → 2808 | 324 → 240 | 33.02 → 32.75 | 53.32 → 51.41 | 88.99 → 79.67 |
| Irregular 64 KiB | 91821.76 → 91645.65 | 35.54 → 35.48 | 2892 → 2832 | 344 → 264 | 131.65 → 133.94 | 500.83 → 510.57 | 613.27 → 622.07 |

Compared directly with C, B used 7.79–7.96% less scheduled CPU on
plain 17-byte traffic, 9.75–10.09% less on repeated 2 KiB, 3.40–3.60%
less on irregular 2 KiB and 3.00–3.37% less on repeated 64 KiB. Plain
4 KiB and irregular 64 KiB gave inconclusive results. These measurements
were taken independently of the A → B runs.

### Burst throughput

The peer used Python 3.14.4 and zlib 1.3.1 with threshold 256 and
compression level 1 on the four compressed workloads. Each burst was
followed by a barrier. The table divides data frames per burst by the
pooled p50 elapsed time **including** that barrier. Use rank 512 of the
1,024 raw `elapsed_ns` values per build and workload, before rounding to
milliseconds. Decoded MiB excludes the barrier and framing. These are
loopback transfer rates with a synthetic sender and a verified receipt.
They do not measure remote bandwidth.

| Traffic | Data frames | Decoded MiB | A → B frames/s | C → B frames/s |
| --- | ---: | ---: | ---: | ---: |
| Plain 17 B | 786,432 | 12.75 | 25,093,974 → 25,612,700 | 23,693,903 → 25,728,153 |
| Plain 4 KiB | 24,576 | 96 | 655,385 → 657,907 | 646,495 → 651,366 |
| Repeated 2 KiB | 16,384 | 32 | 343,142 → 350,893 | 317,509 → 351,891 |
| Irregular 2 KiB | 6,144 | 12 | 119,618 → 119,130 | 115,554 → 119,696 |
| Repeated 64 KiB | 768 | 48 | 100,887 → 100,138 | 97,463 → 100,666 |
| Irregular 64 KiB | 384 | 24 | 10,758 → 10,785 | 10,805 → 10,823 |

Each comparison has its own run of B. For example, repeated 2 KiB
traffic reached 350,893 data frames per second in the A → B comparison
and 351,891 in C → B. The two sets are independent. Use the paired
CPU intervals above when comparing CPU cost.

## Streamed output

[The stream comparison](../harness/performance/STREAM.md) used a protocol 47
position and signed keepalive per round. We ran four comparisons per size
with the peer on CPUs 6, 7, 7, 6 and the client on the other assigned CPU.
There were 832 measured CLI executions plus 32 warmups. A separate rehearsal
verified 12 listeners and connections. The normalized SHA-256 values matched
every time for each size and output mode. Only `session_us` was normalized.

Values are A → B medians. CPU measures the entire child process. Faster
pairs count strictly shorter stream sessions in B. The median of per-session
p95 gaps between successive progress records was 7 µs for both builds in
every run.

| Run | Rounds | Pairs | Stream session µs | Stream CPU µs | Faster pairs | JSON session µs | JSON CPU µs |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1,024 | 28 | 11,466.5 → 11,546 | 12,680 → 12,836 | 9 | 8,963 → 8,899 | 10,377 → 10,370 |
| 1 | 2,048 | 24 | 22,531 → 22,730 | 23,694 → 23,953.5 | 6 | 17,306.5 → 17,166.5 | 18,617.5 → 18,472 |
| 2 | 1,024 | 28 | 11,468 → 11,475 | 12,679 → 12,815 | 15 | 8,873 → 8,808 | 10,359.5 → 10,280 |
| 2 | 2,048 | 24 | 22,659 → 22,588 | 23,728.5 → 23,853.5 | 14 | 17,465 → 17,499.5 | 18,760.5 → 18,746 |
| 3 | 1,024 | 28 | 11,475.5 → 11,562.5 | 12,716 → 12,849.5 | 10 | 8,987 → 8,868 | 10,440 → 10,249.5 |
| 3 | 2,048 | 24 | 22,772.5 → 22,881.5 | 23,951.5 → 24,029.5 | 8 | 17,490 → 17,442.5 | 18,906 → 18,783 |
| 4 | 1,024 | 28 | 11,349.5 → 11,476 | 12,640.5 → 12,800 | 12 | 8,817.5 → 8,846 | 10,266.5 → 10,238 |
| 4 | 2,048 | 24 | 22,599.5 → 22,626.5 | 23,771 → 23,788.5 | 9 | 17,496 → 17,569.5 | 18,915.5 → 18,855 |

Stream CPU increased 1.05–1.26% at 1,024 rounds and 0.07–1.10% at
2,048 rounds. At 1,024 rounds stream session medians rose 0.06–1.11%.
At 2,048 rounds the changes ranged from −0.31% to +0.88%. JSON CPU
medians fell 0.07–1.82%. These runs provide no evidence of faster stream
delivery relative to A.

The [offline page](results.html) uses an older, pre-buffering reference,
`bf924fa3f6d3280d7f62c850134b7df3640cd6dec7a8a3346d2f063418aa099f`.
Against that reference, B changed median stream session time from 15,203 to
11,058.5 µs at 1,024 rounds and from 30,448.5 to 22,063.5 µs at 2,048.
Those runs used CPUs 2 and 3 with 28 and 24 pairs respectively.

## Five protocols with paced sessions

The host reported an Intel Xeon Platinum 8488C, Linux 7.0.0-1018-aws
and Node 26.13.1. The VM was shared and other work could run concurrently,
including on sibling hardware threads. All values are observations on
this host. They do not predict public network latency or rendering speed.

The [session plan](../harness/performance/README.md#compare-two-releases)
ran A B B A B A A B on CPUs 2 and 3. Each build contributed 3,200
measured connections and 160 help controls. Help wall time at p50
changed from 3,554 to 3,555 µs. Peak RSS at p50, p95, p99 and maximum
went from 2,700 / 3,076 / 3,088 / 3,148 to 2,696 / 3,072 / 3,080 /
3,144 KiB. The offline page displays the first full B run, round 2.
It is one of the four runs combined here.

Times below are A → B in µs. Status times start after the JSON response.
Play entry and first echo use the client timer from session preparation
through the selected checkpoint. Later pairs use the peer interval for
each of the 23 subsequent position and keepalive pairs. These intervals
exclude the intentional 15 ms waits and share 160 connections per protocol.

| ID | Operation | n per build | p50 | p95 | p99 | Max |
| ---: | --- | ---: | ---: | ---: | ---: | ---: |
| 5 | Status pong | 160 | 65 → 67 | 123 → 130 | 207 → 592 | 230 → 628 |
| 5 | Play entry | 160 | 435 → 437 | 659 → 618 | 2,963 → 3,653 | 6,830 → 5,857 |
| 5 | First echo | 160 | 491 → 481 | 648 → 615 | 829 → 6,013 | 4,420 → 15,355 |
| 5 | Later pairs | 3,680 | 491 → 507 | 678 → 673 | 780 → 776 | 8,945 → 6,120 |
| 47 | Status pong | 160 | 67 → 66 | 202 → 109 | 362 → 282 | 407 → 299 |
| 47 | Play entry | 160 | 586 → 573 | 875 → 785 | 1,749 → 1,069 | 10,475 → 3,195 |
| 47 | First echo | 160 | 801 → 783 | 1,068 → 1,026 | 2,100 → 3,561 | 3,914 → 5,541 |
| 47 | Later pairs | 3,680 | 560 → 563 | 747 → 741 | 872 → 876 | 9,756 → 8,485 |
| 764 | Status pong | 160 | 66 → 65 | 197 → 159 | 6,308 → 296 | 10,450 → 352 |
| 764 | Play entry | 160 | 800 → 796 | 1,206 → 1,002 | 9,709 → 1,322 | 9,801 → 1,641 |
| 764 | First echo | 160 | 799 → 796 | 1,172 → 1,087 | 8,975 → 1,654 | 19,259 → 2,519 |
| 764 | Later pairs | 3,680 | 491 → 507 | 665 → 674 | 775 → 787 | 12,907 → 12,981 |
| 775 | Status pong | 160 | 69 → 69 | 196 → 137 | 988 → 3,451 | 2,599 → 5,264 |
| 775 | Play entry | 160 | 822 → 820 | 1,085 → 1,067 | 3,856 → 5,917 | 13,534 → 18,853 |
| 775 | First echo | 160 | 847 → 855 | 1,322 → 1,405 | 13,218 → 17,194 | 13,324 → 25,735 |
| 775 | Later pairs | 3,680 | 491 → 510 | 671 → 675 | 804 → 837 | 9,465 → 10,201 |
| 778 | Status pong | 160 | 71 → 68 | 235 → 131 | 6,669 → 341 | 6,982 → 366 |
| 778 | Play entry | 160 | 792 → 773 | 1,041 → 992 | 1,432 → 1,170 | 14,361 → 1,695 |
| 778 | First echo | 160 | 940 → 922 | 1,188 → 1,185 | 5,368 → 3,974 | 7,438 → 15,066 |
| 778 | Later pairs | 3,680 | 562 → 566 | 741 → 739 | 901 → 877 | 12,070 → 9,342 |

At 160 samples the p99 is the second slowest result. For example, ID 5
went from 829 to 6,013 µs through the first echo. ID 764 went the other
way, from 8,975 to 1,654 µs. At 778 the first-echo p99 fell while the
maximum more than doubled. We checked these tails in larger runs.

### Short sessions without paced waits

The [cold session plan](../harness/performance/README.md#follow-up-a-short-session-tail)
ran in both orders on CPUs 0 and 1. Each direction measured 22,500 network
sessions and 1,500 controls per build. This gives 90,000 measured sessions
in total with another 1,800 warmup sessions. Each table cell has 1,500
samples per build and shows A → B in µs. “First” identifies which build
started the schedule. The client order alternates throughout.

| ID | Operation | p50 A first | p99 A first | p50 B first | p99 B first |
| ---: | --- | ---: | ---: | ---: | ---: |
| 5 | Status pong | 53 → 53 | 142 → 124 | 54 → 53 | 123 → 129 |
| 5 | Play entry | 326 → 324 | 529 → 540 | 320 → 321 | 507 → 524 |
| 5 | First echo | 396 → 395 | 653 → 656 | 392 → 391 | 672 → 656 |
| 47 | Status pong | 53 → 53 | 140 → 157 | 54 → 54 | 114 → 125 |
| 47 | Play entry | 470 → 472 | 719 → 740 | 463 → 465 | 672 → 719 |
| 47 | First echo | 702 → 699 | 1,186 → 1,028 | 692 → 693 | 1,012 → 1,026 |
| 764 | Status pong | 53 → 53 | 128 → 132 | 54 → 54 | 129 → 143 |
| 764 | Play entry | 617 → 616 | 1,048 → 1,002 | 603 → 599 | 866 → 905 |
| 764 | First echo | 677 → 677 | 1,122 → 1,094 | 664 → 664 | 991 → 1,009 |
| 775 | Status pong | 54 → 53 | 140 → 118 | 54 → 54 | 125 → 138 |
| 775 | Play entry | 669 → 672 | 1,149 → 1,122 | 658 → 657 | 999 → 1,015 |
| 775 | First echo | 733 → 729 | 2,161 → 1,128 | 715 → 715 | 1,311 → 1,195 |
| 778 | Status pong | 54 → 54 | 117 → 151 | 54 → 54 | 139 → 169 |
| 778 | Play entry | 620 → 618 | 1,125 → 1,004 | 611 → 608 | 908 → 952 |
| 778 | First echo | 810 → 808 | 1,206 → 1,279 | 797 → 795 | 1,236 → 1,227 |

For ID 778, four A sessions and five B sessions through the first echo
exceeded 2 ms in the forward schedule. In the reverse schedule it was
nine and six. Of these, the [peer interval before entry](../harness/performance/README.md#locate-long-sessions)
exceeded 1 ms in 2 → 3 and 7 → 2 cases. The first pair interval exceeded
1 ms in 0 → 1 and 2 → 1 cases. These windows overlap with the session
timer. They do not isolate decoder work.


### First echo follow-up

We ran [four focused comparisons](../harness/performance/ECHO.md) per
protocol. Each run measured 10,000 sessions per build, balanced in groups
of four fresh processes after 50 warmup groups. There were **400,000
measured sessions** across the five protocols. The four CPU sets were
2,3 then 0,1 then 0,1 then 2,3. Even runs reversed the starting order.
A separate rehearsal verified twelve connections per protocol.

All times are µs. “Over 2 ms” counts full sessions. “First pair” is the
peer's interval for sending the controls and observing both replies.
The p99 change is B minus A for the **full** session, so positive means
slower here. We resampled paired blocks of 100 adjacent pairs 5,000
times with seed 303. The 95% intervals are descriptive within each run.
The measurements share a host and are sensitive to test cadence.

| ID | Run | p50 | p95 | p99 | Max | Over 2 ms | First pair p99 | p99 change [95% interval] |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 5 | 1 | 354 → 353 | 457 → 454 | 592 → 582 | 5,849 → 5,631 | 25 → 30 | 241 → 232 | -10 [-40, +33] |
| 5 | 2 | 343 → 344 | 434 → 433 | 559 → 545 | 5,059 → 5,785 | 25 → 27 | 223 → 224 | -14 [-46, +38] |
| 5 | 3 | 347 → 346 | 442 → 435 | 577 → 563 | 5,523 → 5,910 | 33 → 25 | 227 → 216 | -14 [-60, +22] |
| 5 | 4 | 359 → 360 | 504 → 508 | 622 → 630 | 6,523 → 6,374 | 27 → 28 | 243 → 245 | +8 [-30, +42] |
| 47 | 1 | 641 → 639 | 855 → 847 | 8,296 → 9,142 | 20,768 → 28,863 | 259 → 270 | 2,013 → 2,444 | +846 [-492, +1,795] |
| 47 | 2 | 626 → 626 | 850 → 846 | 8,317 → 9,098 | 23,848 → 23,606 | 272 → 273 | 1,843 → 2,948 | +781 [-345, +1,737] |
| 47 | 3 | 630 → 629 | 772 → 761 | 998 → 942 | 12,605 → 15,469 | 44 → 37 | 418 → 428 | -56 [-112, -4] |
| 47 | 4 | 631 → 632 | 842 → 860 | 9,328 → 8,988 | 22,483 → 24,000 | 286 → 278 | 2,984 → 1,808 | -340 [-1,580, +850] |
| 764 | 1 | 615 → 612 | 745 → 747 | 1,011 → 1,013 | 21,532 → 21,180 | 58 → 59 | 283 → 280 | +2 [-137, +77] |
| 764 | 2 | 619 → 620 | 755 → 755 | 925 → 965 | 23,811 → 26,261 | 41 → 43 | 266 → 271 | +40 [-25, +110] |
| 764 | 3 | 597 → 597 | 729 → 727 | 993 → 945 | 27,023 → 15,953 | 55 → 52 | 278 → 268 | -48 [-203, +16] |
| 764 | 4 | 617 → 618 | 779 → 788 | 1,116 → 1,151 | 25,461 → 23,525 | 66 → 70 | 295 → 311 | +35 [-153, +406] |
| 775 | 1 | 693 → 691 | 1,062 → 1,061 | 1,355 → 1,309 | 17,195 → 19,560 | 62 → 54 | 361 → 371 | -46 [-175, +20] |
| 775 | 2 | 667 → 667 | 829 → 826 | 1,121 → 1,085 | 22,976 → 15,871 | 65 → 53 | 307 → 315 | -36 [-225, +43] |
| 775 | 3 | 658 → 656 | 816 → 811 | 1,142 → 1,113 | 22,814 → 20,602 | 64 → 60 | 317 → 320 | -29 [-162, +84] |
| 775 | 4 | 659 → 659 | 833 → 839 | 1,112 → 1,159 | 21,138 → 20,972 | 49 → 58 | 305 → 311 | +47 [-25, +147] |
| 778 | 1 | 757 → 754 | 936 → 941 | 1,233 → 1,212 | 18,800 → 22,427 | 58 → 58 | 532 → 518 | -21 [-136, +88] |
| 778 | 2 | 735 → 735 | 899 → 897 | 1,186 → 1,188 | 21,527 → 14,610 | 46 → 66 | 484 → 499 | +2 [-113, +88] |
| 778 | 3 | 736 → 737 | 903 → 900 | 1,194 → 1,141 | 26,332 → 21,384 | 62 → 43 | 491 → 499 | -53 [-189, +7] |
| 778 | 4 | 746 → 745 | 915 → 912 | 1,223 → 1,187 | 18,615 → 26,138 | 63 → 50 | 482 → 492 | -36 [-145, +60] |

Nineteen of the 20 intervals include zero. For ID 47 in run 3,
the p99 was 56 µs shorter with B and the interval excluded zero. In two
other runs the point estimates were more than 700 µs longer. There was
no repeatable p99 advantage across the four schedules for any ID. This
does not prove equivalent latency.

### Where protocol 47 varied

In the 47 runs, the median for either build stayed between 626 and 641 µs.
The p99 depended heavily on whether more than 1% of sessions exceeded
8 ms. We examined every such session in the original reports. The next
two columns count cases in that subset where a given peer interval exceeded
1 ms. The same session can qualify for both columns. The final column is
the time from process launch request to peer accept within that same subset.

| Run | Over 8 ms | Pre-entry over 1 ms | First pair over 1 ms | Neither over 1 ms | Median launch to accept µs |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 104 → 124 | 9 → 15 | 72 → 74 | 29 → 45 | 11,613.5 → 12,811.0 |
| 2 | 112 → 123 | 17 → 12 | 65 → 75 | 41 → 41 | 11,293.0 → 12,438 |
| 3 | 4 → 4 | 0 → 2 | 1 → 2 | 3 → 1 | 10,075.5 → 7,851.5 |
| 4 | 125 → 116 | 15 → 16 | 79 → 57 | 40 → 50 | 10,907 → 11,591.0 |

A gap exists between measuring the start of the Play entry write and starting
the first control batch. It includes the settings exchange for protocol 47.
Client session time, launch time and peer observations have different
endpoints. These measurements alone cannot assign a pause to the decoder,
the peer, the network stack or scheduling.

### Settings and reply timings

To check that gap, we timed seven consecutive peer intervals in a private
copy of the fixture from `be181a3`. They ran from accept to starting the
entry write, the write itself, reading settings, preparing the controls,
writing them, reading the position and reading the echo. The last three
must sum to the recorded first pair. A write ends when the peer has queued
its bytes. A read ends when it has decoded a complete packet. A separate traced
rehearsal verified all 12 connections. The four schedules then gave
80,000 additional measured sessions at protocol 47 with threshold 16.

Values are A → B. The last three columns count sessions **within** the
over 8 ms group. A session can appear in several of those columns. The
last column counts clients with at least one involuntary context switch
anywhere in the process, as reported by GNU time.

| Run | Session p99 µs | Change [95% interval] µs | Over 8 ms | Settings over 1 ms | Position over 1 ms | Involuntary switch |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 8,171 → 8,354 | +183 [-1,278, +1,961] | 103 → 107 | 99 → 104 | 52 → 70 | 21 → 8 |
| 2 | 8,744 → 8,391 | -353 [-2,029, +677] | 117 → 106 | 113 → 102 | 72 → 68 | 22 → 8 |
| 3 | 986 → 982 | -4 [-43, +56] | 3 → 7 | 2 → 7 | 2 → 5 | 0 → 0 |
| 4 | 7,989 → 8,649 | +660 [-714, +2,006] | 100 → 112 | 98 → 106 | 63 → 57 | 11 → 16 |

Of the 655 sessions over 8 ms, **631** spent over 1 ms between the
entry write and decoding the client's settings. That happened in just
6 of 78,254 sessions lasting at most 2 ms. The interval between
the position and keepalive replies exceeded 1 ms only once in the
over 8 ms group. The session p99 intervals all include zero change.
The observations locate a delay shared by both builds. They include
client processing, transport and scheduling on both sides.

The timing patch SHA-256 was
`34787a1a3d3d1c554cf602767426df80d1f6b2303563ec815674ac007a97393a`.
The private `phase47/phase-summary.json` SHA-256 was
`790b52fb433ab825a5d6eefb32a3ff5e3c630d51cb61897419e65b88e5cbc269`.

### Same client with and without compression

We then held the kit 4 executable and application contents fixed at
protocol 47. The same login identity, entry, settings, position, signed
keepalive and replies were checked byte for byte after decoding. The
ephemeral port varied. Each process used one loopback connection.
The peer made three writes in each case and required EOF after the
replies. Negotiation was the only deliberate change to the
exchange. Both modes had five client frames, including the handshake.

| Mode | Server frames | Server wire bytes | Decoded bytes in client | Compressed server / client frames |
| --- | ---: | ---: | ---: | ---: |
| Plain | 4 | 111 | 107 | 0 / 0 |
| Threshold 16 | 5 | 123 | 109 | 3 / 1 |

Negotiation adds a two-byte instruction before framing. With these small
messages the server sent 12 extra bytes in total. The peer compressed
success, Play entry and position. The client compressed its position reply.

We kept the four CPU sets, reversed the first mode on alternate runs,
and balanced the order in each group of four. Every run had 10,000
measured sessions per mode after 200 warmups. The separate traced
rehearsals passed 12/12 in each order. A Python check reconstructed
the message bodies, checked counts and timings, and rejected 27 altered
reports. All 80,000 measured sessions passed. The table shows plain →
threshold 16. Timing is in µs. The last two columns count sessions over
8 ms and the subset of those with a settings interval over 1 ms.

| Run | Session p50 | p95 | p99 | p99 change [95% interval] | Median peak RSS KiB | Over 8 ms | Settings over 1 ms |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 366 → 651 | 458 → 788 | 640 → 1,003 | +363 [+304, +421] | 2,696 → 2,952 | 5 → 6 | 5 → 6 |
| 2 | 375 → 668 | 476 → 826 | 639 → 1,092 | +453 [+396, +552] | 2,696 → 2,952 | 3 → 10 | 3 → 9 |
| 3 | 368 → 653 | 465 → 789 | 587 → 982 | +395 [+345, +437] | 2,696 → 2,952 | 1 → 2 | 1 → 2 |
| 4 | 372 → 655 | 469 → 794 | 617 → 1,025 | +408 [+348, +469] | 2,696 → 2,952 | 5 → 3 | 5 → 3 |

With compression the median grew by 283–293 µs and the p99 grew by
363–453 µs in this small exchange. Median peak RSS grew by 256 KiB in
all four runs. Fourteen sessions without compression and 21 with it
exceeded 8 ms. Of those 35, 34 included a settings interval above 1 ms.
The long delays occurred in both modes. Their frequency in the compressed
arm was much lower than in the preceding two-build study. The fixtures,
payload generation, timing and host load can differ across studies.
These runs cannot establish the cause of the rarer delays.

The comparison includes negotiation, framing, both codecs and process
scheduling. It does not isolate inflation cost. Real peers select the
threshold. The client must honor the negotiated setting.

The private `framing47/` copy uses these SHA-256 values.

| Input or result | SHA-256 |
| --- | --- |
| `comparison.patch` against `be181a3` | `6885cd7ccc6eca220babf60685104e8558ff1a13ecfb080c45309c789574a6ec` |
| `same47.cjs` | `9172da0b7a6d8af5685547b034d032f854c2d07d83a68ef21c2e4568f06ba552` |
| `verify.py` | `ef99e22614835f58ba87902fc1ba056ba8e626ec5cdee4a7b95a1c7149fc1f86` |
| `reviewed.json` | `9d8de6efcb5cbc8cdb1715ba760bd5b16a467ea39f8f3e985b25fb0da2fd4f16` |

## Replay and repeat

Use Bash on `obl`. The following checks read the private results without
creating new network sessions. Each CPU table is regenerated from four
raw reports. The two-pin session reviewers check execution order, expected
wire receipts and summary statistics. The paired p99 calculation is in
[the first-echo guide](../harness/performance/ECHO.md#estimate-p99-uncertainty).

```bash
set -euo pipefail
cd ~/Developer/open-app-initative/apps/openvoxel/interop
ck=$(cd ../../../checkpoints && pwd)
lab="$ck/interop-end-to-end-20261215"
s="$lab/shipped-sessions"
p=harness/performance
d=harness/transport-bench
A=c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7
B=ccd01e76044ad128e9722e907238f0320771e5452a1c8df3e4a5b2150dc81fa8
C=8f684c8342a0951184ae8a6004ab166fddaf39cc91df696c8516476e281fbf68
export NODE_PATH="$ck/interop-peer-npm/node_modules" UV_THREADPOOL_SIZE=1
unset NODE_OPTIONS DEBUG
echo "$A  $s/baseline" | sha256sum -c -
echo "$B  $s/candidate" | sha256sum -c -
echo "$C  $ck/interop-kit-02/voxel-link-linux-x86_64/bin/voxel-link" | sha256sum -c -
cmp "$s/baseline" "$lab/intake/voxel-link"
cmp "$s/candidate" "$lab/shipped/voxel-link"
cmp "$s/candidate" "$lab/profile-study/bin/errors-o2-small-units-4"
(cd "$lab/verified-parity" && sha256sum --quiet -c SHA256SUMS)
python3 -B "$d/tables.py" --baseline-sha256 "$A" \
  --candidate-sha256 90f0ade1cb470a762f3524668b3f3a4b3d9747742fa5360e89fa40100d35710e \
  "$lab/cpu"/?-peer-?.json | cmp - "$lab/cpu/reviewed-tables.md"
for study in four-cpu kit2-cpu; do
  before="$A"
  if test "$study" = kit2-cpu; then before="$C"; fi
  python3 -B "$d/tables.py" --baseline-sha256 "$before" --candidate-sha256 "$B" \
    "$lab/$study"/?-peer-?.json | cmp - "$lab/$study/reviewed-tables.md"
done
for dir in "$s" "$lab/shipped-cold" "$lab/shipped-echo" "$lab/final-stream"; do
  sha256sum --quiet -c "$dir/sources.sha256"
done
sha256sum --quiet -c "$lab/final-stream/reports.sha256"
node "$p/compare.cjs" "$A" "$B" "$s"/[1-8]-*.json \
  | cmp - "$lab/shipped-session-review/summary.json"
pins=(--baseline-sha256 "$A" --candidate-sha256 "$B")
for order in forward reverse; do
  f="$lab/shipped-cold/$order"
  node "$p/cold.cjs" "${pins[@]}" --review --report "$f.json" | cmp - "$f.summary.json"
  node "$p/windows.cjs" "$A" "$B" "$f.json" | cmp - "$f.windows.json"
done
for id in 5 47 764 775 778; do
  work="$lab/echo-extensions/$id"
  if test "$id" = 778; then work="$lab/shipped-echo"; fi
  for i in 1 2 3 4; do
    f="$work/run-$i"
    node "$p/echo.cjs" "${pins[@]}" --review --report "$f.json" | cmp - "$f.summary.json"
  done
done
work="$lab/phase47"
sha256sum --quiet -c "$work/sources.sha256"
echo "790b52fb433ab825a5d6eefb32a3ff5e3c630d51cb61897419e65b88e5cbc269  $work/phase-summary.json" | sha256sum -c -
node harness/audit.cjs "$work/smoke.json" "$work/smoke.trace" | cmp - "$work/smoke.audit.json"
for i in 1 2 3 4; do
  f="$work/run-$i"
  node "$p/echo.cjs" "${pins[@]}" --review --report "$f.json" | cmp - "$f.summary.json"
done
work="$lab/framing47"
for rev in no yes; do
  f="$work/smoke-$rev"
  node harness/audit.cjs "$f.json" "$f.trace" | cmp - "$f.audit.json"
done
(
  cd "$work"
  sha256sum --quiet -c sources.sha256
  sha256sum --quiet -c reports.sha256
  sha256sum --quiet -c reviewers.sha256
  echo "ef99e22614835f58ba87902fc1ba056ba8e626ec5cdee4a7b95a1c7149fc1f86  verify.py" | sha256sum -c -
  echo "2bba91c70216b03e6fbb5e3870472d2e99d20852a179304e1725f729286dcc64  blocks.py" | sha256sum -c -
  echo "9d8de6efcb5cbc8cdb1715ba760bd5b16a467ea39f8f3e985b25fb0da2fd4f16  reviewed.json" | sha256sum -c -
  python3 -B verify.py | cmp - reviewed.json
)
echo "All replayed tables and summaries match."
```

To collect a new A → B burst series in the same shell, use an empty
directory. For C → B repeat with `before="$ck/interop-kit-02/voxel-link-linux-x86_64/bin/voxel-link"`
and `pin="$C"` in the next block. Confirm a separate traced rehearsal
before the timed measurements. Keeping those traces separate avoids using
the tracer's overhead in either estimate.

```bash
umask 077
before="$s/baseline"
pin="$A"
out=$(mktemp -d "$ck/packet-ids.XXXXXXXX")
builds=(--baseline "$before" --candidate "$s/candidate")
pins=(--baseline-sha256 "$pin" --candidate-sha256 "$B")
taskset -c 0,1 timeout 100s strace -f -qq -e signal=none \
  -e trace=socket,bind,listen,connect -o "$out/network.log" \
  python3 -B "$d/decoder.py" "${builds[@]}" "${pins[@]}" \
  --peer-cpu 0 --pairs 4 --report "$out/smoke.json"
python3 -B "$d/decoder.py" --review "${pins[@]}" --report "$out/smoke.json"
python3 -B - "$out/network.log" <<'PY'
from pathlib import Path
import sys
sys.path.insert(0, "harness/legacy")
from audit import calls
trace = list(calls(Path(sys.argv[1]).read_text()))
assert len(trace) == 48 * 5
for i in range(0, len(trace), 5):
    a, b, c, d, e = trace[i:i + 5]
    assert a == d == ("socket", "AF_INET")
    assert b == ("bind", "127.0.0.1", 0) and c == ("listen",)
    assert e[:2] == ("connect", "127.0.0.1") and 0 < e[2] < 65536
PY
i=0
for peer in 0 1 1 0; do
  i=$((i + 1))
  f="$out/$i-peer-$peer.json"
  taskset -c 0,1 timeout 720s python3 -B "$d/decoder.py" "${builds[@]}" "${pins[@]}" \
    --peer-cpu "$peer" --pairs 256 --report "$f"
  python3 -B "$d/decoder.py" --review "${pins[@]}" --report "$f"
done
python3 -B "$d/tables.py" "${pins[@]}" "$out"/?-peer-?.json > "$out/tables.md"
```

For a fresh streaming comparison, keep `s`, `p`, `A`, `B` and `ck` from
the first block. Run the studies sequentially.

```bash
umask 077
out=$(mktemp -d "$ck/stream-ids.XXXXXXXX")
printf '%s  %s\n' "$A" "$s/baseline" "$B" "$s/candidate" > "$out/pins.sha256"
i=0
for peer in 6 7 7 6; do
  i=$((i + 1))
  for size in 1024 2048; do
    pairs=28
    if test "$size" = 2048; then pairs=24; fi
    sha256sum --quiet -c "$out/pins.sha256"
    taskset -c 6,7 timeout 90s python3 -B "$p/stream_pair.py" "$s/baseline" "$s/candidate" \
      --cpus "$peer" "$((13-peer))" --pairs "$pairs" --rounds "$size" > "$out/$i-$size.json"
    sha256sum --quiet -c "$out/pins.sha256"
  done
done
```

The exact commands for the measured series are in
`checkpoints/interop-end-to-end-20261215` on `obl`. Keep the originals
immutable and direct fresh runs to new directories.

| Study | Commands | Outputs |
| --- | --- | --- |
| Initial profile validation cost | `cpu-study.sh` | `cpu/` |
| A → B, C → B transport | `four-cpu.sh`, `kit2-cpu.sh` | `four-cpu/`, `kit2-cpu/` |
| Prior and standalone codec checks | `verified-parity.sh`, `parity-verified-replay.sh` | `verified-parity/`, `parity-verified-replay/` |
| Stream delivery | `current-stream.sh`, `shipped/stream-commands.sh` | `final-stream/`, `shipped/stream-reference/` |
| Paced session schedule | `shipped/paced-commands.sh` | `shipped-sessions/`, `shipped-session-review/` |
| Short sessions | `ship-cold.sh` | `shipped-cold/` |
| First echo | `ship-echo-smoke.sh`, `ship-echo.sh`, `echo-blocks.sh`, `all-echo.sh` | `shipped-echo/`, `echo-extensions/` |
| Additional 47 intervals | `phase47-setup.sh`, `phase47-measure.sh`, `phase47-review.sh` | `phase47/` |
| Same kit 4 client with and without compression | `framing47-setup.sh`, `framing47-live.sh`, `framing47-prepare.sh`, `framing47-review.sh` | `framing47/` |

The [separate archive comparison](../harness/bench-kit/README.md#field-kits-3-and-4)
verified 5,016 sessions in the order 3 / 4 / 4 / 3. It uses each kit's
short demonstration peer and excludes the sweep. Do not pool those
measurements with the packet or session results above.
