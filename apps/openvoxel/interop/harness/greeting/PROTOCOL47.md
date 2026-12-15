# Two wire formats for protocol 47

The same number identifies an unframed 1.4.2 greeting and a framed 1.8.x login. The operation selects the family. This independent Python peer checks the installed Rust executable over both loopback families, including every 1.8.x label in the stable catalog. It uses no release server, account, private key, JVM or game files.

## Run and audit

From `apps/openvoxel/interop`, use Bash on Linux with both loopback families available, Python 3.10 or newer, GNU timeout and strace. Supply a trusted executable and the SHA-256 from its reviewed build record. Keep the new directory private. The run checks the executable before and after the test. The second command audits the socket trace separately.

```bash
set -euo pipefail
umask 077
: "${CLIENT:?Path to the trusted voxel-link executable}"
: "${EXPECTED_SHA256:?Trusted SHA-256 for that build}"
out=$(mktemp -d ../../../checkpoints/protocol-47.XXXXXXXX)
printf 'Evidence directory %s\n' "$out"
p=harness/greeting/protocol47.py
python3 -B -m unittest discover -s harness/greeting -v
timeout 60s strace -f -qq -e signal=none -e trace=socket,bind,listen,connect \
  -o "$out/network.log" python3 -B "$p" --client "$CLIENT" \
  --sha256 "$EXPECTED_SHA256" --report "$out/report.json"
python3 -B "$p" --trace "$out/network.log" --sha256 "$EXPECTED_SHA256" \
  --report "$out/report.json" > "$out/audit.json"
cat "$out/audit.json"
```

Exit 0 means a complete pass. Exit 1 means the fixture recorded a failed check. Exit 2 means setup or audit failure. The runner refuses an existing report. Always use a fresh directory for the trace and audit as well.

## What the peer compares

Each case binds a fresh listener to `127.0.0.1` or `::1` on a kernel-assigned port. The default local profile is fixed. Each initial request must match the independent vector byte for byte. The report records one SHA-256 over the received bytes, then one over those same bytes with only the verified port field zeroed. The second digest must agree across selectors of the same family, phase and address. The [fixed vectors](test_protocol47.py) include both families at port 25565.

| Command | First bytes on IPv4 | First bytes on IPv6 | Port field |
| --- | --- | --- | --- |
| `legacy-greeting` with 47 or 1.4.2 | `02 2f 00 0a` | `02 2f 00 0a` | Four bytes after two UTF-16BE strings |
| `legacy-status` with 47 or 1.4.2 | `fe 01` | `fe 01` | Absent |
| `join` with 47 or a 1.8.x name | `0f 00 2f 09` | `09 00 2f 03` | Two bytes before intent 2 |
| `status` with 47 or a 1.8.x name | `0f 00 2f 09` | `09 00 2f 03` | Two bytes before intent 1 |

The legacy peer sends a complete synthetic challenge with a dash identifier or an explicit disconnect. All three flags must be false and the peer must observe EOF with no additional byte. Legacy login is unsupported for this wire number.

The framed peer checks the login start independently. For admission it sends success, Play entry, a position, a signed keepalive and a disconnect. It verifies the exact client settings, position reply and keepalive echo, plus the final JSON record and EOF. For an authentication request it requires `PermissionDenied` and zero further bytes. Automatic joins first complete a framed status exchange with an exact ping echo. That status deliberately displays `1.4.2` while advertising 47. The second connection must still use modern framing. Each invocation has one 1,800 ms client budget and a 5 s fixture deadline.

## Expected counts

| Scenario | Per address | Both addresses |
| --- | ---: | ---: |
| Legacy challenges and disconnects | 4 | 8 |
| Legacy and modern explicit status | 13 | 26 |
| Modern Play entry through disconnect | 12 | 24 |
| Modern authentication stops | 12 | 24 |
| Incompatible release names | 32 | 64 |
| Unsupported legacy login | 2 | 4 |
| Invalid profile with numeric or automatic selection | 2 | 4 |
| **Total** | **77** | **154** |

The 72 local refusals create no client sockets. Four automatic joins require two connections each, giving 86 verified connections in all. The auditor expects exactly 240 socket calls, 154 binds, 154 listens and 86 connects, with the expected families, destinations and order. The peer checks packet bytes and closure directly. The trace records socket operations only. No raw packet, profile, status nonce, authentication payload or peer reason is copied to the report.

This focused suite stays separate from the [284 greeting cases and 162 protocol 39 cases](README.md) and the 1,255-case primary matrix. A first reply still gives no evidence of login. A modern Play entry verifies control messages only.
