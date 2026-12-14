# Validating Play entry and disconnect

Pass the uncompressed payload **after** the packet ID to `play_entry::parse(number, data)` or `play_entry::validate_reason_nbt(data)`. Both readers require a complete, single payload with no trailing bytes. Neither reads a socket, changes the session state, stores registry data, or interprets chat text.

The entry reader returns the signed entity ID, current mode and hardcore bit. It returns numeric dimensions only when the wire carries a number. Before 1.16 the number is a signed dimension code. From 1.20.5 it is an index in the peer's registry. View distance starts at 1.14 and simulation distance at 1.18. A missing field is `None`.

## Play Login layouts

The version table selects 53 specific wire IDs. Intervals below describe those IDs only. An unknown number returns `Unsupported`. A malformed packet for an indexed ID fails validation.

| Wire IDs | Changes in the entry payload |
| --- | --- |
| 4–107 | Mode and hardcore share a byte. Dimension is a signed byte. Difficulty, player limit and level type follow. ID 47 adds the reduced-debug flag. |
| 108–404 | Dimension becomes a big-endian signed 32-bit integer. |
| 477–578 | Difficulty leaves the packet. View distance follows the level type. ID 573 adds a seed hash and the respawn-screen flag. |
| 735–736 | Previous mode, world names, a named NBT registry compound and two world keys precede the seed hash. The player limit is still a byte. |
| 751–758 | Hardcore has its own flag. A second named compound describes the dimension. The player limit is now a VarInt. ID 757 adds simulation distance. |
| 759–763 | A dimension type key replaces the second compound. A flag gates the optional last-death key and packed position. ID 763 adds portal cooldown. |
| 764–765 | Configuration handles registries. The entry starts with entity, hardcore, world names, limits, distances and three flags. Dimension and world keys begin the spawn information. |
| 766–767 | A VarInt registry index replaces the dimension type key. A secure-chat flag ends the packet. |
| 768–775 | A signed sea level follows portal cooldown. |
| 776–777 | An online-mode flag precedes secure chat. |
| 778 | Spawn information loses the seed hash and debug flag. Current and optional previous mode use VarInts. Zero denotes no previous mode, and values 1–4 represent the four modes. |

A world identifier must be nonempty and free of control characters. The parser uses wire string limits, accepts nonnegative variable-length counts, registry IDs and distances, and requires flag bytes to be zero or one. It does not look up registry members, assess coordinate meaning, or apply any world data. A structural pass cannot prove that a peer's dimensions exist or that its reported flags describe a real service.

## Network NBT

The schema for Play `kick_disconnect.reason` changes to `anonymousNbt` at ID 765. Pass the reason directly, including its tag byte. Accepted root shapes are string, list and compound. A nonempty root list must contain strings, lists or compounds. This check covers binary structure only. It does not validate a translation key or the meaning of component properties. Earlier Play reasons and Login disconnect strings use separate text handling.

Registry compounds carry a two-byte name length, even for an empty name. A modern network component omits that length entirely. Both formats share a fixed stack of 64 open containers and the crate's packet budget. The walker accounts for each primitive width, list count, array size and compound end. It checks modified UTF-8 code units and permits standard UTF-8 from other encoders. It does not allocate in proportion to a declared collection count. This reader rejects negative counts, including historical negative-length encodings of empty lists, and nesting above 64. Those are local resource and validity policies.

## Evidence and checks

The field order is based on [the version catalogue and its pinned public metadata](protocols.md), specifically `play.toClient.types.packet_login`, its linked spawn types and `packet_kick_disconnect`. The [supplemental source manifest](../harness/schema-sources.json) records the six additional schema files and their hashes. ID 4 uses the shared 1.7 family schema. ID 108 uses the separately published 1.9.1 schema. IDs 485 and 776–778 use the community release schemas in that manifest. The other 47 cases use the installed `minecraft-protocol` 1.68.0 serializer and `minecraft-data` 3.120.0 metadata. The [protocol history](https://wikivg.booky.dev/Protocol_History) independently identifies the byte-to-integer change in 1.9.1. The [NBT specification](https://wikivg.booky.dev/NBT) describes tag widths. The [26.4 schema](https://github.com/VolmitSoftware/minecraft-data/blob/a2dc0aedf163d9aa386d9acc1b8d5ff3448113f8/data/pc/26.4/protocol.json) records the latest spawn fields.

Run `cargo test --locked --offline --test play_entry` from the crate directory. Its vectors use an invented entity of −17, mode 1, small placeholder world keys, synthetic registry tags and an optional position. Independent serializers encoded one payload for each indexed ID, plus a string and compound reason for each ID from 765 through 778. Identical encodings share a test row. The tests check each body, every proper prefix and unexpected suffixes, malformed counts and strings, omitted optional fields, and nested NBT boundaries. These checks exercise the wire layouts locally. They provide no evidence of a live server session, account access or gameplay.
