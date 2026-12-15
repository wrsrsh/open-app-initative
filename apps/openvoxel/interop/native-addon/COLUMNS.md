# Track nearby chunk columns

`column_interest` is an original Rust extension. It reads one [live client stream](../docs/session-events.md) on stdin and writes incremental changes to a square of nearby 16 × 16 columns. This can drive an offline cache simulation. It cannot fetch terrain, determine visibility, draw a frame or change a server's view distance.

## Try it

From `apps/openvoxel/interop`, build the three independent executables and start the synthetic [local peer](../docs/local-demo.md).

```sh
cargo build --release --locked --offline --bin voxel-link --example local_peer
cargo build --manifest-path native-addon/Cargo.toml --release --locked --offline --example column_interest
target/release/examples/local_peer --listen 26.4
```

In another Bash shell in the same directory, replace `PORT` with the port printed by that listener.

```bash
set -euo pipefail
target/release/voxel-link join 127.0.0.1:PORT --protocol 26.4 --until disconnect --stream |
  native-addon/target/release/examples/column_interest --radius 2
```

Use a fresh listener for each session. Check both pipeline exits and the peer receipt. With radius 2 the first confirmed pose in this demo adds 25 columns. The next position stays in the same column. Reconfiguration clears those columns, a new pose adds 25 again and disconnect removes them. The first and last output records are shown below. The intermediate deltas have been omitted.

```jsonl
{"kind":"column_delta","sequence":2,"remove":[],"add":[[-2,-3,3,2]]}
{"kind":"column_summary","protocol":778,"radius":2,"events":10,"positions":3,"changes":4,"added":50,"removed":50}
```

## Apply the output

* Choose an integer radius from 0 through 32. Radius 0 tracks just the current column. The square contains at most 4,225 columns. The extension does not infer a radius from the server.
* Start empty. A delta carries the source event sequence. Apply `remove` first, then `add`. A rectangle `[x0, z0, x1, z1]` includes x0 and z0 and excludes x1 and z1. Deltas reveal approximate locations. Keep them private.
* Coordinates use mathematical floor, so blocks just west of x = 0 are in column −1. Center coordinates must fit signed 32-bit column indices. The outer edges use 64-bit integers. Only position events set the center. A join, configuration or disconnect clears the previous square. A keepalive and a repeated column produce no output.
* Equal-sized squares differ by at most two strips in each direction. A diagonal move assigns the corner to one strip. Separated squares cost one removal and one addition regardless of the distance. Geometry work and retained state take constant space and time per event.
* The summary appears only after a sequenced stream ends in a final disconnect and reaches EOF. Counts include repeated entries and removals on reset. Earlier changes are provisional. If either process fails or the summary is missing, discard the state. Exit 1 covers a source failure, malformed or incomplete stream, out-of-range center or output failure. Exit 2 indicates bad options. The [observer input limits](README.md#bounds-and-errors) apply.

## Verification

```sh
cd native-addon
cargo fmt --all -- --check
cargo test --locked --offline --all-targets
cargo clippy --locked --offline --all-targets -- -D warnings
cargo test --locked --offline --release --example column_interest
```

The geometry test compares every strip to explicit set subtraction for 2,205 moves. Other tests cover rejection outside numeric limits, a real origin, re-entry, diagonal moves, incomplete input and malformed streams. The three-process Linux check used the following SHA-256 digests. Both client and peer pairs produced the same deltas and verified reply counts with the same extension.

| Executable | SHA-256 |
| --- | --- |
| `voxel-link` · 0ed7493 | `afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d` |
| `local_peer` · 0ed7493 | `d774dfb35a7fbd1ab6ff53c51f2cb257cdb978b996b6f993406de21776080823` |
| `voxel-link` · 7f2dada | `c4f043824f26d0ebf4589b49acba6641d59f568c6641018217019380281d0ca7` |
| `local_peer` · 7f2dada | `5300c035359cfa63d006f3d7f91470f9e92f1dd022575773bb886cee85552f9d` |
| `column_interest` | `f7919cd8afd996de9e4349b8d32f7d389dd5497aaf3f1eeab14920c9da3e900f` |

| Release | Events | Position replies | Echoes | Deltas | Columns added / removed |
| --- | ---: | ---: | ---: | ---: | ---: |
| 1.8.8 | 6 | 2 | 2 | 2 | 25 / 25 |
| 1.20.4 | 10 | 3 | 3 | 4 | 50 / 50 |
| 26.4 | 10 | 3 | 3 | 4 | 50 / 50 |

The peer verified the replies and final socket close. The extension rejected five bad argument lists and three invalid input streams. Process traces showed three loopback connections and no sockets from the extension. The peer shares framing code with the client. No mod archive participates in this pipeline.
