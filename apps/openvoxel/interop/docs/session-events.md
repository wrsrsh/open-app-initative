# Session events

Use `voxel-link join` with `--stream` for a synchronous observer. It writes one compact JSON record per line. Using `--json` instead produces only the final summary. Standard input is unused. The transport accepts only a numeric loopback address and a nonzero port. A local profile must contain 1–16 ASCII letters, digits or underscores. An invalid profile stops the join before any TCP connection, including automatic status detection.

```sh
./target/release/voxel-link join 127.0.0.1:25565 \
  --protocol auto --until disconnect --timeout-ms 60000 --stream
```

This example requires a private test peer that explicitly accepts a local profile. It stops if the server requests authentication or a transfer, requests agreement to server rules, sends invalid control data, exceeds the budgets or closes without the selected checkpoint.

## Reading the output

The first successful event is a validated Play entry. Sessions can contain multiple entries if a server sends the client back to configuration. The sequence starts at one and advances by exactly one per successful event. A successful invocation emits exactly one record with `final: true`, on the requested event. An error may follow valid interim snapshots. Check the exit status, the final flag and the error record before reporting completion.

| Event | When emitted |
| --- | --- |
| `join` | The complete entry has been parsed, including the layout for the negotiated protocol. |
| `position` | The client sent the version-appropriate confirmation or legacy position reply. |
| `keepalive` | A challenge of the expected width was echoed after joining. |
| `configuration` | The peer requested a return to configuration and the exchange completed. The previous entity and position were cleared. |
| `disconnect` | A valid disconnect reason arrived after a successful entry, when that ending was requested. |

Each snapshot includes `schema_version` 1, `kind` join, `sequence`, `event`, `ok`, `final`, `protocol`, `joined`, `disconnected`, `entity`, `game_mode`, `hardcore`, `dimension`, `view_distance`, `simulation_distance`, `compression`, `position` and `rotation`. A missing numeric dimension or distance is represented by null. In some versions the dimension is described by a name or a whole registry. The observer discards that data. Before the first position after an entry the pose defaults to zero. A subsequent configuration clears it again.

* `joins`, `configurations`, `teleports`, `keepalives`, `frames_in`, `frames_out` and `decoded_bytes` are cumulative for the connection. Intervening frames such as pings still count. The byte count includes inbound packet IDs and payloads after decompression. It excludes TCP headers and framing.
* `session_us` counts monotonic microseconds since starting the login connection. It includes connection setup, time waiting for the server and any time spent writing prior snapshots. Automatic status detection occurs earlier on a separate socket. Per-event elapsed time is the difference between adjacent values.
* The server can reconfigure a session. While `joined` is false the previous entity and entry fields are null. Do not infer world movement by comparing poses across entries.
* Neither text from the disconnect reason nor player identifiers, raw server packets, cookies or account credentials are printed in event records. The entity number is a server-assigned integer within a session.

A receipt means the client completed its own write. Use the [peer harness](../harness/README.md) for evidence that the server read an exact reply. The client neither simulates a world nor displays one.

## Native consumers

The [Rust observer example](../native-addon/README.md) accepts this stream without a Java runtime. Rust callers can use `voxel_link::session::observe` directly and provide a synchronous callback. Successful callbacks retain no borrowed packet data. Returning an error drops the session. Keep the callback brief, consume stdout promptly and bound all external buffering.
