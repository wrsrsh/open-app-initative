# Decoder measurements · 15 December 2026

The tested decoder reduced bulk CPU use for compressed 2 KiB data in all four fresh runs. Irregular 64 KiB data and both plain workloads had no clear change. The sparse long delays on initial login did not repeat at the same rate in a larger back-to-back study. Both schedules are included below.

## Binaries and checks

| Label | Linux x86-64 build | SHA-256 |
| --- | --- | --- |
| A | [62c3d66](https://github.com/wrsrsh/open-app-initative/commit/62c3d66) · earlier kit | `8f684c8342a0951184ae8a6004ab166fddaf39cc91df696c8516476e281fbf68` |
| B | [0ed7493](https://github.com/wrsrsh/open-app-initative/commit/0ed74938e7a608e1b863e6361fa9993ea6551c3e) · direct bounded inflate | `afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d` |

Both matched builds made with `cargo build --release --locked --offline --bin voxel-link` on Rust 1.100.1 for `x86_64-unknown-linux-gnu`. The release profile used thin LTO, one codegen unit and stripped debug information. The files were 764,736 and 760,952 bytes. For each executable, `readelf -d` listed only `libgcc_s.so.1` and `libc.so.6` as required shared libraries.

The host was a shared Intel Xeon Platinum 8488C Linux VM. The studies used Python 3.14.4 with zlib 1.3.1 or Node 26.13.1. Every server was a numeric loopback fixture. Durations include local scheduling effects. No samples were trimmed. All arrows are A → B.

The private differential replay checked 149,760 reads from 2,496 synthetic sources. Both decoders agreed on 23,394 accepts and 126,366 rejections, with 63,393,792 decoded bytes. It compared packet IDs, body bytes, counters and error kinds and messages. The optimized boundary, stream parity and local demo tests passed six checks. See the separate [server and first-reply record](loopback-validation.md) for wire-level evidence.

## Scheduled client CPU

Use the [decoder comparison](../harness/transport-bench/README.md#compare-decoders) with the two binaries above. A traced rehearsal verified all 48 binds and connects. Each of four untraced runs used 256 pairs per workload, ordered by peer CPU 4, 5, 5, 4. The other CPU ran both builds in balanced order. All 6,144 pairs passed, with 12,288 client receipts and zero unexpected failures. The six block hashes and counts matched the two earlier decoder reports.

Use the [four-run reviewer](../harness/transport-bench/README.md#recreate-the-decoder-tables) to regenerate both tables from the reports. Each cell below gives the median paired percentage reduction in client CPU followed by its 95% paired bootstrap interval. Positive values favor B. The resampling method uses 5,000 draws with seed 303. These intervals describe within-run variation on one host.

| Traffic | Run 1 | Run 2 | Run 3 | Run 4 |
| --- | ---: | ---: | ---: | ---: |
| Plain 17 B | +0.06 [-0.14, +0.30] | +0.09 [-0.15, +0.20] | +0.10 [-0.07, +0.30] | +0.03 [-0.17, +0.21] |
| Plain 4 KiB | -0.50 [-1.42, +0.35] | +0.76 [-0.62, +1.81] | +1.07 [-0.32, +2.08] | +0.89 [-0.24, +1.67] |
| Repeated 2 KiB | +7.68 [+7.51, +7.88] | +7.69 [+7.49, +7.98] | +7.82 [+7.58, +8.04] | +7.83 [+7.63, +8.04] |
| Irregular 2 KiB | +3.81 [+3.64, +3.99] | +3.79 [+3.64, +3.93] | +3.79 [+3.60, +3.92] | +3.76 [+3.55, +3.99] |
| Repeated 64 KiB | +3.42 [+3.24, +3.63] | +3.13 [+2.85, +3.31] | +3.53 [+3.31, +3.67] | +3.37 [+3.15, +3.64] |
| Irregular 64 KiB | +0.03 [-0.10, +0.15] | -0.02 [-0.14, +0.07] | +0.01 [-0.19, +0.19] | -0.01 [-0.15, +0.12] |

The earlier two assignments reported 8.38–10.66% on repeated 2 KiB input and 3.70–4.11% on irregular 2 KiB. These fresh runs measured 7.68–7.83% and 3.76–3.81%, respectively. Repeated 64 KiB improved by 3.13–3.53%. Every irregular 64 KiB interval included zero. The signs also changed across runs. The measurements give no basis for claiming a speedup on that input.

## Burst memory and individual echoes

The table pools the raw samples from all four assignments before computing nearest ranks. Each build contributed 1,024 processes and 32,768 single-write probes per workload. The CPU column divides the nearest-rank median scheduled CPU time by the timed frame count, including the final barrier. Burst time is the median wall time from the first timed send through the barrier echo. A ratio of these marginal medians need not equal the paired estimates above. The peer timed the 32 probes per connection after the CPU interval ended. Their timings include delivery and receipt of the exact echo. The live memory snapshot followed those probes.

| Traffic | CPU ns/frame | Burst ms | Median resident KiB | Median anonymous KiB | Echo p50 µs | Echo p95 µs | Echo p99 µs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Plain 17 B | 41.88 → 41.87 | 33.13 → 33.10 | 2680 → 2680 | 168 → 168 | 22.91 → 22.91 | 333.27 → 326.92 | 470.65 → 469.09 |
| Plain 4 KiB | 669.27 → 666.38 | 37.24 → 37.29 | 2684 → 2680 | 172 → 172 | 24.93 → 24.91 | 347.88 → 346.36 | 478.08 → 471.83 |
| Repeated 2 KiB | 3108.13 → 2869.51 | 51.13 → 47.23 | 2840 → 2752 | 264 → 180 | 26.81 → 26.53 | 356.42 → 357.02 | 479.28 → 474.45 |
| Irregular 2 KiB | 8604.05 → 8281.65 | 53.07 → 51.09 | 2840 → 2752 | 264 → 180 | 33.45 → 33.19 | 377.57 → 385.95 | 490.57 → 501.07 |
| Repeated 64 KiB | 10113.77 → 9777.25 | 7.88 → 7.61 | 2900 → 2812 | 324 → 240 | 33.10 → 33.02 | 53.14 → 51.53 | 82.37 → 80.74 |
| Irregular 64 KiB | 91625.67 → 91704.86 | 35.49 → 35.53 | 2920 → 2836 | 344 → 264 | 136.24 → 136.88 | 520.09 → 515.61 | 632.75 → 622.19 |

For example, irregular 2 KiB used less scheduled CPU while echo p99 rose from 490.57 to 501.07 µs. These windows measure different work. Shared connections, CPU placement and scheduling limit latency conclusions.

## Five protocols with paced soaks

Follow [Compare two releases](../harness/performance/README.md#compare-two-releases) on CPUs 2 and 3. Each of the two rehearsals passed 60 traced network sessions. All eight untraced runs passed with 800 measured network sessions and 80 warmups each. The 3,200 measured sessions per build had the following GNU time peak RSS distribution, excluding the 160 no-network controls per build.

| Peak RSS, KiB | p50 | p95 | p99 | Maximum |
| --- | ---: | ---: | ---: | ---: |
| A | 2812 | 3088 | 3152 | 3156 |
| B | 2700 | 3084 | 3088 | 3148 |

The client measured entry and the full connection through the first keepalive in separate sessions. Each of those groups had 160 observations, so p99 is the second slowest. Later pairs use 3,680 peer timing windows per protocol per build. Each excludes the preceding 15 ms pacing wait and includes both client replies. All entries below are microseconds.

| ID | Join p50 | Join p99 | Through first echo p50 | Through first echo p99 | Later pairs p50 | Later pairs p99 |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 5 | 441 → 447 | 4149 → 6723 | 488 → 490 | 8535 → 9310 | 544 → 543 | 786 → 787 |
| 47 | 598 → 586 | 3548 → 1232 | 797 → 793 | 9032 → 10387 | 616 → 613 | 905 → 865 |
| 764 | 845 → 802 | 19334 → 16745 | 846 → 809 | 2000 → 16661 | 552 → 543 | 779 → 786 |
| 775 | 868 → 822 | 10936 → 4164 | 882 → 842 | 11971 → 15211 | 541 → 545 | 1011 → 777 |
| 778 | 822 → 792 | 1166 → 11693 | 967 → 931 | 1377 → 13309 | 618 → 612 | 931 → 956 |

The two builds each experienced occasional long pauses. In particular, B had a much higher p99 through the first keepalive on 764 and 778. That observation prompted a second experiment.

## Back-to-back cold sessions

The [paired cold study](../harness/performance/README.md#follow-up-a-short-session-tail) uses identical peer codecs, settings and clocks on CPUs 2 and 3. It omits the paced operation. Its separate tracer rehearsal verified 90 loopback connections. Two full runs reversed the build order of each adjacent pair. All 90,000 measured sessions passed, with zero unexpected failures. The measured totals exclude 1,800 network warmups and 6,000 measured help controls.

Each cell compares A → B in microseconds for 1,500 sessions per build. The p99 rank is 1,485. Status uses the Rust ping timer. Join and keepalive use the whole Rust session timer up to the named checkpoint.

| Wire ID | Operation | Run 1 p50 | Run 1 p95 | Run 1 p99 | Run 2 p50 | Run 2 p95 | Run 2 p99 |
| ---: | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 5 | status | 53 → 53 | 71 → 70 | 120 → 137 | 53 → 53 | 70 → 72 | 97 → 155 |
| 5 | join | 327 → 326 | 438 → 429 | 528 → 526 | 332 → 332 | 446 → 432 | 535 → 530 |
| 5 | keepalive | 397 → 397 | 508 → 520 | 608 → 632 | 402 → 403 | 531 → 524 | 673 → 662 |
| 47 | status | 53 → 53 | 72 → 71 | 116 → 122 | 53 → 53 | 70 → 72 | 96 → 127 |
| 47 | join | 474 → 471 | 625 → 607 | 761 → 744 | 479 → 479 | 625 → 616 | 783 → 728 |
| 47 | keepalive | 701 → 705 | 879 → 874 | 1068 → 1048 | 712 → 711 | 897 → 897 | 1132 → 1065 |
| 764 | status | 53 → 52 | 69 → 71 | 118 → 126 | 53 → 53 | 72 → 72 | 142 → 132 |
| 764 | join | 651 → 619 | 795 → 747 | 991 → 878 | 663 → 628 | 809 → 765 | 1076 → 1002 |
| 764 | keepalive | 709 → 678 | 870 → 842 | 1119 → 1116 | 725 → 689 | 901 → 857 | 1292 → 1121 |
| 775 | status | 53 → 53 | 73 → 73 | 139 → 145 | 54 → 54 | 71 → 72 | 137 → 145 |
| 775 | join | 702 → 669 | 845 → 832 | 1130 → 1070 | 714 → 682 | 890 → 850 | 1164 → 1100 |
| 775 | keepalive | 755 → 721 | 928 → 897 | 1158 → 1246 | 776 → 737 | 957 → 916 | 1196 → 1144 |
| 778 | status | 53 → 53 | 72 → 70 | 134 → 160 | 54 → 54 | 72 → 72 | 147 → 114 |
| 778 | join | 657 → 622 | 793 → 753 | 1036 → 1010 | 666 → 629 | 833 → 779 | 1087 → 1010 |
| 778 | keepalive | 840 → 806 | 1050 → 982 | 1341 → 1436 | 848 → 822 | 1041 → 1018 | 1332 → 2214 |

On 778 the median session through the first echo fell in both runs, but p99 increased from 1,341 to 1,436 µs and from 1,332 to 2,214 µs. The peer’s narrower first position-and-echo window went the other way at p99, from 533 to 498 µs and from 563 to 517 µs. In 17 of B’s 25 sessions over 2 ms on this ID, more than 1 ms elapsed between acceptance and the peer preparing the entry packet. Four of the 25 had a first-pair window over 1 ms. Those counts can overlap. They do not isolate the decoder or explain every outlier.

Rare delays remain in the samples. The table below counts durations strictly over 8 ms across the five IDs for each mode. Each network cell covers 7,500 observations per build. Help is wall time for 1,500 no-network controls per build.

| Run | Status | Join | Keepalive | Help |
| --- | ---: | ---: | ---: | ---: |
| 1 | 1 → 1 | 2 → 1 | 4 → 6 | 3 → 3 |
| 2 | 2 → 0 | 4 → 3 | 5 → 8 | 6 → 2 |

Do not pool the cold and paced schedules. Different VM scheduling, timer gaps and connection cadence can affect these measurements. These comparisons do not establish a universal tail latency improvement, long-term memory behavior or internet performance.
