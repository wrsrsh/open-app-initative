# Isolated protocol checks

This Node.js fixture opens one IPv4 loopback listener per check, always on a kernel-assigned TCP port. Use it on an isolated lab machine with a trusted local Rust build. It accepts no hostname, port, server discovery, user credentials or game files. It has no JVM dependency.

[Prismarine's server API](https://github.com/PrismarineJS/node-minecraft-protocol/blob/master/docs/API.md) supplies the packet codecs, offline login, compression and configuration. This directory has no dependency on the Rust client's packet tables. The harness sends the peer library's Play login data, a position, a keepalive and optionally a disconnect. It does not load a world or test a complete game.

## Prepare once

Run from the repository root with Node.js 22 or newer. The npm install needs registry access. All tests after setup use local files and loopback only. Put dependencies, npm cache, the generated lock file and reports under the ignored private scratch directory.

```sh
umask 077
lab=$PWD/checkpoints/interop-peer-npm
harness=apps/openvoxel/interop/harness
mkdir -p "$lab"
(
  cd "$lab"
  export npm_config_cache="$PWD/cache"
  if [ -f package-lock.json ]; then
    npm ci --ignore-scripts --no-audit --no-fund
  else
    echo '{"name":"loopback-interop-peer","version":"0.0.0","private":true}' >package.json
    npm install --ignore-scripts --no-audit --no-fund --save-exact \
      minecraft-protocol@1.68.0 minecraft-data@3.120.0
  fi
)
export NODE_PATH="$lab/node_modules"
```

Keep the generated lock file with the private run if exact transitive resolution matters. Copy it and its package manifest to a fresh scratch directory before repeating setup. With a populated npm cache, add `--offline` to the `npm ci` command. No package, lock, data files or recorded exchanges belong in the application bundle.

## Run

Set `BINARY` to the trusted Rust executable. Use a new filename for each report. The harness will not overwrite an existing report.

```sh
node "$harness/peer.cjs" --list
node --test "$harness/peer.test.cjs"
node "$harness/peer.cjs" --control --report "$lab/reference.json"
node "$harness/peer.cjs" --client "$BINARY" --report "$lab/rust.json"
```

Use `--protocol 5,47,340,764,775` for a subset, `--until keepalive` to select one ending, and `--timeout-ms 7000` for a per-connection timeout in milliseconds. A status check always precedes the joins. With no filters, the harness tests every available protocol with both endings. Each scenario uses a fresh listener, a fresh TCP connection and a separate invocation of the executable, without a shell. The harness waits for both the client result and the server-side socket closure.

* **Status** requires a matching handshake, server description request, response, ping and matching pong.
* **Keepalive** requires offline login as `LabVisitor`, compression on supported versions, the configuration exchange when applicable, Play JOIN and a matching position response. Only then does the server issue a random challenge using that codec's 32-bit, VarInt or signed 64-bit encoding. The peer must decode an exact echo. The two endings use opposite signs, and 64-bit values deliberately exceed the safe integer range of JavaScript numbers.
* **Disconnect** adds a server kick after the verified echo. The client must finish cleanly and report the disconnection.

The executable must exit successfully and print one JSON object. The protocol number, command kind and success flag must match. Status must report the advertised version, player count and capacity. The join result must match the assigned entity, compression threshold, configuration count, position and rotation. It also needs `"joined": true, "teleports": 1, "keepalives": 1` and the expected boolean `disconnected`. The check fails if either side disagrees. A control run uses the library's built-in offline client and records `prismarine-control`. Only `external-client` results exercise the supplied binary. The report includes its SHA-256, Node and peer versions, individual timings, ordered packet names and the random challenge and response as decimal strings. In the trace, `<` means received by the server and `>` means sent by the server. No raw packet bodies are copied into the trace.

## What counts as a version

A row represents one distinct released Java Edition Netty wire protocol number in the pinned peer metadata. Releases sharing an ID are labels for a single wire test. The `advertised` flag distinguishes the peer library's advertised version list from additional usable schemas. The harness requires an exact match between the requested protocol and the codec resolved by name. Protocol 108 has release label 1.9.1 and only the peer's `1.9.1-pre2` codec with that ID. Its report flags `codecIsRelease: false`. Count that as a wire check with a prerelease schema only.

The pinned metadata lists 53 released IDs. Of those, 4 and 485 resolve to different wire IDs. Releases 776, 777 and 778 lack peer codecs. The default sweep reports those five gaps explicitly, and a request for any unavailable ID is an error. There is no result for unsupported IDs, pre-Netty protocols, external servers, authenticated logins or content beyond this exchange.

Independent release-number references include [Gate's wire version table](https://pkg.go.dev/go.minekube.com/gate/pkg/edition/java/proto/version) for 4 and the recent 26.x series, [MC Toolbox](https://mctoolbox.net/minecraft-versions) for 485 and [Basalt's compatibility table](https://basaltmc.org/docs/server/compatibility) for 776–778. A matching number alone cannot establish interoperability.
