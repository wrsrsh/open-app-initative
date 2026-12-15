# Independent server admission and reconnect

For the [current 7f2dada run](../../docs/buffered-lengths.md#protocol-receipts), use the [combined replay commands](../../docs/loopback-validation.md#repeat-with-the-private-lab-inputs) with the new client digest. The standalone example below retains its historical pin.

This check runs the Rust `voxel-link` client against the Python [Quarry 1.9.6 release](https://pypi.org/project/quarry/1.9.6/) on a private Linux machine. It exercises real server capacity, roster cleanup and a second admission on the same listener. The default selection covers three releases for which Quarry ships explicit packet tables.

| Wire ID | Release | Position acknowledgement | Keepalive |
| ---: | --- | --- | --- |
| 4 | 1.7.5 | Position, stance and angles | Signed 32-bit |
| 108 | 1.9.1 | Teleport ID | Signed VarInt |
| 485 | 1.14.2 | Teleport ID | Signed 64-bit |

Quarry's published `ServerFactory` runs in its own `online_mode = False` mode with one player slot. [Twisted's TCP listener](https://docs.twisted.org/en/stable/api/twisted.internet.interfaces.IReactorTCP.html#listenTCP) binds to port zero on `127.0.0.1` or `::1`. No account, discovery, JVM, external endpoint or gameplay is involved. This test adds no Rust dependencies.

## Prepare a private lab

Use CPython 3.14 on Linux x86-64 with pip and `strace`. The pure Python unit tests can run without third-party packages. Start in the repository root with `CLIENT` pointing to a trusted release executable. The runner’s older default client SHA-256 is `8f684c8342a0951184ae8a6004ab166fddaf39cc91df696c8516476e281fbf68`. For a different reviewed build supply its approved `--client-sha256 HEX`.

```sh
set -eu
umask 077
d=apps/openvoxel/interop/harness/independent-server
lab=$(mktemp -d "$PWD/checkpoints/quarry.XXXXXXXX")
archive="$lab/quarry-1.9.6.tar.gz"
python3 -B -m unittest discover -s "$d"
```

The following one-time provisioning step needs PyPI access. To stay offline, provide the verified release archive and the 20 pinned wheels in `$lab/wheels` from an existing private cache and skip the download block.

```sh
curl --fail --silent --show-error --proto '=https' \
  https://files.pythonhosted.org/packages/1e/d9/d04b8d6368964c2881915d1546d2c23aa649063f9d57cb1f20a9eac13148/quarry-1.9.6.tar.gz \
  -o "$archive"
python3 -m pip --disable-pip-version-check download --no-cache-dir \
  --only-binary=:all: --require-hashes --dest "$lab/wheels" -r "$d/wheels.txt"
```

Verify and install the dependency wheels into a new, dedicated directory. No source build, package installation into the checkout or system interpreter modification is needed.

```sh
echo "8ea9fac650f35f2eec475d567caa5c4fadd47edecf06ee2df1453475d6d3f9ae  $archive" | sha256sum -c -
python3 -m pip --disable-pip-version-check install --no-index --no-cache-dir \
  --only-binary=:all: --require-hashes --no-compile --find-links "$lab/wheels" \
  --target "$lab/site" -r "$d/wheels.txt"
```

The runner verifies the executable, installed package files, Quarry archive and selected source tree before importing dependencies. It skips launcher scripts and installation metadata when hashing the wheels' installed code. The temporary import directory contains unmodified Python modules and packet CSVs. Optional data packs, keys, client and proxy modules stay in the archive. The release's setup script never runs. `-I -S -B` isolates imports and prevents bytecode writes. Use trusted, stable local files throughout.

## Run offline

```sh
# Reviewed decoder build from 0ed7493. Use the trusted digest for your build.
expected=afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d
for suite in focus all
do
  base="$lab/$suite"
  timeout 150s strace -f -qq -e trace=socket,bind,listen,connect \
    -o "$base.trace" python3 -I -S -B "$d/run.py" --client "$CLIENT" \
    --client-sha256 "$expected" --archive "$archive" --site "$lab/site" \
    --suite "$suite" --report "$base.json"
  python3 -I -S -B "$d/verify.py" --client-sha256 "$expected" \
    "$base.json" "$base.trace" > "$base.audit.json"
  cat "$base.audit.json"
done
```

Use the same independently trusted client digest for the runner and the verifier. Without the option the verifier checks the format of the recorded digest but has no external value to compare it to. A successful run requires exit zero and `ok: true` in both reports. Use new paths on every run. The runner creates a private report exclusively and stops at the first failed lifecycle. Keep reports, traces, wheels, binaries and the source archive private. The audit rechecks the receipts and uses the [existing trace parser](../legacy/audit.py) to match every socket, ephemeral bind, listen and connect to the ordered plan. Each executable must already be trusted. The post-run audit is not a sandbox.

Both families run by default. Use `--ipv4-only` to request a smaller, explicitly labelled matrix if IPv6 is unavailable. The Python process blocks outbound dials and non-loopback binds. Only the local Rust children connect. A child has a 5.5-second protocol timeout and each lifecycle has a seven-second supervisory deadline. At most one listener and two client processes are active at once.

## What a passing lifecycle means

1. An initial status report and exact ping/pong show zero players and one slot.
2. The primary dummy client joins. Quarry processes the handshake, version, admission, offline profile, framing, compression, login success and Play transition. The application hook sends a synthetic Play entry and position only after the library completes its join callback. The server verifies settings, coordinates or teleport ID and the first signed keepalive reply.
3. A concurrent status request shows the occupied slot. A different dummy profile receives Quarry's native capacity rejection. The client must exit 1 with an explicit login rejection. The original player must remain registered.
4. The primary client acknowledges another position and the opposite signed endpoint. Quarry sends its normal disconnect and removes the player.
5. The first profile reconnects, verifies a new position, responds to a keepalive and stops at that checkpoint. A final status exchange shows an empty roster. The listener closes before the next release.

The application supplies Play fields using Quarry's serializers, schedules challenges on its ticker and verifies exact replies. The library selects packet IDs, serializes the frames and handles the server lifecycle. IDs 47 and newer use an eight-byte threshold to exercise both compressed bodies and short controls. Earlier versions use plain framing. The report compares both directional frame counts and decoded bytes with the CLI, and records status and Play observations. The expected capacity error is reduced to a code and a match flag.

| Selection | Listeners | Client connections | Status pongs | Accepted joins | Capacity refusals | Reconnects | Pose and echo pairs |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Focus, both families | 6 | 36 | 18 | 12 | 6 | 6 | 18 |
| All, both families | 48 | 288 | 144 | 96 | 48 | 48 | 144 |

The decoder recheck with the explicit hash above passed all six focus lifecycles and all 48 full lifecycles, with exactly the counts shown. The trace matched all 288 connections on the full run. The verifier rejected the earlier Linux kit digest when applied to the same report. The focus cases also appear in the full selection.

The full selection includes all 24 Quarry release tables from 1.7.5 through 1.15.2 with the classic Play entry format. It uses explicit protocol numbers. It makes no claim about automatic version discovery, later registry and configuration phases, authenticated sessions, world data or rendering. The [separate Go fixture](../secondary/README.md) covers the newer 776–778 layouts.
