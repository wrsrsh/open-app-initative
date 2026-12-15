# Release provenance through 26.4

[The inventory](inventory.json) covers 104 exact release names and 66
family-specific protocol rows. There are 65 distinct numbers. Legacy 1.4.2
and the modern 1.8 family both use 47 with incompatible framing.

| Recorded evidence | Coverage |
| --- | --- |
| Legacy status on IPv4 and IPv6 loopback | All 20 legacy names, 13 protocol rows |
| Early offline login, immediate echo and refusal on both address families | 7 names through 1.2.5, 4 protocol rows |
| Modern explicit label and automatic detection on separate status and login sockets | 84 names, 53 protocol rows |
| Second peer implementation on both address families | 776, 777 and 778, 18 checks |
| Actual server distributions exercised | 0 |

Every canonical name has an explicit CLI argument case in these records.
The automatic cases start without a protocol option and select the number
from status. An advertised release name alone cannot validate label parsing.
The 13 legacy labels in `legacyStatusOnly` have no successful login evidence.
The 31 modern names in `differentAliasCodecName` use a peer labeled with a
different release of the same protocol. In 36 cases the chosen metadata
directory has a different name. These lists measure different things.
Neither a directory name nor a successful exchange with a synthetic peer
establishes compatibility with an individual distributed build.

## How the release lists differ

The [PrismarineJS protocol catalog](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/data/pc/common/protocolVersions.json)
agrees with every canonical name, wire number and framing family in this
snapshot. Many earlier records have no release-type field. The audit checks
the numeric labels against an independently pinned [PrismLauncher index](https://github.com/PrismLauncher/meta-launcher/blob/d3d5bd71ad102e7d8cf2d44d12bdbb92e23dc097/net.minecraft/index.json).
Its release list has 102 exact names in common.

| Name | Resolution |
| --- | --- |
| `1.0` | The [launcher spelling of 1.0.0](https://minecraft.wiki/w/Java_Edition_1.0.0). Only `1.0.0` is a tested client argument. |
| `1.5` | Marked as a snapshot in the launcher index. The [historical release](https://minecraft.wiki/w/Java_Edition_1.5) and protocol catalog support the stable name on 60. |
| `1.7.3` | Marked as a release in that index. It was a [pre-release for 1.7.4](https://minecraft.wiki/w/Java_Edition_1.7.3). The negative CLI case returned invalid input before connecting. |

The independent [mcmeta version summary](https://github.com/misode/mcmeta/blob/849d0dd604c521327b897855bd2e4eb39a64b0ac/versions/data.json)
agrees on all 49 release numbers from 1.14 through 26.4. Its `stable`
boolean is false on releases 1.14 and 1.14.1 and true on snapshot
`1.15.2-pre1`. The audit uses the explicit `type` field for this comparison.
The [publisher's 26.4 notes](https://www.minecraft.net/en-us/article/minecraft-java-edition-26-4)
corroborate the release and login transition.

The reviewed out-of-scope names `1.0`, `1.15.2-pre1`, [`1.6.3`](https://minecraft.wiki/w/Java_Edition_1.6.3)
and `26.4.1-rc-1` have no direct alias case in this evidence bundle. This
short list covers the disputed spellings and classifications reviewed here.
The inventory separately lists seven exact rejected strings, including one
with a trailing space.

## Packet registrations and layout checks

[Source pins](sources.json) record the peer package integrity string, two
catalog hashes, SHA-256 for each of 45 cached peer files and the two external
numeric projections with their upstream Git blob IDs. The six [additional
schemas](../schema-sources.json) have their own URLs and hashes. The runner
checks JSON as data without compiling schemas or executing a client.

The validator reads the [Rust table](../../src/versions.rs) including shared
constants and extra Play controls, plus the [legacy list](../../src/legacy.rs)
and both [modern](../../docs/protocols.md) and [legacy](../../docs/legacy.md)
documentation tables. It compares all 18 directional Play registrations on
each modern number, including 578 present values and 376 absences. Zero is a
valid ID. The 53 selected layouts use 44 distinct full schema file hashes.
Equal registrations can still have different payloads.

* Protocols 4 and 5 share the 1.7 family file. Its representative is 1.7.10.
  Protocol 4 has no separately pinned 1.7.2 implementation.
* Primary peer coverage spans 48 numbers. The supplementary records fill
  4, 485 and 776–778 and cross-check 108. The primary 108 codec is labeled
  `1.9.1-pre2`. The release-specific [1.9.1 schema](https://github.com/milutinke/minecraft-data/blob/d3de6fc08153fac8ac5f5bef36fcbd084e4b8059/data/pc/1.9.1/protocol.json)
  agrees on the audited fields. Four other Play types differ, listed in
  `playTypeDifferences108`.
* Selected field checks include both keepalive widths, position ordering,
  confirmations, the disconnect reason, settings, login flags, and selected
  [entry and spawn boundaries](../../docs/play-entry.md). The recent rows
  check the session ID and online-mode flag at 776, pose-bearing confirmation
  at 777 and options plus optional previous mode at 778. The 778 JavaScript
  fixture covers only the raw zero case for its special nullable VarInt.
  These checks do not certify every field or every possible value.

## Two measured clients

The historical inventory retains the original `interop-live-08` client digest
and seven report hashes. Its `sourceFiles` section pins the **current catalog
and documentation** used for replay. After reviewing the new greeting
documentation and the cold error helper in `src/legacy.rs`, only those two
checkout hashes changed. The old recordings and every packet registration
remain unchanged. Source-only tests also check these pins.

[Kit 4](kit-4.json) supplies a separate client digest and seven report hashes
for [f188a2c](https://github.com/wrsrsh/open-app-initative/commit/f188a2c597f96919a53987155a616c1e96ed74c0).
Both recordings independently reproduced the same 104 labels and 53 Play
layouts, including 578 present and 376 absent registrations. The kit pins
cannot override labels, totals or catalog hashes. The `legacyStatusOnly`
field describes these seven files. The [greeting study](../greeting/README.md)
separately verifies first replies and does not raise those rows to login.

## Replay without network access

Use Python 3.9 or later from the crate root. Set `CHECKPOINTS` to the
existing private checkpoint folder. The validator reads the cached
`interop-peer-npm` package lock and metadata, `interop-peer-schemas`, the
five JSON files under `interop-live-08` including `versions.json`, and the two
`report.json` files in `interop-early-02` and `interop-secondary-02`.
It requires no server, dependencies from pip or executable client.

```sh
python3 -B harness/provenance/audit.py --checkpoints "$CHECKPOINTS"
PROVENANCE_CHECKPOINTS="$CHECKPOINTS" python3 -B harness/provenance/test_provenance.py -v
python3 -B harness/provenance/audit.py --checkpoints "$CHECKPOINTS" --full > full-proof.json
```

To replay the separate kit 4 recordings, use the same cached metadata with
the directory containing its `live`, `early` and `secondary` subdirectories.
The test command below verifies both sets and rejects a mixed client.

```sh
run="$CHECKPOINTS/interop-end-to-end-20261215/shipped"
python3 -B harness/provenance/audit.py --checkpoints "$CHECKPOINTS" --kit-4 "$run"
PROVENANCE_CHECKPOINTS="$CHECKPOINTS" VOXEL_EXTENDED_DIR="$run" \
  python3 -B harness/provenance/test_provenance.py -v
```

The default and full modes compare every inventory entry and pinned report
digest. `--full` adds the IDs, layout fingerprints, source URLs and schema
hashes by wire number. `--inventory` prints a candidate inventory after the
structural checks. Review any differences before adopting it. Unit tests
without `PROVENANCE_CHECKPOINTS` run the source-only subset.

The default replay verifies the saved projections of the launcher and
mcmeta indexes. To independently re-extract those fields, supply the exact
pinned JSON files via `--launcher FILE` and `--mcmeta FILE`. The validator
checks each full Git blob ID first. The audit ties session records to their
reported client SHA-256. It does not rebuild the client or establish
reproducibility of the executable from source.
