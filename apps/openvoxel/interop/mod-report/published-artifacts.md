# Inspecting three published JVM artifacts

The Linux release of `voxel-mod-report` inspected three separate downloads on 14 December 2026. **All three were readable. All three require runtime facilities absent from the native Rust tools.** The three examples target different releases. They were never treated as a modpack. The [capability matrix](capabilities.md) records the later offline dependency checks and an original native example.

| Published artifact | Top-level entries ending in `.class` | Evidence from the inspected file | Consequence |
| --- | ---: | --- | --- |
| [Fabric Loader 0.16.14](https://maven.fabricmc.net/net/fabricmc/fabric-loader/0.16.14/) | 713 | Fabric ID `fabricloader`, one nested archive, a server launcher in the JAR manifest | An ID and version can be read. Bootstrapping a Java launch environment, discovering and transforming target classes, then invoking mod entrypoints are separate tasks. The native client implements none of them. |
| [Sodium 0.8.15 for Fabric 1.21.1](https://modrinth.com/mod/sodium/version/P6SEPTir) | 788 | Two entrypoints, two Mixin configurations and six nested archives. The client declaration depends on Fabric Loader 0.16.0 or newer, Minecraft 1.21 or 1.21.1 and five Fabric APIs. | Reading its configuration cannot supply the rendering engine classes or apply those transformations. A native renderer would be a separate implementation. |
| [OptiFine 26.3 HD U K3](https://optifine.net/adloadx?f=OptiFine_26.3_HD_U_K3.jar) | 1,645 | One nested archive. The manifest identifies a Java installer and a launch tweak class. No Fabric declaration was present. | The native client does not provide the launch environment, game classes or renderer that the tweak targets. A Fabric manifest reader cannot initialize it. |

These counts refer to names in the outer archive. Opaque members and nested archives were left unopened. A matching path, identifier or manifest string is evidence of a declaration, never a signature or proof that a class can execute.

## Reproduce the check

Use the [inspector build instructions](README.md#run-locally). Supply your own local copies in a private working directory. No archive or extracted code is included here.

```sh
voxel-mod-report --json --output inspection.json \
  OptiFine_26.3_HD_U_K3.jar fabric-loader-0.16.14.jar \
  'sodium-fabric-0.8.15+mc1.21.1.jar'
```

The check expected three inspected, three unsupported, zero rejected and zero undetermined. Exit zero means the inspection completed. It does not indicate that a mod loaded. In a separate process trace with child following enabled, the only execution event was the inspector itself. No socket, bind, listen or connect call was observed during inspection. The downloads were separate from that trace.

| Input | SHA-256 used for this run |
| --- | --- |
| Fabric Loader | `9ed7b7f4197153ad97d71b4b9cd9148989e8f0c600934b035ce45f3ef003efc0` |
| Sodium | `242208ce6717cc0e1a6b5ea0b920d5db8f44daeefa5b6983b7db2b5905a803f9` |
| OptiFine | `95d41c19e42d39fa54977432d2b075685116dfe8924cf1cb3de37518aca1df1a` |

The Fabric Maven SHA-512 and the Modrinth file SHA-512 matched the downloads. The OptiFine digest is a local measurement of the publisher's mirror download. There was no separate publisher checksum in this check.

## What compatibility would require

- **Inspection** reads declarations and explains unavailable runtime services. It works on these three files without starting Java.
- **A source port** would implement selected, permitted functionality against native interfaces. No port of any of these artifacts is included.
- **A native replacement** can implement a useful capability independently, such as measuring an original renderer or consuming a stream of protocol events. The [native analyzer](../native-addon/) uses the latter approach. JVM extensions cannot register themselves through it.
- **Running the original files** would require a compatible bytecode runtime and the expected host, class, loader and transformation interfaces. Merely linking a C++ or Rust library cannot supply these interfaces. The inspector accepts no option to execute a JAR.

For context, see the [Fabric Loader architecture](https://docs.fabricmc.net/develop/loader/), [Sodium project](https://github.com/CaffeineMC/sodium), [OptiFine FAQ](https://optifine.net/faq) and [JAR manifest specification](https://docs.oracle.com/en/java/javase/21/docs/specs/jar/jar.html).
