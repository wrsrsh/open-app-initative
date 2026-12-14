# Paced loopback checks

A test opens seven independent numeric IPv4 loopback sockets for the released
`voxel-link` CLI. Each peer sends 2,101 position and keepalive pairs spaced by
100 ms, targeting 210 seconds plus processing time. Clients have a 250-second
deadline. Four extra short cases check failure handling. Each case has its own
watchdog. Use the outer wall timeout below as well.

## Run on Linux

Start in the interop crate. Use Node 22 or newer and the existing pinned
[peer](../stress/README.md) packages. The runner checks package versions, client hash
and supplemental schema hashes before exercising the client. It never installs
packages or fetches schemas. Supply previously prepared paths for the client,
the peer's `node_modules` and the schema cache. Set `CLIENT_SHA256` to the
expected release digest. Each report path must be new.

```sh
export NODE_PATH="$PEER_MODULES"
node --test harness/endurance/endurance.test.cjs
timeout --kill-after=5s 30s node harness/endurance/run.cjs \
  --client "$CLIENT" --sha256 "$CLIENT_SHA256" --schemas "$SCHEMAS" \
  --smoke --report smoke.json
timeout --kill-after=5s 275s node harness/endurance/run.cjs \
  --client "$CLIENT" --sha256 "$CLIENT_SHA256" --schemas "$SCHEMAS" \
  --report paced.json
node harness/endurance/audit.cjs paced.json
```

Smoke mode uses 41 pairs at 25 ms intervals. Both modes exercise wire numbers
4, 47, 340, 764, 769, 777 and 778 through the [stress peer](../stress/README.md).
The first three exercise fixed 32-bit, VarInt and 64-bit keepalives. The later
formats cover a second configuration and Play entry, pose reset, teleport
confirmation, loaded responses where supported, and chunk feedback.
The [supplemental metadata](../schema-sources.json) for 4 covers the shared
1.7 family. The pinned community schemas for 777 and 778 carry the
[existing codec limits](../schema-wire.cjs).
The tests use synthetic protocol peers. No separate game releases are run.

The peer verifies every echo and the position reply fields supported by that
wire version. The CLI stream must expose the resolved pose even when the
wire reply contains only a teleport ID. The checker enforces contiguous event
numbers, monotone counters and timestamps, correct reset and final markers,
one normal socket close and no trailing reply. The two error scenarios run
on both 47 and 778. A cut frame must produce `UnexpectedEof`. Two partial writes
during a stalled frame must still produce `TimedOut` close to the original
1.8-second deadline. Only the preceding join may report progress.

## Interpret the report

Each successful session stores packet counts, the final snapshot, a raw stdout
digest, and pairs of CLI and reader timestamps in microseconds. Each process
uses its own monotonic origin. Reader gaps include local scheduling and peer
pacing. They do not measure network latency. The audit rechecks counters,
timelines, outcomes and sample summaries from a saved report. It cannot
recreate wire traffic or reconstruct omitted progress fields from hashes.

The runner needs permission to read each child’s Linux procfs entries. It
samples the single-threaded client at connection, every second (100 ms for
smoke), and immediately before disconnect. CPU time comes from the first
`schedstat` field. CPU percentages use one core as 100% and exclude unsampled
startup and shutdown intervals. Peak interval CPU excludes partial intervals
shorter than 50 ms. `smaps_rollup` supplies RSS and anonymous memory, while
`status` supplies the kernel's `VmHWM`. Their accounting can differ. The report
retains both peaks and compares lower-median RSS in the first and last
quarters of samples. This finite observation cannot establish the absence of
leaks or predict memory use across longer sessions.
