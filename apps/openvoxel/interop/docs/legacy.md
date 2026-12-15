# Legacy loopback checks

[legacy.rs](../src/legacy.rs) covers server-list status for 20 stable Java Edition labels before 1.7. It also provides a short offline login check for seven stable labels from 1.0.0 through 1.2.5. A status result reports the counts the peer provided. A login result confirms receipt of a complete login packet. For 13 other labels it can observe the first challenge or disconnect without answering. No check establishes a playable session.

## Select the wire family first

`legacy::by_version` matches the exact stable labels below. `legacy::by_number` searches only the legacy list. Legacy 1.4.2 and modern 1.8.x both use **47** with incompatible framing. Select by the release label or use the explicit legacy command. The [protocol 47 comparison](../harness/greeting/PROTOCOL47.md) checks both wire formats against the same numeric selector, including the bytes observed by each peer and the cases that must never connect.

| Protocol | Stable labels | Status request | Offline login probe |
| ---: | --- | --- | --- |
| 22 | 1.0.0 | Short | Yes |
| 23 | 1.1 | Short | Yes |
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

## First reply on 1.3.1 through 1.6.4

For each of the nine mapped protocol IDs from 39 through 78, the `legacy-greeting` operation sends one greeting. Use a disposable 1–16 character local name and an isolated numeric loopback listener. The example assumes an already running test peer. The command never starts a listener.

```sh
target/release/voxel-link legacy-greeting 127.0.0.1:25565 --protocol 1.6.4 --name LabVisitor --timeout-ms 1800 --json
```

The command recognizes a complete challenge or disconnect. In both cases the result has `ok: true`, a `reply` value of `challenge` or `disconnect`, and `login`, `play` and `response_sent` set to false. Success here measures the envelope only. No reply from this command can establish a login. No other packet is sent. Empty and dash server IDs follow the same stop rule. The request is never retried with a different protocol. All reads and writes share one monotonic deadline.

The historical [protocol 39 table](https://wikivg.booky.dev/index.php?oldid=678&title=Protocol) and [later pre-Netty table](https://wikivg.booky.dev/index.php?oldid=795&title=Protocol) describe the initial greeting and the two reply types. The [history](https://wikivg.booky.dev/Protocol_History#2012-08-01) places this change at 39. The request carries the selected byte, the label, the numeric host and a big-endian 32-bit port. Strings are prefixed by a signed 16-bit count of big-endian UTF-16 code units. IPv6 uses the host alone without square brackets.

The reader applies conservative local limits. The server ID permits up to 20 printable ASCII characters. The key is an opaque field of 1–4,096 bytes, read in blocks of at most 256 bytes. The expected challenge field is four bytes. Disconnect text can have up to 256 UTF-16 units. These limits describe the diagnostic and may exclude other historical implementations. No cryptographic interpretation, account request or key response occurs. Peer strings and bytes are absent from the result. Malformed lengths, invalid text, truncation, deadline expiry and other packet types produce nonzero exits. A reply is counted at the end of the first envelope only.

The [protocol 39 fixture](../harness/greeting/README.md#protocol-39-first-replies) checks both labels and the numeric selector on IPv4 and IPv6. It exercises every truncation of two short replies, incomplete strings under a shared deadline and complete challenges with empty or dash identifiers.

## Offline login and immediate keep-alive

`legacy::login(address, protocol, username, timeout)` accepts 22, 23, 28 and 29. Use a disposable local label of 1–16 ASCII letters, digits or underscores. Handshake packet `02` carries the label alone on 22 and 23. On 28 and 29 it also carries the loopback endpoint. Only an exact `-` response permits the login request. A `+`, an empty or padded marker, any other challenge, a key exchange or a rejection ends the check before login. No challenge response, credentials, account service, encryption, game content or persistent session is involved.

The probe sends the protocol number in `01` and consumes the complete corresponding login reply before reporting its entity ID. If the very next packet is keep-alive `00`, the probe reads and echoes its signed 32-bit ID. A partial keep-alive is an error. A normal close, the deadline passing before a further packet, or any other ordinary packet leaves `keep_alive` absent. It never scans the contents of an unknown packet for a zero byte. This family lacks a common packet length prefix. The elapsed value measures time to the login receipt.

### Historical wire evidence

The [6 January 2012 table for 1.0.0](https://wikivg.booky.dev/index.php?oldid=460&title=Protocol) and the [14 February 2012 table for 1.1](https://wikivg.booky.dev/index.php?oldid=474&title=Protocol) document packets `00`, `01` and `02` in both directions. Their protocol-number example column still shows 20. The release-specific notes give 22 and 23, in agreement with the stable catalogue and [change history](https://wikivg.booky.dev/Protocol_History#2012-01-12). Both tables identify the single hyphen as the offline marker.

| Login field after packet ID | Client request | Server receipt |
| --- | --- | --- |
| Signed 32-bit integer | Explicit protocol | Entity ID |
| Short-prefixed string | Local label | Empty reserved field |
| Signed 64-bit integer | Zero | Seed, consumed and discarded |
| String on 23 only | Empty placeholder | Level type |
| Signed 32-bit integer | Zero | Mode |
| Four individual bytes | All zero | Dimension, difficulty, height and player limit |

Integers and 16-bit text units are big-endian. A one-character label produces a 25-byte request on 22 and 27 bytes on 23, counting the packet ID. The early reader requires an empty reserved reply field. Its 1.1 level type must contain 1–16 code units. These checks target the documented layout. No field probing, custom server variants or fallback to a different version is supported. The reader checks the presence and widths of the numeric fields and discards everything except the entity ID.

The [13 March table for 28](https://wikivg.booky.dev/index.php?oldid=630&title=Protocol) and [22 July table for 29](https://wikivg.booky.dev/index.php?oldid=668&title=Protocol) show the host suffix, removal of the seed and wider dimension. Their client examples leave an unused string empty. The existing 1.2 probe sends `default` in that field. A peer that insists on the example value could reject it.

The [protocol 29 wire table](https://github.com/lucasrgt/Worldline/blob/a0c952374a10d6e00d4921b615033995f8c5fe38/docs/reference/mc-1.2.5.md#L94-L100) documents both directions of these three packets. The [offline fixture notes](https://github.com/lucasrgt/Worldline/blob/a0c952374a10d6e00d4921b615033995f8c5fe38/docs/reference/protocol-1.2.5.md#L247-L249) document the marker. The [protocol history](https://wikivg.booky.dev/Protocol_History#2012-03-01) records the new host-bearing handshake and login layout at 28. The 29 change adds a separate ability packet. All verification uses local wire fixtures. No historical game server was run. Starting at [protocol 39](https://wikivg.booky.dev/Protocol_History#2012-08-01), the listed legacy releases use a key-exchange path that this module does not implement.

## Local verification

From `apps/openvoxel/interop`, run the two suites with the Rust toolchain and already-cached crate dependencies.

```sh
cargo test --locked --offline --lib legacy::
cargo test --locked --offline --test legacy --test early_cli
```

The [loopback tests](../tests/legacy.rs) bind short-lived IPv4 loopback listeners on ephemeral ports. They check all three request formats, fragmented and malformed responses, one shared timeout budget, login refusal, truncated fields and signed keep-alive echoes. For 22 and 23 the fixtures compare complete request bytes, check every proper prefix of each sample reply, and verify zero further client bytes after a refused marker. The IPv6 address encoding has a separate byte-level unit check.
