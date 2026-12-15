# Replay the native monitor against local peers

This checks what an engineer sees in the [terminal monitor](../../native-addon/MONITOR.md) and the [JSON observer](../../native-addon/README.md) against the same live client output. Each test uses one trusted Rust client and one ephemeral listener at `127.0.0.1`. It uses the existing [stress fixture](../stress/README.md). It accepts no server address, credentials or session files.

## Prepare a private lab

Use Node.js 22 or newer and Rust 1.89 or newer. Commands start at the repository root. The unit tests run offline without any npm packages or compiled binaries.

```sh
umask 077
root=apps/openvoxel/interop
h="$root/harness"
m="$h/monitor"
node --test "$m/monitor.test.cjs"
```

For the live checks, prepare the [peer packages](../README.md#prepare-once) and [six private schema files](../SUPPLEMENT.md#private-setup) once. Keep the npm lock file with your lab. The verified installation used `minecraft-protocol@1.68.0`, `minecraft-data@3.120.0`, `protodef@1.19.0` and `prismarine-nbt@2.8.0`. The runner fetches nothing. It loads packet codecs only after verifying the binaries, installed files, local fixture sources and schema digests.

Build with the locked Rust crates already cached or use trusted executables from a previous build. The following commands use the Cargo manifests' default target directories.

```sh
cargo build --offline --locked --release --manifest-path "$root/Cargo.toml"
cargo build --offline --locked --release --manifest-path "$root/native-addon/Cargo.toml" --bins --examples
export NODE_PATH="$PWD/checkpoints/interop-peer-npm/node_modules"
schemas="$PWD/checkpoints/interop-peer-schemas"
client="$root/target/release/voxel-link"
monitor="$root/native-addon/target/release/examples/monitor"
observer="$root/native-addon/target/release/voxel-native-addon"
node "$m/run.cjs" --inspect-cache
sha256sum "$client" "$monitor" "$observer"
set -- --client "$client" --monitor "$monitor" --observer "$observer" --schemas "$schemas"
```

[The reference digests](pins.json) are the defaults. A new Rust toolchain, checkout or release can produce different executable bytes. Review your build and supply the approved SHA-256 values explicitly for any changed binaries. Use lowercase hex. For example, when all three binaries differ, append these options before running either suite.

```sh
set -- "$@" --client-sha256 "$CLIENT_SHA256" --monitor-sha256 "$MONITOR_SHA256" \
  --observer-sha256 "$OBSERVER_SHA256"
```

Use a single `NODE_PATH` directory. The cache fingerprint covers sorted relative filenames and their file hashes, excluding npm's `.bin` launchers and `.package-lock.json` index. The four directly used packages also have separate digests. The fixture must resolve them inside that cache. If a reviewed transitive dependency update changes the full tree, append `--modules-sha256 "$MODULES_SHA256"` with the approved value from `--inspect-cache`. This leaves every direct package, fixture and schema check in force. Keep the reviewed inputs stable for the entire run. Hashes identify those inputs and do not sandbox executables.

## Run

Choose a fresh directory. Reports are created with mode 0600 and exclusive creation. The first command runs the default smoke suite. The second runs every case under an optional Linux socket trace. For a system without `strace`, run just the `node` line for the full suite and omit the socket audit.

```sh
out="$PWD/checkpoints/monitor-replay-example"
mkdir "$out"
node "$m/run.cjs" "$@" --suite smoke --report "$out/smoke.json"

strace -f -qq -e trace=socket,bind,listen,connect -o "$out/network.log" \
  node "$m/run.cjs" "$@" --suite all --report "$out/all.json"
node "$h/audit.cjs" "$out/all.json" "$out/network.log"
```

The audit checks listener addresses, ephemeral binds and the actual connected ports in the same order as the report. A passing run has `ok: true` and exits 0. A failed exchange or replay exits 1 with the failing stage and a fixed error code. Invalid options, a digest mismatch or an existing report exit 2. The report contains hashes, test identifiers, ephemeral ports and counts. It omits raw telemetry, poses, upstream messages, machine paths and child output. Keep any operating system traces private.

## What passes

| Suite | Protocol IDs | Sessions | Input records | Position replies | Keepalive replies | Expected source failures |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Smoke | 3 | 7 | 41 | 12 | 12 | 4 |
| All | 53 | 86 | 17,230 | 8,518 | 8,518 | 30 |

Smoke uses IDs 5, 775 and 778. The full suite checks all 53 IDs, including the [supplemental layouts](../SUPPLEMENT.md). IDs 5, 775 and 778 additionally run through 4,602, 4,604 and 7,204 live records. The failure matrix covers truncated login, truncated Play, invalid disconnect reason, Play timeout and incomplete Play entry. Eighteen of the 30 expected failures follow successful entry.

Each client pipes its [stream](../../docs/session-events.md) to both native programs. The runner checks every sequence, phase, elapsed interval, cumulative counter, delta, rounded display rate and full-precision observer rate. It verifies that a pose clears on reconfiguration and that the peer received the requested replies. Trace timings and ephemeral ports can vary. The checks measure correctness.

After closing a successful protocol 775 connection, the runner reuses its output in memory. It checks 15 rejected variants, one redacted terminal error and two successful replays on fresh pipes. Validation includes the exact retained prefix, diagnostic line number and exit status. Each test holds just that exchange for comparison, with independent limits of 16,777,216 characters of stdout and 4,096 characters of stderr per program. The suites do not generate the separate one-million-event or 1 GiB parser stress inputs.

## Check native column tracking

The optional [column extension](../../native-addon/COLUMNS.md) receives the same live stream as the monitor and observer. Build it and append both arguments to the setup above, before running either suite.

```sh
cargo build --manifest-path "$root/native-addon/Cargo.toml" --release --locked --offline --example column_interest
columns="$root/native-addon/target/release/examples/column_interest"
sha256sum "$columns"
set -- "$@" --columns "$columns" --columns-sha256 "$COLUMNS_SHA256"
```

Set `COLUMNS_SHA256` to a separately approved digest. Without these options the original monitor plan and report shape remain unchanged. With the options, each source row goes to a third pipe. The checker reconstructs each expected position and rotation from the peer script, compares them with client telemetry, enumerates all 25 columns near the target at radius 2, calculates literal set differences, rejects overlapping or oversized rectangles, and compares the event numbers and exact additions and removals. It checks exit status and the final counts. On the intentional interruptions the extension must fail without a summary. The private report includes only the per-session counts and executable identity for this consumer. The offline corruption suite still exercises the monitor alone.

The Linux run used `--client-sha256 afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d` and `--columns-sha256 f7919cd8afd996de9e4349b8d32f7d389dd5497aaf3f1eeab14920c9da3e900f` with the other default pins. Both smoke checks passed 7/7, with and without column tracking. The full traced run passed 86/86 over 53 wire IDs. It included 56 clean disconnects, 30 expected failures and 86 audited IPv4 loopback connections. All 8,518 positions and 8,518 echoes were checked by the peer. Across the 17,230 stream records the column checker validated 288 deltas adding and removing 2,575 columns each way. Long sessions on 5, 775 and 778 exercised moves across column boundaries. These synthetic cases reuse existing wire formats and add no release mappings.
