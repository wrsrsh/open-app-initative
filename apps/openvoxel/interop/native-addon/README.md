# Native session analyzer

This optional Rust program summarizes [voxel-link](../src/main.rs) telemetry from standard input. It has no sockets, transport controls, renderer, JVM, dynamic module loader or archive reader. It cannot run Fabric mods, Sodium or OptiFine. An analyzer is an ordinary, separately compiled Rust program that reads a one-way data stream.

The [column interest example](COLUMNS.md) consumes a live session and reports changes in the nearby set of chunk columns. It runs as a separate, read-only Rust process.

## Try the recorded sessions

Use Rust 1.89 or newer and start in `apps/openvoxel/interop/native-addon`. The offline commands require the locked crates to be in Cargo’s local cache.

```sh
cargo build --locked --offline --bins --examples
target/debug/voxel-native-addon < tests/fixtures/loopback.ndjson
target/debug/examples/traffic < tests/fixtures/loopback.ndjson
```

The [six input records](tests/fixtures/loopback.ndjson) are the Rust client results from actual loopback checks for protocols 5 and 775. Each group contains a status ping, a join through a keepalive, and an independent join through disconnect. The [peer harness](../harness/README.md) validated each exchange on IPv4 loopback. The fixture keeps the compact client objects and omits peer traces, addresses, ports and random challenges. The recorded binary’s SHA-256 was `9b32820791cff36aabcfd745cc7a1dc9683338cbfbe4d4394753248a21678fff`. Timings are specific to this run.

To observe the parent client's release map without making a connection, build `voxel-link` first and pipe the compact output into this tool.

```sh
cargo build --locked --offline --manifest-path ../Cargo.toml
../target/debug/voxel-link versions --json | target/debug/voxel-native-addon
```

The same pipe accepts `status ... --json`, `join ... --json` and, with a streaming client build, `join ... --stream`. Use only a trusted local test peer for connected commands. Only the parent client talks to the peer. The analyzer processes the records as they arrive and flushes each result.

## Data contract

Use one UTF-8 JSON object per line. A final newline is optional. Compact `--json` snapshots can be concatenated as independent measurements. Pretty-printed documents spanning lines are rejected. An absent schema marker on a snapshot means the original voxel-link format. The only explicit `schema_version` accepted is 1.

| Input | Analysis version 1 |
| --- | --- |
| `versions` | Protocol mappings and count of distinct release labels. Repeated labels or protocol IDs are rejected. |
| `status` | Protocol, advertised version, mapping flag, nullable player counts and ping in microseconds and milliseconds. |
| `join` | Protocol, event, play state, disconnect, compression threshold, elapsed microseconds, cumulative counters, measured interval and last position and rotation. |
| `ok: false` | An `upstream_error` row with the error category. Original error messages stay private. |

Every output row includes `analysis_version: 1` and a one-based `line`. The analyzer projects selected fields only. Server-provided release labels, position and orientation can still be private. Check the output before sharing it.

A live input is **one session per pipe**. Each event uses the full cumulative join payload, explicit `schema_version: 1`, a `sequence` starting at 1, an `event` token and a boolean `final`. A successful stream finishes with a final event. As described in the [client event contract](../docs/session-events.md), a failed session can end with a single unsequenced `ok: false` record after interim measurements. The observer emits this as `upstream_error` and rejects subsequent input. Use a new pipe for each connection. The session protocol must stay fixed. Sequence numbers must advance by one. Time and every counter must be nondecreasing. A reconfiguration can temporarily set `joined` to false after a Play entry. A final snapshot marks completion of observation. The separate `disconnected` flag records an actual disconnect.

### Interpret an interval

The first interval spans the start of the measured session to its first event. Subsequent intervals subtract the preceding snapshot. Independent snapshots each start at zero. Frame rates use the respective inbound and outbound frame deltas divided by elapsed seconds. Decoded bytes count inbound packet bodies after decoding. This measures decoding throughput. Wire bandwidth is unknown. No ping or packet-loss estimate is inferred from keepalives. Zero elapsed time gives null rates. No inbound frames gives a null mean body size. Exact integer counters remain in `totals` and `interval.delta` even when floating-point rates are rounded.

Position must contain three finite numbers. Rotation must contain two finite values representable in the source client's 32-bit format. Before a recorded position update, `last_pose` is null. Live reconfiguration and Play re-entry clear the observed pose even when the cumulative teleport count is positive. A new position measurement at the origin is valid. A standalone snapshot lacks per-entry history and can only indicate whether the connection ever recorded a position.

### Bounds and errors

Every line is limited to 64 KiB including its separator. The first validated record determines the remaining budget.

| Input | Total input | Record limit |
| --- | --- | --- |
| Independent snapshots | 8 MiB | 4,096 records including errors |
| One sequenced live session | 1 GiB | 1,000,000 successful events plus at most one source failure |

The live event ceiling follows the [client session packet budget](../src/session.rs). Login consumes at least one inbound frame before the first event, and each Play packet emits at most one event. The byte limit includes the initial line and any source failure. The observer processes one bounded line at a time and retains the prior counter state. A consumer that stores every output row needs additional space. Catalogs are capped at 512 protocols and 64 releases per protocol.

A malformed row stops processing. Already emitted rows are retained. A validation error identifies the rejected line without including the source text. For a live pipeline, check the process exit status and final event before treating the data as complete.

| Exit | Meaning |
| --- | --- |
| 0 | All records were processed. |
| 1 | The source reported at least one upstream failure. |
| 2 | Invalid arguments, malformed or truncated input, a bound exceeded or I/O failure. |

## Write an independent analyzer

[The traffic example](examples/traffic.rs) is a complete executable. To build your own, add a local path dependency on `voxel-native-addon`, pass a buffered input and a callback to [`consume`](src/lib.rs), then match on `record.observation`. Each callback receives a shared reference to a validated record. Return an I/O error to stop the pipeline. The returned outcome includes the input and upstream error counts.

An independent executable has its normal operating-system permissions. Review its code and run it with appropriate permissions. The callback API provides no sandbox or remote control over the client.

## Verify

```sh
cargo fmt --all -- --check
cargo clippy --all-targets --offline --locked -- -D warnings
cargo test --all-targets --offline --locked
```

[Tests](tests/observer.rs) replay the genuine client records through the compiled program. Synthetic cases cover incomplete and reordered streams, reconfiguration, counter resets, unsupported schemas, malformed values, huge inputs, zero-duration intervals, short reads and output failures. They make no network connections.

### Verification record

The offline replay on obl checked all 144 client records from the same saved loopback run across 48 protocol IDs. It compared the reported protocol, version and ping for each status, then the cumulative counters, pose, disconnect flag and decoded-byte rate for each join. The example produced 96 join summaries, including 48 disconnects. The six checked-in records provide a smaller reproducible subset.

The separate `versions --json` pipe preserved the source binary’s 53 mappings and 84 release labels. The mapping count includes protocols outside that loopback run. That saved peer report supplies independent snapshots only.

A separate live check used the [stress fixtures](../harness/stress/README.md) with client SHA-256 `2f5dc9000c25262de7ed263f439ec140830f93738bb9ced995b1333f7f130da1`. Each client’s `--stream` output went directly to the monitor, then the captured records were replayed through the JSON analyzer. A socket audit checked 86 sequential IPv4 loopback connections.

| Scenario | Sessions | Observations |
| --- | ---: | --- |
| Six position and keepalive pairs on each of 53 protocol IDs | 53 | 772 events, matching the peer’s final counters |
| Truncated login, truncated Play, short Play entry, invalid disconnect reason and Play timeout | 30 | 30 source errors, including 18 after entry |
| Long exchanges on protocols 5, 775 and 778 | 3 | 4,602, 4,604 and 7,204 events respectively, all through disconnect |

The monitor’s displayed rates were checked against the elapsed time and counter changes for each interval. The analyzer’s pose was checked across configuration and re-entry. Separate offline generated inputs covered the one-million-event and 1 GiB limits. The limit checks exercised only local parsing.
