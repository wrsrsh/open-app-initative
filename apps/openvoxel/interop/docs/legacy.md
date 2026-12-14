# Legacy loopback checks

[legacy.rs](../src/legacy.rs) covers server-list status for 20 stable Java Edition labels before 1.7. It also provides a short offline login check for the 1.2 series. A status result reports the counts the peer provided. A login result confirms receipt of a complete login packet. Neither check establishes a playable session.

## Select the wire family first

`legacy::by_version` matches the exact stable labels below. `legacy::by_number` searches only the legacy list. Legacy 1.4.2 and modern 1.8.x both use **47** with incompatible framing. Select by the release label or use the explicit legacy command. Avoid interpreting a bare number as evidence of the wire family.

| Protocol | Stable labels | Status request | Offline login probe |
| ---: | --- | --- | --- |
| 22 | 1.0.0 | Short | — |
| 23 | 1.1 | Short | — |
| 28 | 1.2.1, 1.2.2, 1.2.3 | Short | Yes |
| 29 | 1.2.4, 1.2.5 | Short | Yes |
| 39 | 1.3.1, 1.3.2 | Short | — |
| 47 | 1.4.2 | Extended | — |
| 49 | 1.4.4, 1.4.5 | Extended | — |
| 51 | 1.4.6, 1.4.7 | Extended | — |
| 60 | 1.5, 1.5.1 | Extended | — |
| 61 | 1.5.2 | Extended | — |
| 73 | 1.6.1 | Host | — |
| 74 | 1.6.2 | Host | — |
| 78 | 1.6.4 | Host | — |

The labels and numbers follow the [PrismarineJS stable-version catalog](https://github.com/PrismarineJS/minecraft-data/blob/f389277c216ea12241899bc2229f24ad891ca425/data/pc/common/protocolVersions.json). Earlier alpha and beta builds, development versions, snapshots, pre-releases and release candidates are outside this index. The [1.6.3 pre-release](https://minecraft.wiki/w/Java_Edition_1.6.3) illustrates why a numeric-looking label alone is insufficient. There is no fallback from an unknown release to a neighboring number.

## Status

`legacy::status(address, protocol, timeout)` opens one TCP connection to one numeric loopback address and nonzero port. It performs no DNS lookup, service discovery, login or retry on another wire format. A single monotonic deadline covers connection, writing and every partial read. Zero or unrepresentable timeouts fail before connecting.

The three requests follow the [archived server-list ping format](https://c4k3.github.io/wiki.vg/Server_List_Ping.html#1.6) and [the historical server-list reference](https://minecraft.wiki/w/Java_Edition_protocol/Server_List_Ping). Hexadecimal byte sequences below exclude any modern length prefix.

- **Short** sends `FE`. The reply carries a message, an online count and capacity, separated by section signs. The parser takes the last two separators so color codes in the message survive.
- **Extended** sends `FE 01`. The extended reply starts with `§1` and a NUL. Its next five NUL-separated fields carry the reported protocol, release text, message, online count and capacity.
- **Host** adds `FA` and the channel name `MC|PingHost` to the extended request. A big-endian short counts payload **bytes**. The payload holds the selected protocol byte, the address string and the port as a big-endian 32-bit integer. Unlike the byte length, both string prefixes count UTF-16 code units.

All three replies start with `FF` and one signed-short-length UTF-16BE string. The decoder reads exactly the declared size, capped at 32,767 code units. It rejects invalid surrogate sequences, a missing field, overflowing counts and control characters in the version label. It discards the message. Simple replies have `None` in both optional fields. An extended reply preserves the peer's advertised version and number even if they differ from the request. Treat those values as peer reports, never as a negotiated version. Elapsed time includes the connection.

## Offline login and immediate keep-alive

`legacy::login(address, protocol, username, timeout)` accepts only 28 and 29. Use a disposable local label of 1–16 ASCII letters, digits or underscores. The request contains that label and the explicit loopback endpoint. Only an exact `-` response to handshake packet `02` permits the login request. Unexpected responses, key exchanges and rejections terminate the check. No challenge response, credentials, account service, encryption, game content or persistent session is involved.

The probe sends the protocol number in `01` and consumes the complete corresponding login reply before reporting its entity ID. If the very next packet is keep-alive `00`, the probe reads and echoes its signed 32-bit ID. A partial keep-alive is an error. A normal close, the deadline passing before a further packet, or any other ordinary packet leaves `keep_alive` absent. It never scans the contents of an unknown packet for a zero byte. This family lacks a common packet length prefix. The elapsed value measures time to the login receipt.

The [protocol 29 wire table](https://github.com/lucasrgt/Worldline/blob/a0c952374a10d6e00d4921b615033995f8c5fe38/docs/reference/mc-1.2.5.md#L94-L100) documents both directions of these three packets. The [offline fixture notes](https://github.com/lucasrgt/Worldline/blob/a0c952374a10d6e00d4921b615033995f8c5fe38/docs/reference/protocol-1.2.5.md#L247-L249) document the marker. The [protocol history](https://wikivg.booky.dev/Protocol_History#2012-03-01) records the new host-bearing handshake and login layout at 28. The 29 change adds a separate ability packet. The evidence for 28 comes from the shared packet layout and change history. Neither family was tested against a historical game server. The earlier seed-bearing 22 and 23 layouts remain outside the login probe. Starting at [protocol 39](https://wikivg.booky.dev/Protocol_History#2012-08-01), the listed legacy releases use a key-exchange path that this module does not implement.

## Local verification

From `apps/openvoxel/interop`, run the two suites with the Rust toolchain and already-cached crate dependencies.

```sh
cargo test --offline --lib legacy::
cargo test --offline --test legacy
```

The [loopback tests](../tests/legacy.rs) bind short-lived IPv4 loopback listeners on ephemeral ports. They check all three request formats, fragmented and malformed responses, one shared timeout budget, login refusal, truncated fields and signed keep-alive echoes. The IPv6 address encoding has a separate byte-level unit check.
