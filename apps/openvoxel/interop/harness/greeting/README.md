# One-reply legacy greeting checks

This independent Python fixture verifies the first request from a trusted local `voxel-link legacy-greeting` process and sends one synthetic reply. It checks that the client closes the connection without answering. A passing challenge means the client recognized a bounded envelope. A passing disconnect means it recognized a refusal. Neither result establishes authentication, key validity, login, Play entry, or interoperability with a historical server.

For the two meanings of 47, see the separate [paired handshake checks](PROTOCOL47.md). That runner exercises both the legacy and modern commands on IPv4 and IPv6.

## Run

Use Python 3.10 or newer on a Unix host with both IPv4 and IPv6 loopback. The runner has no third-party Python dependencies. Set `CLIENT` to the trusted local executable and `EXPECTED_SHA256` to its 64 lowercase hex digits from an independent build record. The runner checks the digest before the first invocation and again after the last one. It executes that binary directly, so use a trusted build. A checksum alone does not isolate executable code.

From the repository root, use a fresh private output directory.

```sh
set -eu
umask 077
h=apps/openvoxel/interop/harness/greeting
out=checkpoints/interop-greeting-example
mkdir "$out"
python3 -B -m unittest discover -s "$h" -v
python3 -B "$h/peer.py" --client "$CLIENT" --sha256 "$EXPECTED_SHA256" \
  --report "$out/report.json"
```

The runner exits with 0 for a complete pass, 1 for recorded failures or 2 for setup errors. Existing reports are never overwritten. Failure to exercise either address family prevents a full pass.

For an additional Linux audit, replace the final invocation above with these two commands. Keep the report and trace from the same run.

```sh
strace -f -qq -e signal=none -e trace=socket,bind,listen,connect \
  -o "$out/network.log" python3 -B "$h/peer.py" \
  --client "$CLIENT" --sha256 "$EXPECTED_SHA256" --report "$out/report.json"
python3 -B "$h/audit.py" --sha256 "$EXPECTED_SHA256" \
  "$out/report.json" "$out/network.log" > "$out/audit.json"
```

The audit compares every row with the fixed plan, checks the order and endpoints of the four traced calls, and records the report and trace digests. It rejects extra calls, mismatched ports, altered results, unknown report fields or unrecognized trace syntax. The expected Linux `strace` format uses leading process IDs, numeric socket descriptors and a single line per call. Socket-call evidence does not capture packet contents. The fixture checks the received bytes and client EOF directly.

## Scope and expected counts

The fixture binds only `127.0.0.1` and `::1`, one listener at a time, with an OS-assigned port. No remote endpoint option exists. Each invocation uses `--protocol`, a synthetic `--name` or the default name, `--json` and `--timeout-ms 1800`. The plan exercises 13 stable release labels and all nine numbers from the [pinned release catalog](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/data/pc/common/protocolVersions.json#L5722-L6026). These numbers are 39, 47, 49, 51, 60, 61, 73, 74 and 78. The legacy number 47 denotes 1.4.2. Selector coverage does not prove that a reply uniquely identifies a release.

| Checked outcome | Per family | Both families |
| --- | ---: | ---: |
| Complete challenge | 27 | 54 |
| Complete disconnect | 25 | 50 |
| Invalid packet, text or length | 38 | 76 |
| Incomplete reply | 39 | 78 |
| Absolute deadline exceeded | 2 | 4 |
| Earlier unsupported release | 5 | 10 |
| Invalid argument | 6 | 12 |
| **Total** | **142** | **284** |

Each family should make 131 client connections. The 11 local rejections per family must leave the listener untouched. For every complete reply or malformed field the peer keeps its write side open while checking for client EOF. For truncations it closes just its write side and still checks for zero further client bytes. The fixtures split replies across multiple writes, which TCP may combine. Two delayed cases per family send an incomplete field in four writes separated by 350 ms. The 1,400–2,450 ms observation window permits scheduling and timer rounding around the 1,800 ms deadline while detecting a fresh timeout after the final byte.

## Protocol 39 first replies

Use `--suite protocol-39` on **both** commands for an independent run. Omitting the option selects the 284-case baseline. The two plans have different report kinds. Only the baseline belongs in the [1,255-case report](../report/README.md).

```sh
set -eu
umask 077
h=apps/openvoxel/interop/harness/greeting
out=$(mktemp -d "$PWD/checkpoints/greeting-39.XXXXXXXX")
strace -f -qq -e signal=none -e trace=socket,bind,listen,connect \
  -o "$out/network.log" python3 -B "$h/peer.py" --suite protocol-39 \
  --client "$CLIENT" --sha256 "$EXPECTED_SHA256" --report "$out/report.json"
python3 -B "$h/audit.py" --suite protocol-39 --sha256 "$EXPECTED_SHA256" \
  "$out/report.json" "$out/network.log" > "$out/audit.json"
```

Each of `1.3.1`, `1.3.2` and `39` runs 27 cases on each address family. The peer sends a 14-byte synthetic challenge, a seven-byte disconnect containing a UTF-16 surrogate pair, and each of their 21 proper prefixes. Two further challenges use a dash or an empty server ID. Two slow replies leave the server ID or disconnect reason incomplete under the same 1,800 ms total budget as the baseline.

On the Linux build with SHA-256 `afc04ddc5e340a9df7ec6845a16d51b35d57fce9ca91d173ec8070111fffa54d`, all 162 cases passed. The audit matched 81 connections per family, 126 expected EOF errors and 12 timeouts. The peer saw the slow connections close after 1,825–1,853 ms from the start of its writes. All 24 complete envelopes produced literal false values for `response_sent`, `login` and `play`. The focused report retains these three booleans for independent review. The peer observed client EOF with no extra bytes while its own write side remained open. This is first-reply evidence only. The [7f2dada rerun](../../docs/buffered-lengths.md#protocol-receipts) reproduced all 162 outcomes and the separate 284-case baseline with the new binary.

## Wire and privacy boundaries

The archived #mcdevs wiki.vg [2012 packet table](https://wikivg.booky.dev/index.php?oldid=678&title=Protocol), [2013 packet table](https://wikivg.booky.dev/index.php?oldid=795&title=Protocol) and [protocol history](https://wikivg.booky.dev/Protocol_History#2012-08-01) describe this pre-Netty handshake. The client sends one unframed `0x02` request with a protocol byte, name, unbracketed numeric host and big-endian 32-bit port. The [historical data types](https://wikivg.booky.dev/index.php?oldid=6855&title=Data_types) count UTF-16BE code units for strings. Byte arrays use byte counts. The [contemporary challenge description](https://wikivg.booky.dev/index.php?oldid=7113&title=Protocol_Encryption) describes a four-byte verification field.

The local profile accepts a `0xFD` challenge with 0–20 printable ASCII ID units including spaces, 1–4,096 opaque key bytes and four token bytes, or a `0xFF` disconnect with 0–256 valid UTF-16 units. These are parser limits for this test. All ID variants, including an empty ID and a dash, have the same stop condition. The data is generated locally and contains no real key, account, credential or challenge. The fixture neither performs cryptography nor relays any exchange.

The client must print exactly one bounded JSON line and leave stderr empty. Success requires the expected protocol, reply and timing, with `login`, `play` and `response_sent` all false. Error kinds and fixed diagnostic text are checked before discarding that text. The report contains only approved metadata, sizes, timing and comparison results. It excludes raw requests, responses, IDs, placeholder keys, tokens, reasons and child output.
