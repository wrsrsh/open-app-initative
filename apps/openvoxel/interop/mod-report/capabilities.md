# Capability matrix for the inspected artifacts

**None of these three archives runs in Voxel Link.** The inspection and planning tools are offline Rust executables. The native example below consumes telemetry in a separate process. It contains no code, resources or classes from an archive.

The [input hashes and download provenance](published-artifacts.md#reproduce-the-check) identify the exact files. We rechecked the three SHA-256 values and repeated inspection on 15 December 2026. The report matched the prior inspection byte for byte. The [kit 4 replay](../docs/kit-4-validation.md#concurrent-sessions-and-native-tools) on 16 December also matched all four inspection reports and all four plans. The artifacts target different releases. Combining their top-level declarations below is only a dependency query.

| Input and observed declarations | What works now | What an original native extension could provide | What prevents unmodified execution |
| --- | --- | --- | --- |
| Fabric Loader 0.16.14 · 713 class entries, one nested JAR and a server launcher | Identify `fabricloader`, read its version and evaluate incoming numeric requirements | A Rust tool can check a native extension's own event and version requirements, report missing providers and invoke a compiled handler for each supported event. The observer already exposes a read-only callback. | The launcher needs Java class loading and a host application. Java entrypoints and class transformations require the expected execution environment and target classes. |
| Sodium 0.8.15 for Fabric 1.21.1 · 788 class entries, client and pre-launch entrypoints, two Mixin configurations with 85 and 5 client entries, one plugin, an access widener and six nested JARs | Identify the client scope, seven requirements, 30 `breaks` predicates, transformation declarations and the `indium` alias | **Tested** proximity tracking for a candidate chunk cache. A separate native renderer would need terrain, mesh, visibility and graphics interfaces before it could use those candidates. | Voxel Link has no JVM, Fabric initialization hooks, Mixin target classes, access transformation support or host rendering engine. |
| OptiFine 26.3 HD U K3 · 1,645 class entries, one nested JAR, installer and launch tweak headers, no Fabric descriptor | Identify the launcher and tweak requirements from the manifest and namespace hints | A standalone tool can track connection timing, packet throughput and distance-based cache changes. Shaders, textures and visual quality options need an independent graphics host and original assets. | The installer and tweak are Java classes. The native protocol client supplies neither their launch environment nor the game and renderer classes they expect. |

The native ideas are design options. No source port or feature equivalence is claimed. Adding a JVM to execute the supplied bytecode would violate the zero-Java constraint. A native library alone cannot satisfy the expected class identities, loader hooks and rendering interfaces. No C++ dependency was needed.

## What the planner found

The [planner](../mod-plan/README.md) only counts IDs declared in the supplied top-level inputs. Its comparisons do not search the system, resolve nested archives or contact a package service. These are the seven client requirements in the Sodium declaration.

| Required ID | Requested versions | Result with all three declarations |
| --- | --- | --- |
| `fabricloader` | `>=0.16.0` | One matching declaration at 0.16.14 |
| `minecraft` | `1.21` or `1.21.1` | Missing |
| `fabric-block-view-api-v2` | `*` | Missing |
| `fabric-renderer-api-v1` | `*` | Missing |
| `fabric-rendering-data-attachment-v1` | `*` | Missing |
| `fabric-rendering-fluids-v1` | `>=2.0.0` | Missing |
| `fabric-resource-loader-v0` | `*` | Missing |

Five nested filenames resemble those API IDs. A filename supplies no verified provider. The scanner left nested contents unopened. Sodium alone had seven missing required checks. Including Fabric Loader reduced that count to six. None of the 30 negative predicates had an active matching provider. Fabric Loader and OptiFine each contributed zero dependency predicates in this format. Both still require unsupported runtime services.

## Tested native feature

The [column interest extension](../native-addon/COLUMNS.md) at [732d3aa](https://github.com/wrsrsh/open-app-initative/commit/732d3aa56bfc0e4ee858e213ca8f09bc38fd2d3e) converts confirmed poses into rectangular additions and removals for a fixed-radius set of columns. It sends nothing to the server. It resets at reconfiguration, re-entry and disconnect. No world or renderer participates.

The [independent check](../harness/monitor/README.md#check-native-column-tracking) at [5a6d0a1](https://github.com/wrsrsh/open-app-initative/commit/5a6d0a1c5a4a0ed678ec0331c0d19d22035328db) compared the peer's intended poses with the client's stream and computed exact column sets from scratch. The 86 loopback cases passed on 53 wire IDs with 56 normal endings and 30 deliberate interruptions. All 8,518 positions, 8,518 echoes and 288 column deltas matched. There were 2,575 additions and 2,575 removals. A separate Rust peer checked three more examples of the same formats. The checks provide no evidence about FPS, rendering, archive execution or playability.

## Reproduce the archive check

Run in Bash from the client directory on Linux with `ARTIFACTS` set to an absolute private directory holding the three previously verified files. The tools never receive an instruction to execute an archive.

```bash
set -euo pipefail
umask 077
out=$(mktemp -d "$PWD/../../../checkpoints/inspection.XXXXXXXX")
for tool in mod-report mod-plan; do
  (cd "$tool" && cargo build --release --locked --offline)
done
inspector="$PWD/mod-report/target/release/voxel-mod-report"
planner="$PWD/mod-plan/target/release/voxel-mod-plan"
sha256sum "$inspector" "$planner"
cd "$ARTIFACTS"
sha256sum -c - <<'SUM'
95d41c19e42d39fa54977432d2b075685116dfe8924cf1cb3de37518aca1df1a  OptiFine_26.3_HD_U_K3.jar
9ed7b7f4197153ad97d71b4b9cd9148989e8f0c600934b035ce45f3ef003efc0  fabric-loader-0.16.14.jar
242208ce6717cc0e1a6b5ea0b920d5db8f44daeefa5b6983b7db2b5905a803f9  sodium-fabric-0.8.15+mc1.21.1.jar
SUM
inspect() {
 local label="$1"; shift
 strace -f -qq -e trace=%process,%network -o "$out/$label-inspect.trace" "$inspector" --json --output "$out/$label.json" "$@"
 strace -f -qq -e trace=%process,%network -o "$out/$label-plan.trace" "$planner" --json --output "$out/$label-plan.json" -- "$out/$label.json"
}
jars=(OptiFine_26.3_HD_U_K3.jar fabric-loader-0.16.14.jar 'sodium-fabric-0.8.15+mc1.21.1.jar')
inspect all "${jars[@]}"
inspect optifine "${jars[0]}"
inspect fabric "${jars[1]}"
inspect sodium "${jars[2]}"
cd "$out"
sha256sum *.json
```

Check each trace for one successful execution of the named tool, a zero exit and no other process or network calls. All eight processes passed that check. Four inspection and four planning commands succeeded. In the combined report all three inputs were inspected and classified as unsupported. There were zero rejected and zero undetermined inputs.

| Linux executable or private output | SHA-256 |
| --- | --- |
| `voxel-mod-report` | `21e56b12c40c822c3a4e37f007ac4b79765abe37bdded10e42144bc418ef572d` |
| `voxel-mod-plan` | `9b1482963c74ad3804599a9991e0c15784366c088b415e2478cd5fe5190e5b5e` |
| `all.json` | `63aa7a0ac799fe24461c04b145326a6c293a6bcaf80e508c8a1d0457b7d0c916` |
| `all-plan.json` | `60ac8caf342430915c6f4a92697c6e69cbf0c54494abf999a967246b8914169c` |

The report digest depends on the input names and order shown. A digest identifies the measured bytes. It does not certify an archive or a proposed port.
