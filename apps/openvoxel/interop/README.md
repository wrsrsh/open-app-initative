# Voxel Link

A standalone, non-game Rust client for testing Java Edition protocol exchanges with an isolated local peer. The client links no JVM, sends no account credentials and uses no game assets. Authentication requests end the session. The command needs a numeric loopback address and a nonzero port.

For an agent taking over the implementation, see the [handoff prompt](docs/handoff.md).

## First run

On Linux x86_64 you can use the [offline kit](kit/README.md). Check the archive digest against a trusted value, extract the package and run `./demo` in the extracted folder. This command checks the shipped files, tests the local peer, then runs the Rust client, terminal monitor and observer. Kit 4 also checks [column ranges](native-addon/COLUMNS.md) from the same stream. The default session verifies ten events, three position replies, three keepalives and an intentional disconnect. The tracker reports 50 additions and 50 removals across two Play entries. Run `./demo 1.8.8` or `./demo 1.20.4` to exercise earlier framing. The kit includes the [archive inspector](mod-report/README.md) and a [dependency planner](mod-plan/README.md). Run `./demo --plan` for a synthetic example that reads declarations without executing archives.

To check one release or repeat the full [Rust release sweep](docs/release-sweep.md) in kit 4, run the following commands in the extracted folder. These need both IPv4 and IPv6 loopback. The first command stops at the first complete reply. The full run verifies each name at its documented stage.

```sh
./demo --check 1.3.1
./demo --all
```

### Build from source

From this directory with Rust 1.89 or later and Cargo, run the commands below. Use `--offline` if you have already populated the local crate cache. The client itself requires no other programming language.

```sh
cargo build --release --locked
cargo run --release --locked --quiet --example local_peer
target/release/voxel-link versions
```

The [local demonstration](docs/local-demo.md) hosts its own synthetic listener on a private port and verifies three exchanges in one command. It uses Rust at both ends and exits. The expected JSON includes eight position replies and eight keepalive echoes across the sessions, with 26 ordered event names. For a live demonstration, start the one-use listener in one session and use the command it prints in the other before the 30-second accept deadline.

```sh
target/release/examples/local_peer --listen 26.4
```

## What each check establishes

| Command | Positive evidence | Important boundary |
| --- | --- | --- |
| `versions` | The compiled release catalog | A catalog entry alone verifies no server. |
| `legacy-status` | A well-formed earlier server-list response | Specify a legacy release explicitly. |
| `legacy-greeting` | One complete challenge or disconnect for a mapped 1.3–1.6 label | Closes without a response. No credentials or login. |
| `legacy-login` | An explicit offline exchange and a complete login response | An immediate signed echo is optional. No Play claim. |
| `status` | Player counts, the reported version and an exact ping echo | A display name can disagree with a protocol number. |
| `join --until join` | A full decoded Play entry, including configuration where required | This does not load a world. |
| `join --until keepalive` | A keepalive reply after Play entry | Use the peer's independent receipt to prove delivery. |
| `join --until disconnect` | The server closed with a valid disconnect message | A broken connection or malformed response is an error. |

Use `--json` for machine-readable results. The modern join also supports [live progress records](docs/session-events.md) with `--stream`. Match a final success record and the process exit code, since a peer may fail after a valid intermediate checkpoint. The [Rust terminal monitor](native-addon/MONITOR.md) consumes those records. For an early label choose the legacy command first. The number 47 identifies two incompatible wire formats in 1.4.2 and 1.8.x.

## Measured coverage

Download [the offline report](docs/results.html) and open it directly in a browser. It includes the release names, stage, timing distributions and SHA-256 digests for one measured executable. The modern rows show which Quarry and Node server codecs passed for that wire ID, with coverage gaps and prerelease labels marked. The embedded values are a fixed snapshot, independent of later additions to the client.

| Furthest observed exchange in build `f188a2c` | Stable names | Protocol groups |
| --- | ---: | ---: |
| Play entry with verified control replies | 84 | 53 |
| Early offline login | 7 | 4 |
| Earlier status and first reply, without login | 13 | 9 |

All 1,255 cases passed, including expected refusals, malformed input and interruptions. The separate 162 protocol 39 checks verified first replies and rejection behavior on both loopback families. The 154 separate checks at protocol 47 distinguished the two handshake formats. The Rust sweep passed all 792 checks and saw no answer to any of its 208 authentication challenges. These overlapping studies add no release names or logins. No retail server distribution was installed.

The offline report uses the first full candidate timing run of `f188a2c`. Across five protocols, median Play entry took 433–825 µs. The slowest entry took 5,917 µs on protocol 775. The startup control took 3.384 ms at the median. Peak process resident memory reached 3,144 KiB across 800 measured sessions.

The [direct kit 3 and 4 comparison](docs/packet-ids.md) showed that kit 4 used 1.89–2.06% less scheduled CPU on plain 17-byte frames and 1.95–2.35% less on repeated 2 KiB frames. Irregular 2 KiB and repeated 64 KiB used slightly more. Plain 4 KiB and irregular 64 KiB were inconclusive. At 1,024 rounds, whole-process CPU for streamed output rose 1.05–1.26%. The larger first-echo runs showed no consistent p99 advantage.

The report's 27.3–27.5% reduction in median stream time compares with the build from before output buffering. The earlier [short-frame comparison](docs/buffered-lengths.md) measured `7f2dada` against `0ed7493`. These separate loopback comparisons do not predict Internet latency or frame rates.

The [paced audit](harness/endurance/README.md#match-a-report-to-the-sockets) of `f188a2c` matched all eleven clients to their respective listeners. Seven concurrent sessions verified 14,707 position replies and 14,707 keepalive echoes in about 216 seconds. Four other sessions ended with the expected errors. The highest sampled process RSS was 3,124 KiB. Each of the seven processes had equal median RSS in its first and last sample windows. This finite test does not exclude longer-term growth.

## Review evidence

- [Run the standalone Rust release sweep](docs/release-sweep.md) against the actual command-line client on IPv4 and IPv6
- [Kit 4 verification](docs/kit-4-validation.md) with the binary hashes, results and commands for the current Linux client
- [Earlier protocol 39, Quarry and Node runs](docs/loopback-validation.md) and instructions for fresh recordings
- [Release mapping and exclusions](docs/protocols.md), [early wire formats](docs/legacy.md) and [full entry parsing](docs/play-entry.md)
- [Independent peers](harness/README.md), [supplementary packet schemas](harness/SUPPLEMENT.md) and [early IPv4 and IPv6 checks](harness/legacy/README.md)
- [First-reply checks on protocols 39–78](harness/greeting/README.md)
- [Dual-stack protocol 47 comparison](harness/greeting/PROTOCOL47.md) for the 1.4.2 and 1.8.x handshakes, wrong-mode refusals and authentication stops
- [Second implementation for protocols 776–778](harness/secondary/README.md) and [paced concurrent sessions](harness/endurance/README.md)
- [Per-release provenance](harness/provenance/README.md) with exact label disagreements and packet layout checks
- [Release selection](harness/aliases/README.md), [interruption and recovery](harness/stress/README.md), [session timings](harness/performance/README.md) and [live output timings](harness/performance/STREAM.md)
- [Replay the monitor and observer](harness/monitor/README.md) against the same live data, including expected failures after Play entry
- [Published library server](harness/library-server/README.md) with status, direct joins and negotiated sessions
- [Independent server admission and reconnect](harness/independent-server/README.md) across 24 classic protocol IDs and two address families
- [Decoder CPU, RSS and tail latency](docs/decoder-study.md) across balanced build orders and two session schedules
- [Paired packet workloads](harness/transport-bench/README.md) and [offline kit measurements](harness/bench-kit/README.md)
- [Coverage validation](harness/report/README.md) for the private inputs to the public summary

Each release label is tested by name. Several labels share a packet layout. A loopback exchange verifies only the observed control messages. There are no signed-in sessions, public servers, world simulation, movement input, client rendering, snapshots, beta versions or third-party distribution tests in the result.

## Native extensions and JVM archives

[Native event consumers](native-addon/README.md) can be written against the standalone observer. [The Rust archive inspector](mod-report/README.md) identifies loader declarations, dependencies and transformation requirements without executing code. The [published artifact check](mod-report/published-artifacts.md) covers Fabric Loader, Sodium and OptiFine. None of those unmodified JVM artifacts runs here. Native implementations, source ports and metadata recognition are different outcomes. See the [artifact capability matrix](mod-report/capabilities.md) and the [tested Rust column tracker](native-addon/COLUMNS.md).

## Local verification

```sh
cargo fmt --all -- --check
cargo test --locked --all-targets
cargo clippy --locked --all-targets -- -D warnings
cargo test --release --locked --test local_demo --test stream_parity
(cd native-addon && cargo test --locked --all-targets)
(cd mod-report && cargo test --locked --all-targets)
(cd mod-plan && cargo test --locked --all-targets)
```

The independent test tools have their own dependencies and instructions. They are not shipped with the client. Use the repository’s Python environment with Playwright and Chromium to run `python3 harness/report/check_page.py` from this directory. The test works offline. Pass `--source` and the private aggregate path to check the embedded report byte for byte. Keep raw reports and local test inputs outside Git.
