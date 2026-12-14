# Play packet IDs by release

[versions.rs](../src/versions.rs) indexes 84 stable Java Edition labels from 1.7.2 to 26.4, grouped into 53 wire protocol numbers. The table covers fifteen Play packet types. It contains integer IDs, release names and explicit absences. It has no runtime dependencies or network access.

A lookup establishes the packet numbers only. Successful session negotiation, a supported payload codec and interoperability with a running server each require separate evidence. The table tests use no running server.

## Looking up a release

- `by_version("1.20.4")` returns protocol 765. `by_number(765)` returns the same row, with both 1.20.3 and 1.20.4 in `releases`.
- Both lookups are exact. Unlisted releases, snapshots, pre-releases, release candidates, version ranges, formatted display strings and unrelated editions have no fallback. The [historical 1.7.3 pre-release](https://minecraft.wiki/w/Java_Edition_1.7.3) is excluded. The [26.4 release](https://www.minecraft.net/en-us/article/minecraft-java-edition-26-4) is the newest stable release verified on 2026-12-14.
- Always choose a state and a direction before interpreting a packet number. In Play on 1.8, both keep-alive directions use ID zero. From 1.9, teleport confirmation has ID zero. An absent optional packet is `None`.
- `with_releases` groups exact matches across these fifteen IDs. The wire numbers remain distinct. Payloads can differ even for a matching ID. For example, [26.3](https://www.minecraft.net/en-us/article/minecraft-java-edition-26-3) keeps the teleport confirmation ID from [26.2](https://www.minecraft.net/en-us/article/minecraft-java-edition-26-2) and [adds position and rotation to that response](https://github.com/PrismarineJS/minecraft-data/pull/1345).

## Reading the fields

Every entry below is in Play. Clientbound means server to client. Serverbound means client to server. The metadata names distinguish the two movement directions, the Play ping and pong pair, and reconfiguration controls from similarly named packets in other phases.

| Direction | Rust field | Prismarine mapping | First listed release with this packet |
| --- | --- | --- | --- |
| Clientbound | `join` | `login` | 1.7.2 |
| Clientbound | `keep_alive` | `keep_alive` | 1.7.2 |
| Clientbound | `disconnect` | `kick_disconnect` | 1.7.2 |
| Clientbound | `position` | `position` | 1.7.2 |
| Clientbound | `ping` | `ping` | 1.17 |
| Clientbound | `start_configuration` | `start_configuration` | 1.20.2 |
| Clientbound | `chunk_batch_finished` | `chunk_batch_finished` | 1.20.2 |
| Serverbound | `send_keep_alive` | `keep_alive` | 1.7.2 |
| Serverbound | `move_position_look` | `position_look` | 1.7.2 |
| Serverbound | `settings` | `settings` | 1.7.2 |
| Serverbound | `teleport_confirm` | `teleport_confirm` | 1.9 |
| Serverbound | `pong` | `pong` | 1.17 |
| Serverbound | `acknowledge_configuration` | `configuration_acknowledged` | 1.20.2 |
| Serverbound | `chunk_batch_received` | `chunk_batch_received` | 1.20.2 |
| Serverbound | `player_loaded` | `player_loaded` | 1.21.4 |

## Evidence and limitations

The [publisher release history](https://feedback.minecraft.net/hc/en-us/sections/360001186971-Release-Changelogs) identifies releases. Wire numbers and packet registrations come from public protocol metadata.

1. Group stable labels using the `minecraftVersion` and `version` fields in PrismarineJS [protocolVersions.json](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/data/pc/common/protocolVersions.json). Exclude development releases. The `dataVersion` field serves a different purpose.
2. Resolve each wire number to its Java Edition protocol directory through [dataPaths.json](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/data/dataPaths.json). In each [protocol.json](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/data/pc/26.1/protocol.json), read `play.toClient` and `play.toServer` separately. The packet-name mapping is in `types.packet[1][0].type[1].mappings`. Match the exact names above and retain each hexadecimal key as a number. Do not interpolate IDs between releases.
3. The [1.7 family schema](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/data/pc/1.7/protocol.json) has [1.7.10 as its representative](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/data/pc/1.7/version.json). The catalog places both 4 and 5 in the 1.7 family. The [protocol history](https://wikivg.booky.dev/Protocol_History#1.7.6) describes the intervening UUID and spawn changes. For these groups the table uses the seven shared Play IDs and marks the other eight packets absent. Protocol 4 has family-level evidence without a separate 1.7.2 schema.
4. For gaps in the pinned main index use the release-specific metadata below. Each link pins the exact data revision used. These were contributions outside the pinned main index. The initial 26.3 and 26.4 scaffolds still showed older IDs. These rows use the corrected registrations, including the [26.4 change report](https://github.com/VolmitSoftware/minecraft-data/blob/a2dc0aedf163d9aa386d9acc1b8d5ff3448113f8/doc/java-26.4-packet-changes.tsv).

| Wire number | Additional metadata | Contribution |
| ---: | --- | --- |
| 108 | [1.9.1 metadata](https://github.com/milutinke/minecraft-data/blob/d3de6fc08153fac8ac5f5bef36fcbd084e4b8059/data/pc/1.9.1/protocol.json) | [#1287](https://github.com/PrismarineJS/minecraft-data/pull/1287) |
| 485 | [1.14.2 metadata](https://github.com/milutinke/minecraft-data/blob/d3de6fc08153fac8ac5f5bef36fcbd084e4b8059/data/pc/1.14.2/protocol.json) | [#1287](https://github.com/PrismarineJS/minecraft-data/pull/1287) |
| 776 | [26.2 metadata](https://github.com/Cyverno/minecraft-data/blob/6cff26d8dd4cc3fe8c54728695124b95e3c8e0ae/data/pc/26.2/protocol.json) | [#1344](https://github.com/PrismarineJS/minecraft-data/pull/1344) |
| 777 | [26.3 metadata](https://github.com/suisarbre/minecraft-data/blob/312f3cada17a7d9e2e1a1834fe26f17296163096/data/pc/26.3/protocol.json) | [#1345](https://github.com/PrismarineJS/minecraft-data/pull/1345) |
| 778 | [26.4 metadata](https://github.com/VolmitSoftware/minecraft-data/blob/a2dc0aedf163d9aa386d9acc1b8d5ff3448113f8/data/pc/26.4/protocol.json) | [#1359](https://github.com/PrismarineJS/minecraft-data/pull/1359) |

### Cross-checks

- For all 50 wire numbers from 47 through 777, the fifteen selected registrations and absences agreed with [UMPK's catalog](https://github.com/MCCTeam/UMPK/blob/a1e743b48d526f5a7645b47ec48c10b65237edf9/data/java/versions.json) and the corresponding `data/java/<number>/packets.json` files, such as [108](https://github.com/MCCTeam/UMPK/blob/a1e743b48d526f5a7645b47ec48c10b65237edf9/data/java/108/packets.json), [485](https://github.com/MCCTeam/UMPK/blob/a1e743b48d526f5a7645b47ec48c10b65237edf9/data/java/485/packets.json) and [777](https://github.com/MCCTeam/UMPK/blob/a1e743b48d526f5a7645b47ec48c10b65237edf9/data/java/777/packets.json). Compare `phases.play.clientbound` and `phases.play.serverbound` by identifier. The alternate names are `disconnect`, `player_position`, `accept_teleportation`, `move_player_pos_rot` and `client_information`. Some earlier UMPK entries cite Prismarine as their source. This comparison checks consistency across tables, with shared provenance for those entries.
- For 778, all fifteen values also agree with the [go-mcjava v0.2.1 generated Play IDs](https://github.com/ezchr/go-mcjava/blob/v0.2.1/v778/packetid.go).
- Source license references are [PrismarineJS / minecraft-data](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/README.md#license), [UMPK](https://github.com/MCCTeam/UMPK/blob/a1e743b48d526f5a7645b47ec48c10b65237edf9/LICENSE) and [go-mcjava](https://pkg.go.dev/github.com/ezchr/go-mcjava@v0.2.1/v778). The Rust implementation contains the selected interoperability facts. No upstream implementation, game binaries or content are bundled.

## Release index

| Protocol | Exact labels |
| ---: | --- |
| 4 | 1.7.2, 1.7.4, 1.7.5 |
| 5 | 1.7.6, 1.7.7, 1.7.8, 1.7.9, 1.7.10 |
| 47 | 1.8, 1.8.1, 1.8.2, 1.8.3, 1.8.4, 1.8.5, 1.8.6, 1.8.7, 1.8.8, 1.8.9 |
| 107 | 1.9 |
| 108 | 1.9.1 |
| 109 | 1.9.2 |
| 110 | 1.9.3, 1.9.4 |
| 210 | 1.10, 1.10.1, 1.10.2 |
| 315 | 1.11 |
| 316 | 1.11.1, 1.11.2 |
| 335 | 1.12 |
| 338 | 1.12.1 |
| 340 | 1.12.2 |
| 393 | 1.13 |
| 401 | 1.13.1 |
| 404 | 1.13.2 |
| 477 | 1.14 |
| 480 | 1.14.1 |
| 485 | 1.14.2 |
| 490 | 1.14.3 |
| 498 | 1.14.4 |
| 573 | 1.15 |
| 575 | 1.15.1 |
| 578 | 1.15.2 |
| 735 | 1.16 |
| 736 | 1.16.1 |
| 751 | 1.16.2 |
| 753 | 1.16.3 |
| 754 | 1.16.4, 1.16.5 |
| 755 | 1.17 |
| 756 | 1.17.1 |
| 757 | 1.18, 1.18.1 |
| 758 | 1.18.2 |
| 759 | 1.19 |
| 760 | 1.19.1, 1.19.2 |
| 761 | 1.19.3 |
| 762 | 1.19.4 |
| 763 | 1.20, 1.20.1 |
| 764 | 1.20.2 |
| 765 | 1.20.3, 1.20.4 |
| 766 | 1.20.5, 1.20.6 |
| 767 | 1.21, 1.21.1 |
| 768 | 1.21.2, 1.21.3 |
| 769 | 1.21.4 |
| 770 | 1.21.5 |
| 771 | 1.21.6 |
| 772 | 1.21.7, 1.21.8 |
| 773 | 1.21.9, 1.21.10 |
| 774 | 1.21.11 |
| 775 | 26.1, 26.1.1, 26.1.2 |
| 776 | 26.2 |
| 777 | 26.3 |
| 778 | 26.4 |

## Transfer and cookie control packets

Play uses a separate three-field map for protocols 766–778. The connection stops when it receives a transfer request. It never connects to the proposed address. A cookie query receives the original key and an absent value. The client keeps no server cookies. The clientbound transfer and request IDs and the serverbound response ID were checked against the [1.20.5 through 26.1 schemas](https://github.com/PrismarineJS/minecraft-data/tree/f389277c216ea12241899bc2229f24ad891ca425/data/pc) and the [pinned supplementary sources](../harness/schema-sources.json). Values may coincide in opposite directions. The tests reject a collision within one direction.

## Test the table in isolation

From the repository root, use a temporary executable.

```sh
(
  set -eu
  dir=$(mktemp -d)
  trap 'rm -f "$dir/versions" && rmdir "$dir"' EXIT
  rustc --edition=2021 -Dwarnings --test apps/openvoxel/interop/src/versions.rs -o "$dir/versions"
  "$dir/versions"
)
```

The tests check ordering, label round trips, patch aliases, invalid input, uniqueness within each direction, optional packet boundaries and representative ID changes. Adding a release requires verifying its label, wire number, both directions and the full set of absent packets before extending the table.
