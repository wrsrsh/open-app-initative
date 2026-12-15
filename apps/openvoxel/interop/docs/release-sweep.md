# Run every named release on loopback

The standalone Rust peer starts the real Voxel Link executable in a new process for each check. Use an exact release name to isolate one exchange family. Neither a server address nor a numeric protocol is accepted. In particular, `1.4.2` and `1.8.8` both use 47 and require different handshakes.

## From the Linux kit

With a [verified revision 4 kit](../kit/README.md) on Linux x86_64, use
`./demo --check 1.3.1` for six first-reply and status checks, or
`./demo --all` for the full 792. Both run the same Rust peer described below.

## From a trusted build

Use Bash on Linux with both loopback families available and GNU `/usr/bin/sha256sum`. From the client directory, build the two programs offline and compare the executable digest with the trusted build record. For a new local build, record and use its own digest. The checklist below expects that digest in `EXPECTED_SHA256`.

```bash
set -euo pipefail
cargo build --release --locked --offline --bin voxel-link --example release_sweep
client=target/release/voxel-link
peer=target/release/examples/release_sweep
sha256sum "$client" "$peer"
: "${EXPECTED_SHA256:?set the trusted client digest}"
"$peer" "$client" "$EXPECTED_SHA256" 1.3.1
"$peer" "$client" "$EXPECTED_SHA256" 1.4.2
"$peer" "$client" "$EXPECTED_SHA256" 1.8.8
"$peer" "$client" "$EXPECTED_SHA256" --all
```

Add `--json` last for a single machine-readable receipt. A failure exits nonzero, identifies the failing release, address family and operation if known, and emits no partial success record. Use only a trusted local executable in a private directory. Hashes are checked before and after the sweep. This detects mismatches and ordinary file changes but cannot secure a directory writable by an adversary.

## What passes

| Highest stage | Names | Per name on each address family | Checks | Connections |
| --- | ---: | --- | ---: | ---: |
| Early offline login | 7 | Status, explicit offline login with signed echo, refusal of a non-offline token | 42 | 42 |
| First reply only | 13 | Status, complete challenge, disconnect reason | 78 | 78 |
| Play entry | 84 | Status, direct Play, refusal of encryption, Play after automatic detection | 672 | 840 |
| Total | 104 | Each uses both `127.0.0.1` and `::1` | 792 | 960 |

Automatic detection opens a second connection to the same listener. Each of the 336 successful Play sessions must match the entry, position response, keepalive echo and deliberate disconnect. Configuration is included where required. The 14 early echoes are counted separately. The 208 stops are 14 refusals of a non-offline token, 26 observed legacy challenges and 168 refusals of encryption. The legacy challenge and disconnect cases require `response_sent`, `login` and `play` to be false. The peer verifies EOF without another byte for every final exchange.

A case uses a fresh ephemeral port, a two-second client budget and a five-second peer deadline. The peer checks the exact request bytes, packet content and direction, the child's exit status, empty diagnostics, and up to 8 KiB of compact JSON. Durations may vary within budget and must never decrease within a stream. Extra connections, extra records, duplicate keys and wrong JSON types fail review. The printed totals count verified records and accepted sockets.

These synthetic, uncompressed exchanges overlap the [1,255-case matrix](results.html), the [protocol 39 truncation and timeout tests](../harness/greeting/README.md#protocol-39-first-replies) and the [protocol 47 comparison](../harness/greeting/PROTOCOL47.md). Keep those denominators separate. A first reply proves no login. Play entry proves no playable world, input, rendering, online authentication, retail server support or archive execution.

## Audit on Linux

Using the same build variables, create a fresh private directory and trace both the fixture and all child processes. The exported kit does not need Python or strace to run the sweep. The independent reviewer below uses both.

```bash
umask 077
out=$(mktemp -d)
strace -f -qq -e signal=none -e trace=socket,bind,listen,getsockname,connect \
  -o "$out/network.log" "$peer" "$client" "$EXPECTED_SHA256" --all --json > "$out/report.json"
python3 -B kit/sweep.py --sha256 "$EXPECTED_SHA256" \
  --report "$out/report.json" --trace "$out/network.log"
python3 -B -m unittest discover -s kit -p 'test_sweep.py'
```

Expect 1,752 stream sockets, 792 binds to port zero, 792 listens, 792 assigned endpoints and 960 connects. The audit pairs each connect with the preceding listener's address and actual port. It checks process and descriptor identity, including the same client process during automatic detection. It rejects missing, additional and unrecognized calls. The Linux trace format is strict. A trace formatting difference requires review.

## Independent inputs

[The fixture catalogue](../examples/release_sweep/catalog.rs) uses the [legacy peer labels](../harness/legacy/peer.py), [stable codec aliases](../harness/aliases/plans.cjs) and [six pinned schema files](../harness/schema-sources.json). The clientbound IDs are Play login, position, keepalive and disconnect. The serverbound IDs select position and rotation before 107 or teleport confirmation from 107, then echo, Play preferences before 764 and player loaded from 769. A value of 255 means this script does not send the packet. Protocol 108 uses a prerelease codec in the Node data. The [entry vectors](../tests/fixtures/entries.rs) come from the [separate schema serializers](play-entry.md) and are shared with the parser tests. All handshake, framing, login and control checks run in fixture code. Only the Rust unit tests compare that catalogue with the production release table.

To rederive the reviewer's roster pin with the [cached peer dependencies](../harness/README.md), set `NODE_PATH` to their `node_modules` directory. These commands read no client source or output.

```bash
node -e 'console.log(JSON.stringify(require("./harness/aliases/plans.cjs").releases()))' |
python3 -B -c '
import json, sys
sys.path[:0] = ["harness/legacy", "kit"]
from peer import LABELS
from sweep import ROSTER, canonical, sha
rows = [dict(protocol=n, release=s, checks=6, stage="offline_login" if n <= 29 else "first_reply")
        for n, names in LABELS.items() for s in names]
rows.extend(dict(protocol=d["protocol"], release=s, checks=8, stage="play")
            for d in json.load(sys.stdin) for s in d["releases"])
assert len(rows) == 104 and sha(canonical(rows)) == ROSTER
print(ROSTER)
'
```
