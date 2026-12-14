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

The monitor omits entity IDs, positions, packet contents and upstream error details. Unsafe label characters are rejected or displayed as `unlisted`. If a record is malformed or the stream ends early, valid earlier records remain visible and the monitor exits 2. A reported upstream failure exits 1. Successful input exits 0. The observer’s [input limits](README.md#bounds-and-errors) apply.

Run `cargo test --offline --locked --test monitor` for deterministic checks of measured rates, phase changes, redraw behavior, narrow widths, missing values, control characters, broken pipes and incomplete streams.
