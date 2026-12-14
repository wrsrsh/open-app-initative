# Supplementary protocol fixtures

Use this after the [independent peer sweep](README.md). The supplemental process runs its own short conversation over loopback TCP, using community packet schemas. The published peer lacks an exact codec for five released IDs. We exercise those five here, and separately check protocol 108 against a release schema. **Keep this report separate from the independent server report.** The tests share a client launcher and some serialization dependencies.

| Wire ID | Scope |
| ---: | --- |
| 4 | [1.7 family schema](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/data/pc/1.7/protocol.json) with a 1.7.2 handshake, undashed UUID, no compression and a position reply. This schema's representative release is 1.7.10. |
| 108 | [Community 1.9.1 definitions](https://github.com/PrismarineJS/minecraft-data/pull/1287). The main sweep uses the library's 1.9.1-pre2 schema with the same wire ID. |
| 485 | [Community 1.14.2 definitions](https://github.com/PrismarineJS/minecraft-data/pull/1287) with 64-bit keepalive. |
| 776 | [26.2 definitions](https://github.com/PrismarineJS/minecraft-data/pull/1344) with session UUID and separate registry phase. |
| 777 | [26.3 definitions](https://github.com/PrismarineJS/minecraft-data/pull/1345) with the newer known-packs request and a position confirmation carrying ID, coordinates and rotation. |
| 778 | [26.4 definitions](https://github.com/PrismarineJS/minecraft-data/pull/1359) with two [login options sequences](https://www.minecraft.net/en-us/article/minecraft-java-edition-26-4). |

Each fixture uses one listener per scenario on `127.0.0.1:0`. Status requires a ping exchange. Both joins negotiate offline login, send a synthetic Play JOIN, require the matching position response, then challenge the client with a fresh signed keepalive. A disconnect run sends a kick after the echo. The newer configuration exchanges send one synthetic pack label and one small registry, with no external resources. These tests check framing and the selected packet layouts. They do not test registry completeness, authenticated accounts, rendering or world simulation.

On 778, the keepalive case activates compression via login completion. The disconnect case also uses the separate apply-options exchange. Both check the acknowledgement under the previous framing before changing the compression state. The schema proposes a native `nullableVarInt` field for previous game mode which the pinned compiler does not provide. The fixture binds that field to a raw VarInt with value zero only. It makes no claim about other values.

## Private setup

Use the directory variables and package installation in [README.md](README.md). For this optional suite the dependency versions are `minecraft-protocol@1.68.0`, `protodef@1.19.0` and `prismarine-nbt@2.8.0`. If npm chose different transitive versions, pin the last two explicitly in the same scratch package with `npm install --ignore-scripts --no-audit --no-fund --save-exact protodef@1.19.0 prismarine-nbt@2.8.0`.

The one-time setup below downloads the six pinned, public metadata files. The runtime reads only local copies. Use a fresh directory. Verify the [checksums and revisions](schema-sources.json) before preparing the inputs, because ProtoDef compiles those inputs into code. The runtime checks them again before compilation. Keep the source files, installed packages and run outputs private.

```sh
schemas=$PWD/checkpoints/interop-peer-schemas
mkdir -p "$schemas"
node - "$harness/schema-sources.json" "$schemas" <<'NODE'
const { readFileSync, writeFileSync } = require('node:fs')
const { createHash } = require('node:crypto')
const { join } = require('node:path')
async function prepare () {
  for (const row of JSON.parse(readFileSync(process.argv[2], 'utf8'))) {
    const response = await fetch(row.source, { redirect: 'error' })
    if (!response.ok) throw new Error('Metadata download failed for ' + row.protocol)
    const file = Buffer.from(await response.arrayBuffer())
    if (createHash('sha256').update(file).digest('hex') !== row.sha256) throw new Error('Checksum mismatch')
    writeFileSync(join(process.argv[3], row.protocol + '.json'), file, { flag: 'wx', mode: 0o600 })
  }
}
prepare().catch(error => { console.error(error.message); process.exitCode = 1 })
NODE
```

## Run locally

```sh
node --test "$harness/schema.test.cjs"
node "$harness/supplement.cjs" --client "$BINARY" --schemas "$schemas" --report "$lab/supplement.json"
```

All six schema rows are required. The report names its scope `supplementary-schema-fixture` and records the exact schema source, digest, client binary digest, packet sequence, response evidence and observed compression boundary. Failures keep their partial traces.

## Optional socket audit on Linux

On a fresh run, trace just creation, binding and connection calls for this process and its local child. This captures no payloads. The same audit works with either harness when run against the trusted Rust executable.

```sh
out=$PWD/checkpoints/interop-peer-traced
mkdir "$out"
strace -f -qq -e trace=socket,bind,listen,connect -o "$out/network.log" \
  node "$harness/supplement.cjs" --client "$BINARY" --schemas "$schemas" --report "$out/report.json"
node "$harness/audit.cjs" "$out/report.json" "$out/network.log"
```

The checker expects a completed passing run, only IPv4 stream sockets, every bind on `127.0.0.1:0` and each connection to the matching loopback port in run order. The audit corroborates these process-level socket calls on the lab host. It does not sandbox an executable.
