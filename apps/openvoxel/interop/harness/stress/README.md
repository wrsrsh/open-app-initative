# Bounded loopback stress checks

These tests run a trusted local `voxel-link` release under controlled packet delivery. They use one IPv4 listener and one client process at a time. Every listener binds explicitly to `127.0.0.1` with port zero. The transfer tests request only that same ephemeral address and fail on any second connection. The fixture does not conduct authentication, send credentials, accept terms or use discovery.

The 53 rows cover the Netty wire IDs in the [protocol table](../../docs/protocols.md). The fixture controls the conversations, timing and socket writes. It uses the [pinned Prismarine codecs](../README.md) for 48 IDs, including the early 108 codec. It reads [checksummed community schemas](../SUPPLEMENT.md) for the other five. ID 4 uses a shared 1.7 family definition. The 778 fixture supplies only a raw zero for previous game mode. Each report identifies the source of every row. Run the independent server harness separately when checking against a complete peer.

## Run a release

Prepare `NODE_PATH` and the six private schema files once using the linked setup instructions. The following commands assume the repository root, a current compiled client, Node.js 22 or newer and an available Linux `strace`. Use a fresh output directory for each attempt. The snapshot keeps the measured binary stable while the main checkout is changing.

```sh
umask 077
export NODE_PATH="$PWD/checkpoints/interop-peer-npm/node_modules"
h=apps/openvoxel/interop/harness
schemas=checkpoints/interop-peer-schemas
out=checkpoints/interop-stress-example
mkdir "$out"
cp apps/openvoxel/interop/target/release/voxel-link "$out/voxel-link"
node --test "$h/stress/stress.test.cjs"
strace -f -qq -e trace=socket,bind,listen,connect -o "$out/network.log" \
  node "$h/stress/run.cjs" --client "$out/voxel-link" --schemas "$schemas" \
    --rounds 96 --report "$out/report.json"
node "$h/audit.cjs" "$out/report.json" "$out/network.log"
sha256sum "$out/voxel-link" "$out/report.json" "$out/network.log"
```

Remove the `strace ... -o "$out/network.log"` prefix to run without tracing. The optional audit accepts a complete passing report and checks that each connection used the listener port recorded for that test. It also checks socket type, bind address and ephemeral port allocation. It observes the traced calls only. Use a trusted executable.

The runner refuses to overwrite a report. It exits 0 on success, 1 after recorded test failures or 2 on a setup error. Reports contain a client SHA-256, dependency versions, socket ports, packet counts by phase and direction, CLI JSON, wall times, case results and independent checks against the final reported pose, counts and decoded bytes.

## Scope and bounds

The default `--suite all` combines 312 network checks and 47 diagnostics. Run either group alone with `--suite network` or `--suite diagnostics`. Diagnostics cover malformed complete frames, Play transfers and absent cookies in configuration and Play. Select specific wire IDs with `--protocol 4,47,764,778`. Only the six representative IDs 4, 47, 340, 764, 775 and 778 have timed stall and short-message probes. Feature-specific probes run where applicable.

* **Stream delivery** splits a multi-byte status length and later payloads over several writes. Login changes the compression threshold, and bursts combine complete packets in one write. Application write boundaries are controlled. The kernel can merge or divide the actual TCP segments.
* **Play traffic** uses signed keepalive boundaries, random values, absolute and relative axes, teleport acknowledgements and pings. The peer waits for each reply before sending the next pair. It checks the available position or teleport ID and verifies every keepalive echo. On 764 and newer it also checks configuration controls, re-enters configuration midway, resets the pose, changes the entity and checks feedback for a zero-size chunk batch.
* **Adverse network** ends TCP one byte short during login and Play. It checks a mismatched status pong, silent login, configuration and Play phases, plus a partial status response delivered one byte every 58 ms. Stalls use a 240 ms client deadline with scheduling tolerance. The outer process watchdog is separate, and being killed never counts as a timeout pass.
* **Refusals** send a synthetic authentication request using inert sentinel bytes and check that the client sends nothing further. Modern scenarios cover requests for encryption, manual acceptance and server transfer. Cookie requests must receive the matching key and an absent value. No real cookies or credentials are used.
* **Complete frames with invalid contents** distinguish a short JOIN, absent disconnect reason, unfinished JSON object, NBT string missing its last byte and a malformed legacy text UUID from a transport EOF. A success response on one of these probes is a failure, even if the CLI exits cleanly.

Each soak uses 8 to 192 control pairs per ID. A regular run defaults to 96 pairs with no intentional idle time. For longer sessions at a lower request rate, use the following instead of the full run. It spaces 192 pairs by 80 ms per selected ID. The aggregate requested pacing across all selected IDs is capped at 60 seconds. Startup, protocol exchanges and tracing take additional time.

```sh
node "$h/stress/run.cjs" --client "$out/voxel-link" --schemas "$schemas" \
  --suite soak --protocol 5,775,778 --rounds 192 --interval-ms 80 \
  --report "$out/paced.json"
```

The tests exercise isolated control exchanges. They do not simulate packet loss in the kernel, contact a public service, verify a real account, load game content or measure throughput on a production server.
