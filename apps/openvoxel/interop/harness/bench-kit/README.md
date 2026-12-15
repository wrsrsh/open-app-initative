# Measure the sealed Linux kit

Run one Python file against an already extracted [offline kit](../../kit/README.md). The runner launches the bundled Rust peer and Rust client on `127.0.0.1`. It needs no build, game content, account, JVM, external service, packet schema package or Python dependency outside the standard library.

From this directory, substitute the path to the folder that contains `bin/`.

```sh
python3 -IB bench.py "/path/to/voxel-link-linux-x86_64" --report benchmark.json
```

A successful run prints a table and creates a new owner-only JSON report. Use a fresh filename outside the extracted kit or omit `--report` for the table alone. The supplied report's parent directory must exist. The runner refuses existing files and symlinks. A validation failure stops the run before report creation.

Use Linux x86_64 with IPv4 loopback, Python 3.9+ with [pidfd and memfd support](https://docs.python.org/3/library/os.html#os.pidfd_open) and GNU `/usr/bin/time` for memory measurements. For systems without GNU time, add `--timing-only`. To shorten a trial use `--samples 10 --warmup 2`. The maximum is 300 samples and 20 warmup cycles per pass. A run uses up to two logical CPUs from the current affinity mask. To choose them yourself, prefix the command with `taskset -c` and two allowed CPU indices.

Verify the archive digest against an independently trusted source and extract to a private folder. Four exact client and peer pairs are supported.

| Release | Archive SHA-256 | Client / peer SHA-256 prefixes |
| --- | --- | --- |
| Original | `9da9934daa522a2e1413a4290ef0f10f48199fb2fad8d08c09e8456b4d34f456` | `a3a4135dfab7` / `0ca3f5b756fc` |
| Field kit 2 | `7f048ced25a823d369f23ab3d4236668fcc58b2de0c389e27714e017470cab88` | `8f684c8342a0` / `c5ef985e1b1b` |
| Field kit 3 | `27d75a270bd6563b178a49a849553ae0ae088c7f7de9f187f2aa0338485934c6` | `c4f043824f26` / `5300c035359c` |
| Field kit 4 | `04fcc1a1772eb4bfd8ce2f4b9a3874417d959b33dc186047c0a7d63e0e22ee09` | `ccd01e76044a` / `b4c78553a338` |

The runner and independent trace checker both require the complete pair of SHA-256 values. The runner prints the selected release, records both digests in `executable_sha256` and checks them again at the end. Keep the extraction unchanged throughout the run. Mixing a client from one release with a different release’s peer stops the study. The runner accepts no address, server name, caller-provided command or alternate executable. New releases require a fresh review of both the hashes and the expected exchanges.

## Workload and validation

The network cases use `join` with an explicit release and `--until disconnect`. Each trial starts its own local listener with an OS-assigned port. Peer startup occurs before the timed client launch. For each release the study compares the single final `--json` record with a separate complete `--stream` session. Both run to the expected end so the peer can verify every response. The first streamed event captures initial entry time. The summary path provides the full session time only.

| Release | Protocol | Stream records | Position replies | Keepalives | Configuration replies |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1.8.8 | 47 | 6 | 2 | 2 | 0 |
| 1.20.4 | 765 | 10 | 3 | 3 | 2 |
| 26.4 | 778 | 10 | 3 | 3 | 2 |

Every sample requires a valid numeric loopback readiness record, successful process exits, the peer's exact response counts and the final client disconnect. The client record count, sequence, final flags, progression of the session clock, decoded bytes and inbound and outbound frame counts are checked. Fixed SHA-256 fixtures cover the complete JSON object sequence after removing only `session_us` and canonicalizing the JSON. This also checks movement, configuration resets and compression state. Both approved pairs produced the same help output and the same six normalized exchange fixtures. The [peer and client share some protocol code](../../docs/local-demo.md). For independently encoded packet fixtures across a wider protocol set, see the [schema-based benchmark](../performance/README.md).

The client has a 2.8-second session deadline. The harness budgets six seconds per process group and 240 seconds overall. Child output goes to memory, with the listener's short handshake and confirmation read over a pipe. Each child has its own process group. A deadline or orderly interruption stops outstanding work and reaps direct children. A failed or truncated exchange invalidates the study.

## Reading the table

Every observation launches a fresh process. The executable hash checks read the files before timing, and system caches remain intact. The first process in each group is reported separately as a single observation. The process control runs `voxel-link --help`, which also formats and writes help text. No control time is subtracted.

| Field | Boundary |
| --- | --- |
| `process_us` | Parent's monotonic wall clock immediately before launch through successful exit and reap. Includes process creation, CLI setup, session work, output to a memory file, exit and scheduling. Excludes peer startup, parent JSON validation and peer receipt checks. |
| `cpu_us` | User and system CPU time from the delta of [reaped child usage](https://docs.python.org/3/library/resource.html#resource.RUSAGE_CHILDREN). The peer is reaped later. |
| `first_join_us` | Client's first [stream checkpoint](../../docs/session-events.md), measured from login connection preparation through parsing the initial entry. |
| `session_us` | Final client checkpoint through the scripted disconnect, including connection setup, peer waits and any prior progress writes. |
| `rss_kib` | Per-command peak resident set from [GNU time's %M](https://man7.org/linux/man-pages/man1/time.1.html), in [Linux KiB](https://man7.org/linux/man-pages/man2/getrusage.2.html). Each sample comes from a separate validated invocation. |

The memory pass keeps GNU time out of direct timings. On Linux, a direct child's high-water mark can reflect memory inherited from the Python launcher. GNU time uses a much smaller intermediary process. This metric describes resident process pages and is unsuitable as a heap allocation count. Memory samples and timing samples are separate observations.

There are seven groups, comprising six network cases and one process control. The order rotates every cycle. At the defaults, each group has one first observation, four direct warmups, 100 direct measurements, four memory warmups and 100 memory measurements. That yields 1,463 client processes and 1,254 complete synthetic sessions. The optional timing-only pass omits both memory phases. The JSON preserves all observations, including the excluded first and warmup rows. Only the measured phases contribute to the distributions.

Quantiles use the one-based nearest rank `ceil(p × N)`, with no interpolation or trimming. At N = 100 the ranks are 50, 95 and 99. With fewer than 100 samples, P99 equals the maximum. The [supplied listener](../../examples/local_peer.rs) requests a two-millisecond sleep when a nonblocking accept would block. Reported session times include this scheduling effect and wait time on the local peer. They measure these short synthetic sessions on the current machine. Background load, frequency scaling and the operating system can change the results.

## Compare two releases

Use the same runner, CPU affinity, sample counts and host for both kits. Keep runs sequential. Repeat in the opposite order to expose changes in background load. For example, set `older` and `newer` to the two separately extracted directories and run

```sh
set -eu
umask 077
out=$(mktemp -d)
printf 'Comparison reports in %s\n' "$out"
python3 -IB bench.py "$older" --report "$out/older-first.json"
python3 -IB bench.py "$newer" --report "$out/newer-second.json"
python3 -IB bench.py "$newer" --report "$out/newer-first.json"
python3 -IB bench.py "$older" --report "$out/older-second.json"
```

Compare the same release selector, output mode and metric across reports. The two client builds run against their corresponding peer builds. A timing difference belongs to the whole pair and the host conditions. A difference in a single high percentile at 100 samples can reflect just one or two scheduling delays. Keep each run's distribution separate.

### Field kits 2 and 3 on 15 December 2026

The four runs above used CPUs 4 and 5 on the same shared Linux x86-64 host. Prefix each Python invocation with `taskset -c 4,5 timeout 180s`. All 5,016 peer-confirmed sessions passed, including the first observations and warmups. Separately, each of the three pinned releases passed the six-connection trace check. These measurements cover the local peer and CLI. The column tracker and terminal display run only in the kit demo.

Each cell lists four independent runs in order **2 / 3 / 3 / 2**. Session time uses the client's clock. Each percentile covers 100 measurements per run and mode. RSS uses a separate pass.

| Release and output | Median session µs | Session p99 µs | Median peak RSS KiB |
| --- | ---: | ---: | ---: |
| 1.8.8/json | 1704 / 1709 / 1700 / 1702 | 1755 / 1785 / 1756 / 1770 | 2652 / 2648 / 2652 / 2652 |
| 1.8.8/stream | 1685 / 1685 / 1679 / 1683 | 1750 / 1756 / 1745 / 1753 | 2652 / 2652 / 2648 / 2652 |
| 1.20.4/json | 2071 / 2040 / 2049 / 2072 | 2184 / 2128 / 2162 / 2174 | 2820 / 2688 / 2692 / 2812 |
| 1.20.4/stream | 2060 / 2030 / 2032 / 2056 | 2121 / 2106 / 2151 / 2143 | 2780 / 2652 / 2648 / 2780 |
| 26.4/json | 2214 / 2196 / 2208 / 2212 | 2356 / 2341 / 2371 / 2288 | 3080 / 3064 / 3060 / 3076 |
| 26.4/stream | 2201 / 2195 / 2189 / 2211 | 2313 / 2340 / 2448 / 2403 | 3036 / 3036 / 3036 / 3036 |

For example, 1.20.4 streaming used a median 2,780 KiB in both kit 2 runs and 2,652 and 2,648 KiB in kit 3. On 26.4 streaming the median stayed at 3,036 KiB in all runs. The peer changed with the client, so these differences cannot be assigned to the reader alone.

### Field kits 3 and 4

On the same Linux host, the comparison above ran in order **3 / 4 / 4 / 3**
with `taskset -c 2,3 timeout 180s` before each Python command. All 5,016
sessions passed. All 5,852 rows including startup controls and warmups were
reviewed. Separate rehearsals verified six loopback connections for each of
the four pinned kits. The figures below exclude tracing, the launcher, the
monitor, the native extension and the 104-name sweep. Each cell preserves
run order, with 100 observations in each run per metric and output mode.

| Release and output | Median session µs | Session p99 µs | Median peak RSS KiB |
| --- | ---: | ---: | ---: |
| 1.8.8/json | 1716 / 1718 / 1719 / 1715 | 1784 / 2266 / 1820 / 1779 | 2648 / 2648 / 2648 / 2652 |
| 1.8.8/stream | 1698 / 1696 / 1691 / 1703 | 1747 / 1755 / 1764 / 1769 | 2652 / 2648 / 2644 / 2648 |
| 1.20.4/json | 2059 / 2061 / 2052 / 2059 | 2145 / 2157 / 2148 / 3204 | 2680 / 2672 / 2680 / 2684 |
| 1.20.4/stream | 2044 / 2040 / 2031 / 2044 | 2129 / 2157 / 2115 / 2158 | 2652 / 2648 / 2648 / 2652 |
| 26.4/json | 2218 / 2212 / 2210 / 2205 | 2362 / 2308 / 2368 / 2375 | 3068 / 3064 / 3060 / 3064 |
| 26.4/stream | 2205 / 2195 / 2197 / 2199 | 2290 / 2293 / 2368 / 2273 | 3036 / 3032 / 3032 / 3036 |

Median session times differed by at most 13 µs between runs of any one
workload. Individual high percentiles moved in both directions. For example,
the 1.8.8 JSON p99 reached 2,266 µs in the first kit 4 run and 1,820 µs in
its second. This small study does not establish a tail latency improvement.

## Optional separate trace

Use a fresh output directory. These commands trace a seven-job rehearsal and then verify the trace independently. No traced samples enter the timing table.

```sh
set -eu
umask 077
kit="/path/to/voxel-link-linux-x86_64"
out=$(mktemp -d)
printf 'Rehearsal files in %s\n' "$out"
strace -f -qq -e signal=none -e trace=socket,bind,listen,connect \
  -o "$out/network.log" python3 -IB bench.py "$kit" \
  --rehearse --report "$out/plan.json"
python3 -IB audit.py "$out/plan.json" "$out/network.log" > "$out/audit.json"
cat "$out/audit.json"
```

The independent checker expects exactly six listener socket, bind and listen sequences, six client sockets and six connects to the recorded loopback ports. It checks process and descriptor consistency, rejects added calls and records the release and both file hashes. It expects Linux strace's single-line numeric descriptor format. No packet payloads are traced. This check applies to the rehearsal only.

## Runner tests

```sh
python3 -B -m unittest discover -s . -v
```

The suite covers mixed client and peer releases, pair changes during a study, malformed receipts, invalid timing and ordering, changed response fields, untrusted executable paths, exclusive reports, interrupted child cleanup, percentile ranks, sample separation and altered traces. It runs independently of any extracted kit.
