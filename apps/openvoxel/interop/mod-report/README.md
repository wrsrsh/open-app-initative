# OpenVoxel mod report

Use this standalone Rust command to inspect local ZIP or JAR metadata before deciding what to port. OpenVoxel’s native tools do not embed a JVM, Fabric Loader or the game's class transformation runtime. **A JVM mod cannot run here unmodified.** The command does not load mods, execute entrypoints, start a server, extract members to disk or contact any service.

## Run locally

Use Rust 1.89 or newer with Cargo. Start in `apps/openvoxel/interop/mod-report`. The build uses this folder’s lockfile. Offline builds need its crates already available in your Cargo cache.

```sh
cargo build --offline --locked --release
target/release/voxel-mod-report --help
target/release/voxel-mod-report ./my-mod.jar ./second.zip
target/release/voxel-mod-report --json --output ./compatibility.json ./my-mod.jar
target/release/voxel-mod-report --output ./compatibility.txt -- ./-leading-dash.jar
```

Pass 1–16 regular files in the order you want them reported. The command reads a file as ZIP content regardless of its extension. It does not follow an input symlink or recursively scan directories. Without `--output` it writes to stdout. With `--output` or `-o` it creates a **new** file and refuses to replace an existing file or link. On Unix a new report has owner-only permissions. If your disk fills during writing, remove any incomplete new report before retrying.

Reports contain supplied paths and untrusted identifiers, version ranges and class names. Keep them private until you have reviewed their contents. An inspection cannot verify a signature, establish provenance, prove safety, establish binary compatibility or certify a mod as runnable.

| Exit | Meaning |
| --- | --- |
| 0 | Every archive was inspected. An `unsupported` compatibility result is expected for JVM mods. |
| 1 | At least one input was rejected. A complete report still includes all other inputs. |
| 2 | The arguments or output request failed. Read stderr. |

## Read a report

The sample uses a [synthetic Fabric declaration](tests/evidence/fabric.mod.json), a [small Mixin declaration](tests/evidence/lantern.mixins.json) and an empty member named `sample/Lantern.class`. The tests construct this archive in a temporary directory and check both the [text report](tests/evidence/report.txt) and [JSON report](tests/evidence/report.json) byte for byte. No game files are required.

Evening Lantern declares the client environment, a client entrypoint and one client Mixin. Its `suggests` entry mentions Sodium. The expected product hint list is empty because the suggestion alone identifies no installed product. `inspected` records a successful metadata read. `unsupported` records the mismatch with this native runtime.

The JSON document uses `report_version: 1`. Its summary separates inspected, rejected, unsupported and undetermined counts. `repeated_fabric_ids` lists primary IDs or aliases claimed by multiple supplied inputs, without picking a winner. Entries under `archives` keep input order.

| Per-input field | Interpretation |
| --- | --- |
| `status` | `inspected`, `invalid`, `ambiguous`, `limit_exceeded`, `unsupported_format` or `read_error`. |
| `compatibility` | `unsupported` for Fabric declarations, JVM class paths or JAR launch and Mixin hooks. `undetermined` when no direct requirement was found. `not_assessed` on rejected inputs. |
| `reasons` | Human-readable findings, including missing references and limitations. |
| `evidence` | Selected metadata and counts. Rejected inputs have `null` evidence so partial results are never presented as trusted. |

## What is checked

- A root `fabric.mod.json` is read using the [Fabric v1 fields](https://docs.fabricmc.net/develop/loader/fabric-mod-json) and the [Fabric specification](https://wiki.fabricmc.net/documentation:fabric_mod_json_spec). The report includes ID, name, version, environment, aliases, entrypoints, language adapters, nested JAR references, the access widener and Mixins. The scanner requires schema 1 and a lowercase Fabric ID. A missing schema denotes legacy metadata outside this profile. It does not enforce field order or validate every optional property.
- Dependency keys stay separate. `depends` records requirements, `recommends` and `suggests` report softer relationships, and `conflicts` and `breaks` describe incompatibilities. A string stays intact and alternative strings stay in an array. The scanner never resolves versions or fetches dependencies.
- [Fabric Loader](https://docs.fabricmc.net/develop/loader/) uses entrypoints and class transformation. For each Fabric Mixin reference this report records the path, side and presence. Referenced JSON configurations can provide package, plugin and common, client and server counts. Other extensions are only checked for presence. Nested JARs and access wideners remain unopened.
- The [JAR specification](https://docs.oracle.com/en/java/javase/21/docs/specs/jar/jar.html) defines manifest sections and folded headers. Only selected main-section fields are reported, including launch, transform and Mixin headers. [JVM class files](https://docs.oracle.com/javase/specs/jvms/se21/html/jvms-4.html) are counted by the `.class` suffix. Neither the contents nor the bytecode version are inferred.
- [Sodium’s official project](https://github.com/CaffeineMC/sodium) describes a client renderer and supported mod loaders. [OptiFine’s overview](https://optifine.net/home) and [FAQ](https://optifine.net/faq) describe graphical features and game class changes. These explain the runtime mismatch. The path rules below are local heuristics. Neither publisher guarantees their uniqueness or stability.

| Product hint | Evidence used |
| --- | --- |
| Fabric Loader | Exact Fabric ID `fabricloader` or a `Main-Class` in `net.fabricmc.loader.impl.launch.`. A dependency or alias alone does not qualify. |
| Sodium | Exact Fabric ID `sodium`, matching implementation title, classes under `net/caffeinemc/mods/sodium/` or `me/jellysquid/mods/sodium/`, or a root `sodium.mixins.json` or `sodium-fabric.mixins.json`. |
| OptiFine | Exact Fabric ID `optifine`, matching implementation title, a class under `net/optifine/` or `optifine/`, or a corresponding namespace in a JAR launch header. |

Filenames supplied on the command line, dependency mentions, aliases and resource-pack folders never identify a product. An archive can carry more than one product hint. The report leaves that uncertainty visible.

## Deliberate limits

The reader implements a conservative subset of the [ZIP specification](https://pkware.cachefly.net/webdocs/casestudies/APPNOTE.TXT). It supports single-disk ZIP32 with stored or raw DEFLATE members, UTF-8 names and optional data descriptors. It rejects ZIP64, encryption, noncanonical paths, duplicate names or JSON keys, unsupported compression, conflicting local and central records, alternative Unicode names, overlapping ranges, unexplained gaps and ambiguous end records. Some archives accepted by a general ZIP tool will therefore be refused.

| Per archive | Ceiling |
| --- | --- |
| File size and entry count | 256 MiB and 16,384 entries |
| Central directory and local header budgets | 8 MiB each |
| Member path | 1,024 UTF-8 bytes, 64 components |
| Extra fields and per-member comments | 4 KiB each |
| Selected metadata | 128 KiB per member, 512 KiB total, charging the larger of stored and decoded sizes |
| Fabric declaration counts | 256 dependencies, 32 alternatives per range, 256 entrypoints, 256 aliases, 256 language adapters, 32 Mixin configs, 64 nested JAR references |
| JAR main section and Mixin lists | 256 headers, 4 KiB per selected value and 1,024 names per Mixin side |

The decoder checks stream completion, exact sizes and CRC-32 only for the metadata it inspects. The ZIP tail and record headers are scanned in bounded buffers. Other payloads are skipped by offset. No path supplied inside an archive is used as a filesystem destination.

## Published artifacts

The [three-archive check](published-artifacts.md) records the measured input hashes, local process trace result, runtime requirements and limits of each assessment. It includes no mod code. The [capability matrix](capabilities.md) compares the actual declarations with the native interfaces and the tested extension.

## Reproduce the checks

```sh
cargo fmt --all -- --check
cargo clippy --offline --locked --all-targets -- -D warnings
cargo test --offline --locked --all-targets
cargo test --offline --locked --test cli documented_text_and_json_match_the_binary_byte_for_byte
```

[Integration tests](tests/cli.rs) run the built Rust command. [The fixture builder](tests/support/mod.rs) writes only synthetic archives. Cases include signed and unsigned data descriptors, repeated keys, case aliases, truncated prefixes, misleading compression sizes, CRC errors, mixed batches, malformed paths, non-clobbering output and opaque class and nested JAR placeholders. The temporary directories are removed after each test.
