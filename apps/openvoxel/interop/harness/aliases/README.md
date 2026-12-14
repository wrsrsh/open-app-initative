# Local release label and automatic detection checks

This runner exercises the external `voxel-link` CLI against loopback packet fixtures. It covers all 84 modern release labels over 53 wire IDs in the [version catalogue](../../docs/protocols.md). It starts **zero release server distributions**. Labels sharing an ID use the same codec. A passing row establishes how this client selected a protocol and responded to a scripted peer. It cannot establish compatibility with every build of server software.

## Run from the repository root

Use the offline dependencies and hash-verified metadata already provisioned for [the peer harness](../peer.cjs). The verified environment used Node.js 26.13.1, `minecraft-protocol` 1.68.0 and `minecraft-data` 3.120.0. The runner accepts only a local client executable with the supplied SHA-256 and the pre-existing schema directory. Set `CLIENT` to a fixed copy of the executable and `EXPECTED_SHA256` to its independently verified digest.

```sh
export NODE_PATH="$PWD/checkpoints/interop-peer-npm/node_modules"
suite=apps/openvoxel/interop/harness/aliases
node --test "$suite/aliases.test.cjs"
node "$suite/run.cjs" --client "$CLIENT" --sha256 "$EXPECTED_SHA256" \
  --schemas checkpoints/interop-peer-schemas \
  --report checkpoints/interop-aliases-run.json
```

Use a fresh report filename for each run. The runner never overwrites a report. Exit code 0 means every check passed. Exit code 1 indicates failed cases in the report. Exit code 2 indicates a setup, integrity or execution failure.

## What the 294 cases cover

| Cases | Mode | Required observations |
| ---: | --- | --- |
| 84 | Explicit | `join --protocol RELEASE` selects the expected wire ID on a single Login connection. |
| 84 | Automatic | `join` omits `--protocol`. A status handshake with ID −1, status request and matching ping/pong precede a separate Login connection. |
| 1 | Control | A status response displays `1.7.2` but advertises ID 778. The Login handshake must use 778. |
| 106 | Refusal | Both selection modes for each of 53 IDs receive a synthetic encryption request. The client must exit with `PermissionDenied` and send zero additional bytes. |
| 2 | Refusal | Protocol 778 must also reject the encrypted-options flag in both modes. |
| 7 | Argument errors | Unlisted or inexact labels must fail before any socket is opened. |
| 10 | Detection errors | Unsupported, missing, mistyped or overflowing IDs, a missing name, malformed or cut status, an incorrect pong and two stalls must fail with the expected classification. |

Each successful Login continues through configuration where applicable, a single Play entry, position acknowledgement, an exact keepalive echo and a checked disconnect. Peer and client frame counts, decoded byte count and final pose must agree. The status and Login connections use a fresh listener per case bound exclusively to `127.0.0.1`. No endpoint, user name or credentials are accepted as inputs.

Both stall cases give the CLI a 550 ms budget. The Login stall consumes 250 ms during status to distinguish a shared deadline from a second full timeout. The runner allows elapsed times from 440 to 715 ms, including process startup. Other cases use a 2400 ms client budget. A separate process timeout and fixture deadline bound cleanup. A killed process never counts as a successful refusal or timeout.

## Evidence and limits

The expected labels come from the pinned npm peer's catalogue and must match `versions --json` before socket tests start. [Six pinned supplemental schemas](../schema-sources.json) cover IDs 4, 108, 485, 776, 777 and 778. ID 4 uses a shared family schema and 108 uses the separately published 1.9.1 schema. The other 47 use the pinned npm codecs. The fixture reuses [the local exchange](../stress/flow.cjs) and [its frame checks](../stress/link.cjs). The [supplemental codec](../schema-wire.cjs) verifies each extra schema's digest before compilation.

The report kind is `voxel-link-release-labels-v1`. The report records the client digest, fixture source hashes, package versions, codec provenance, timestamps and summary counts. Each case gives the mode, scenario, release, fixture protocol, expected result and selected observations. Unrecognized labels use a null protocol. In an automatic case the release is the status display value. The reported advertised ID and observed Login ID distinguish that display value from the actual selection. `ok` means the case met its expectation, including correct failures. Reports omit raw packets, identities, port numbers and credentials. Preflight checks, test file execution and binary hashing do not count as network cases.
