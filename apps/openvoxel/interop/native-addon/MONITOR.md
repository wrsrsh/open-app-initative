# Watch a voxel-link session

The monitor reads compact [voxel-link](../src/main.rs) JSON from stdin through the [native observer](README.md). It has no network or control channel. You can replay the included loopback records without a peer.

From `apps/openvoxel/interop/native-addon`, build with the locked crates already cached.

```sh
cargo build --offline --locked --release --example monitor
target/release/examples/monitor < tests/fixtures/loopback.ndjson
```

For a streaming client build and your own isolated peer, set `PORT` to its assigned loopback port. This example uses protocol 775.

```sh
../target/release/voxel-link join "127.0.0.1:$PORT" --protocol 775 --until disconnect --stream |
  target/release/examples/monitor --columns 48
```

## Read the display

- `p` is the protocol ID. `entry` counts Play entries in this session. The number after `#` identifies a stream event. A temporary configuration phase can occur before a later entry.
- `t` is elapsed session time in seconds. `dt` is the current measurement window in microseconds. Short windows can produce large bursts. `final=true` marks the requested checkpoint. Only `phase=disconnected` records a disconnect. Status pings are displayed in milliseconds on their own lines. Keepalive counts do not imply a latency measurement.
- `frames` gives cumulative inbound and outbound counts. `RX/s` and `TX/s` are their interval rates. `decoded_B/s` measures decoded inbound body bytes per second. Compression, when present, is the byte threshold. Wire bandwidth is unknown.
- The `RX` chart shows up to 24 intervals with the newest at right. Each symbol reflects the incoming frame rate over that event interval. Intervals may have different lengths. The first interval begins at the start of the session. Independent `--json` snapshots each begin a fresh chart.

| Symbol | Incoming frames per second |
| --- | --- |
| `?` | No elapsed time. Numeric rates show `n/a`. |
| `.` | Zero |
| `:` | Above zero and below 5 |
| `-` | 5 to under 25 |
| `=` | 25 to under 100 |
| `+` | 100 to under 500 |
| `*` | 500 to under 2,000 |
| `#` | 2,000 to under 8,000 |
| `@` | 8,000 or more |

## Output and error handling

A terminal uses `--columns` or `COLUMNS` with a 48-column fallback. The layout reserves the last column, wraps long fields and accepts widths from 8 to 160. Live updates replace only the previous monitor block. Setting `NO_COLOR` or `TERM=dumb` disables all escape sequences, including cursor movement. Use `--plain` for one record per line. Pipes and files always get this plain format.

The monitor omits entity IDs, positions, packet contents and upstream error details. Unsafe label characters are rejected or displayed as `unlisted`. A source failure following Play leaves the last measured block visible and appends a category and the last successful sequence, for example `SOURCE ERROR category=TimedOut after=#12`. This exits 1 without a fictitious final checkpoint. A source error before entry has no `after` field.

A malformed or incomplete input exits 2. The diagnostic names the rejected line and the failed check. For a premature end it names the next expected line. When a connection ends, open a fresh pipe before reconnecting. Concatenating live sessions is rejected. Successful input exits 0.

The [input limits](README.md#bounds-and-errors) distinguish independent batches from a single live stream. Only the last 24 chart intervals and the prior counters are retained between updates. Each record is flushed immediately. Redirect logs judiciously, since a long session can produce a large plain text file.

Run `cargo test --offline --locked --test monitor` for deterministic checks of measured rates, phase changes, redraw behavior, narrow widths, missing values, control characters, broken pipes, interrupted sessions, record ordering and live data beyond both batch limits.
