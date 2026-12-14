# Early wire checks

Run a trusted local `voxel-link` executable against short-lived synthetic TCP peers. The runner uses only the Python standard library. It contains fixed byte expectations and release labels, and checks the executable’s advertised legacy catalogue against them before opening the first listener. It does not import Rust code or build its plan from the CLI response.

The peer opens one listener at a time on `127.0.0.1` or `::1`, with the operating system choosing the port. Each CLI invocation gets that numeric address, one explicit release or wire number, a 1,500 ms deadline and JSON output. There is no account access, discovery, remote service, runtime download, JVM, game content or mod loading. A successful login check stops after a receipt or its immediate keepalive. It does not establish Play entry.

## Run

Use Python 3.10 or later from the repository root. Set `CLIENT` to a trusted local executable and `EXPECTED_SHA256` to its expected 64-digit lowercase digest from the build record. The runner verifies that digest before executing the client and again at completion. The sample commands use a new private output directory.

```sh
set -eu
umask 077
h=apps/openvoxel/interop/harness/legacy
out=checkpoints/interop-early-example
mkdir "$out"
python3 -B -m unittest discover -s "$h" -v
"$h/peer.py" --client "$CLIENT" --sha256 "$EXPECTED_SHA256" \
  --report "$out/report.json"
```

The runner refuses to replace an existing report. It returns 0 after a passing run, 1 for recorded case failures and 2 for setup errors. The report identifies the client and Python version, includes expected release metadata and lists the actual CLI results and successful byte comparisons. Server messages include the number of writes used. TCP may combine writes into a single read. An unavailable IPv6 loopback is recorded as skipped. A failure after IPv6 testing starts is an error.

## Optional Linux trace

For a separate system-call audit, use the following in place of the last command above. It requires `strace`. Keep all three files from the same run.

```sh
strace -f -qq -e trace=socket,bind,listen,connect -o "$out/network.log" \
  "$h/peer.py" --client "$CLIENT" --sha256 "$EXPECTED_SHA256" \
    --report "$out/report.json"
python3 -B "$h/audit.py" "$out/report.json" "$out/network.log" > "$out/audit.json"
EARLY_RESULTS="$out" python3 -B -m unittest discover -s "$h" -v
```

The audit requires a complete passing report and the exact expected sequence of TCP sockets, loopback binds on port zero, listeners and connections to the recorded ports. It rejects any other socket, including a failed extra socket attempt. On a host that attempts and fails IPv6 setup the strict trace can therefore fail even if the runner reports an IPv6 skip. The audit checks only the specified system calls. The byte comparisons come from the peer. Use only a trusted executable. The audit does not sandbox the client.

## Coverage

Each available address family runs 69 cases in sequence. Each case starts a fresh CLI process. The additional `versions --json` check has no listener.

| Cases | What the peer checks |
| ---: | --- |
| 20 | Every early stable label and the exact short, extended or host-bearing server-list request. Replies include colored text and a non-BMP character |
| 7 | Every supported login label. Exact handshake, login request, complete login reply and signed negative 32-bit keepalive echo |
| 7 | Every supported login label receiving an unexpected synthetic challenge |
| 12 | Positive signed limit, no following packet and a one-byte-short login receipt for each login number |
| 4 | A one-byte-short immediate keepalive for each login number |
| 12 | A plus sign, empty string or padded minus sign in the handshake for each login number |
| 6 | A truncated reply and invalid UTF-16 for each status format |
| 1 | A response advertising a different number and version from the request |

The login labels are 1.0.0 on 22, 1.1 on 23, 1.2.1–1.2.3 on 28 and 1.2.4–1.2.5 on 29. Label tests use a 16-character synthetic name. Numeric checks use a single character. For all 19 refused challenges per family the server keeps its write side open. The client must close first, with a nonzero exit, the explicit unsupported-offline response and zero extra bytes. Only the exact single hyphen starts an offline exchange.

The [historical notes and stable version table](../../docs/legacy.md) give the release inventory, request families and source links. The [pinned 1.2.5 packet table](https://github.com/lucasrgt/Worldline/blob/a0c952374a10d6e00d4921b615033995f8c5fe38/docs/reference/mc-1.2.5.md) describes the two strings, 32-bit mode and dimension and three trailing bytes in the 1.2 login layout. The test explicitly checks the client's `default` placeholder for its second string. Some historical examples leave that placeholder empty. These results describe compatibility with the documented fixture, without testing a historical server implementation.
