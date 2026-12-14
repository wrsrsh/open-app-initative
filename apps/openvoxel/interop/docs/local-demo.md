# One-command loopback demo

Run this from `apps/openvoxel/interop` with the Rust toolchain and the crate's locked dependencies already cached.

```sh
cargo run --quiet --locked --offline --release --example local_peer
```

The example binds a fresh `127.0.0.1` port for each of three short sessions, starts the Rust observer in the same process and exits after the peer checks the final replies. It needs no external address, running server, credentials, Java, game content or additional crates. The client and peer share the crate's packet framing and release table. This is a reproducible local check of message handling. For an independent implementation of the peer, see [the separate schema fixtures](../harness/README.md).

## Read the summary

The default command writes one JSON object. Success means exit code zero, `kind: "local-demo"`, `synthetic: true`, `client_events_checked: true` and `ok: true`. Each item in `sessions` contains the release label, protocol number, observed event sequence, final position, frame counts and reply counts checked by the peer.

| Release | Wire ID | Position response | Exact position and keepalive replies |
| --- | ---: | --- | --- |
| 1.8.8 | 47 | Position, rotation and ground flag | 2 each |
| 1.20.4 | 765 | Teleport ID | 3 each |
| 26.4 | 778 | Teleport ID, position and rotation | 3 each |

All three scripts send absolute coordinates followed by relative offsets on all five axes. The newer two also restart configuration, enter with a new entity and send another relative position. The previous position must be cleared before that last offset. The scripts use plain framing on 47, immediate compression after setup on 765 and compression after the login acknowledgement on 778. The two newer scripts use a 16-byte compression threshold and signed 64-bit keepalives.

The peer compares packet IDs and complete payloads for the scripted replies. A pose change or a wrong keepalive with the right byte count fails. The client observer independently supplies event order, positions, counters, connection state and the final flag. The combined run compares these deterministic values at every checkpoint. The summary omits variable elapsed times and source ports.

## Watch the real CLI stream

Build both executables, then start one listener in the same directory.

```sh
cargo build --quiet --locked --offline --release --bin voxel-link --example local_peer
target/release/examples/local_peer --listen 26.4
```

The first JSON line contains `kind: "local-peer-ready"`, the loopback address and a `command` field with the correct port and protocol. In another terminal in the same directory, use that command with the local binary. For example, replace `PORT` below with the actual printed port.

```sh
target/release/voxel-link join 127.0.0.1:PORT --protocol 26.4 --until disconnect --stream
```

The listener also accepts `--listen 1.8.8` and `--listen 1.20.4`. Use the matching explicit protocol, default test profile and disconnect checkpoint. Automatic detection opens a status connection before Login. This one-shot listener accepts only one Login connection. The listener allows 30 seconds to connect and four seconds for the exchange after accepting. Each partial read or write spends the same session budget.

Read the [CLI progress stream](session-events.md) as newline-delimited JSON. The first event is `join`. On the two newer formats, `configuration` clears the entity and pose before the second `join`. The final successful event is `disconnect` with `final: true`. Verify both process exit codes. The listener reports `kind: "local-peer"` on success and `client_events_checked: false` because a separate process owns the event stream. Its confirmation covers the bytes it actually received.

## Recheck the example

```sh
cargo test --locked --offline --release --test local_demo
```

The [integration test](../tests/local_demo.rs) starts the real CLI for each release. It checks every event's sequence, final flag and monotonic time, the pose reset and the peer's frame counts. Separate cases reject unsupported arguments and altered replies. The example uses only synthetic protocol fields and a bounded exchange. It performs no world simulation, authentication or add-on execution.
