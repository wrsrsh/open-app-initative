# Independent Go wire check

This supplementary test runs a trusted native `voxel-link` binary against a small loopback peer. The peer uses [go-mcjava v0.2.9](https://pkg.go.dev/github.com/ezchr/go-mcjava@v0.2.9/wire) for packet framing, compression and primitive field codecs. It imports each version’s packet numbers. This directory supplies the exchange order, the synthetic payloads and the assertions. The Rust client has no Go dependency.

The fixture tests the three releases below on both `[::1]` and `127.0.0.1`. Each session starts one listener on port zero and a single client process. Host names, other addresses and configurable remote endpoints are excluded. The optional trace verifier requires the precise host and port order of every connection.

| Release | Wire | Compression | Position confirmation |
| --- | ---: | --- | --- |
| 26.2 | 776 | Immediately after the threshold | Teleport ID |
| 26.3 | 777 | Immediately after the threshold | ID, coordinates and rotation |
| 26.4 | 778 | After acknowledging login completion or a separate options packet | ID, coordinates and rotation |

Each release and address pair has three exchanges, for a total of 18.

1. **Status** verifies the exact handshake, version, player counts and status request. The peer returns the signed 64-bit ping value unchanged and requires the client's success response.
2. **Keepalive** checks the local login, compression, client settings, empty known-pack response, configuration echo and completion. Play starts with a synthetic entry. The peer requires a correct absolute position response, player-loaded notice, Play pong and exact positive keepalive echo before the client closes.
3. **Disconnect** repeats the login and Play checks with a negative keepalive and a valid text disconnect. On 778 this exchange also verifies the separate options acknowledgement in the previous framing.

The peer uses a threshold of eight bytes. Both compressed and smaller uncompressed frames occur in a session. The Play nonce has a random low part, is odd and exceeds the exact integer range of a double. The Go peer compares it as an integer and records it as decimal text. The final CLI response must agree with the peer’s packet counts, decoded byte count, entity, mode, view and simulation distances, pose and termination condition. A mismatched packet, unread body bytes, unexpected frame after completion, timeout or unsuccessful process fails the exchange.

## One-time source preparation

Use a Linux machine with both loopback families, a local Go toolchain, a POSIX shell and `sha256sum`. This procedure was tested with Go 1.27.4. Use a new private output directory. The only network-dependent preparation below downloads ten source and license files over HTTPS. If the files are already available, skip the download loop and use their directory as the first argument to `build.sh`.

```sh
set -eu
umask 077
h="$PWD/apps/openvoxel/interop/harness/secondary"
out="$PWD/checkpoints/interop-secondary-example"
mkdir "$out"
rev=94e379c4f343923ca9e1b2c854a66db5e5990bb1
while read -r digest file; do
  mkdir -p "$out/lib/$(dirname "$file")"
  curl --proto '=https' --fail --silent --show-error --max-time 30 \
    "https://raw.githubusercontent.com/ezchr/go-mcjava/$rev/$file" \
    -o "$out/lib/$file"
done < "$h/upstream.sha256"
(cd "$out/lib" && sha256sum -c "$h/upstream.sha256")
```

The [pinned MIT release](https://github.com/ezchr/go-mcjava/blob/94e379c4f343923ca9e1b2c854a66db5e5990bb1/LICENSE) includes a required internal helper. Preserve the downloaded license with the local source and any distribution of the built peer. The build imports only that helper, the [wire package](https://github.com/ezchr/go-mcjava/tree/94e379c4f343923ca9e1b2c854a66db5e5990bb1/wire) and the packet-ID declarations for [776](https://github.com/ezchr/go-mcjava/blob/94e379c4f343923ca9e1b2c854a66db5e5990bb1/v776/packetid.go), [777](https://github.com/ezchr/go-mcjava/blob/94e379c4f343923ca9e1b2c854a66db5e5990bb1/v777/packetid.go) and [778](https://github.com/ezchr/go-mcjava/blob/94e379c4f343923ca9e1b2c854a66db5e5990bb1/v778/packetid.go), plus the Go standard library.

## Offline build and run

Set `CLIENT` to the trusted local executable and `EXPECTED_SHA256` to its exact expected lowercase SHA-256 from the build record. The build script creates a fresh private workspace, copies only the listed library files, checks every digest, selects the local module and disables toolchain and module downloads. It runs the Go tests and records the dependency closure in `dependencies.txt`.

```sh
"$h/build.sh" "$out/lib" "$out/build"
"$out/build/secondary" --client "$CLIENT" --sha256 "$EXPECTED_SHA256" \
  --report "$out/report.json"
```

The runner verifies the executable hash before and after the matrix. It creates the report exclusively, and returns a nonzero exit for a failed case. The client deadline is 2.6 seconds per exchange and the outer deadline is four seconds. The complete matrix requires IPv6 and IPv4.

## Optional socket audit

Use these commands in place of the previous two on a fresh output path. This also requires Linux `strace` and Python 3.10 or newer. The verifier reuses the [loopback address parser](../legacy/audit.py).

```sh
strace -f -qq -e signal=none -e trace=socket,bind,listen,connect \
  -o "$out/build-trace.log" "$h/build.sh" "$out/lib" "$out/build"
test ! -s "$out/build-trace.log"
strace -f -qq -e signal=none -e trace=socket,bind,listen,connect \
  -o "$out/network.log" "$out/build/secondary" --client "$CLIENT" \
  --sha256 "$EXPECTED_SHA256" --report "$out/report.json"
python3 -B "$h/verify.py" "$out/report.json" "$out/network.log" > "$out/audit.json"
```

The trace covers the specified socket operations, while the peer checks message contents. The expected run uses 36 stream sockets, 18 ephemeral binds, 18 listens and 18 matching connects. The fixture uses a synthetic registry entry and no game data, authentication, encryption, Java runtime, generators, game server or external service. Its scope ends at the control exchanges. The results do not establish world loading or compatibility with a running public service.
