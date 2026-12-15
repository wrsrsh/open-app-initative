"""Independent, deterministic fixtures for one legacy greeting and one reply."""

from dataclasses import dataclass
from struct import pack

# Do not infer test expectations from the client or its versions output.
LABELS = {
    39: ("1.3.1", "1.3.2"),
    47: ("1.4.2",),
    49: ("1.4.4", "1.4.5"),
    51: ("1.4.6", "1.4.7"),
    60: ("1.5", "1.5.1"),
    61: ("1.5.2",),
    73: ("1.6.1",),
    74: ("1.6.2",),
    78: ("1.6.4",),
}
HOSTS = ("127.0.0.1", "::1")
TIMEOUT_MS = 1800
DEFAULT_NAME = "LabVisitor"
NAME = "Probe_19"
KEY = b"demo-key-only\x00\xff\x02\xfd"
TOKEN = b"T7@s"
IDENTIFIER = "Fixture_ID_17"
REASON = "Fixture_only \U0001f30a"
COMPLETE = ("challenge", "disconnect")
KINDS = {"baseline": "legacy-greeting-loopback", "protocol-39": "legacy-greeting-protocol-39"}


@dataclass(frozen=True)
class Case:
    protocol: int | None
    selector: str
    scenario: str
    expected: str
    data: bytes | None  # None requires local rejection without a connection.
    name: str | None = NAME


def short(n):
    return pack(">h", n)


def text(value):
    encoded = value.encode("utf-16-be")
    return short(len(encoded) // 2) + encoded


def greeting(number, host, port, name):
    if host not in HOSTS or number not in LABELS or not 0 < port <= 65535:
        raise ValueError("Invalid fixture endpoint or protocol")
    return (bytes((2, number)) + text(name if name is not None else DEFAULT_NAME)
            + text(host) + pack(">i", port))


def challenge(identifier=IDENTIFIER, key=KEY, token=TOKEN):
    return b"\xfd" + text(identifier) + short(len(key)) + key + short(len(token)) + token


def disconnect(reason=REASON):
    return b"\xff" + text(reason)


def short_replies():
    return (("challenge", challenge("A", b"X")), ("disconnect", disconnect("🌊")))


def prefixes(number, selector):
    # Every proper prefix, including EOF before the first reply byte.
    for label, packet in short_replies():
        for end in range(len(packet)):
            yield Case(number, selector, f"prefix-{label}-{end}", "UnexpectedEof", packet[:end])


def slow_strings(number, selector):
    # Leave one UTF-16 unit incomplete while keeping the write side open.
    for tag, first in (("slow-id", b"\xfd"), ("slow-reason", b"\xff")):
        yield Case(number, selector, tag, "TimedOut", first + b"\x00\x01\x00")


def plan(suite="baseline"):
    if suite == "protocol-39":
        for selector in (*LABELS[39], "39"):
            # Complete the very same packets whose proper prefixes must fail.
            for label, packet in short_replies():
                yield Case(39, selector, label, label, packet)
            for tag, identifier in (("dash-id", "-"), ("empty-id", "")):
                yield Case(39, selector, tag, "challenge", challenge(identifier))
            yield from prefixes(39, selector)
            yield from slow_strings(39, selector)
        return
    if suite != "baseline":
        raise ValueError("Unknown greeting suite")

    for n, labels in LABELS.items():
        for selector in (*labels, str(n)):
            yield Case(n, selector, "challenge", "challenge", challenge())
            yield Case(n, selector, "disconnect", "disconnect", disconnect())

    # The fixture treats the key and token as opaque placeholder bytes only.
    for n, tag, data, name in (
        (39, "empty-id", challenge("", key=b"\x00"), "_"),
        (47, "space-id", challenge(" "), None),
        (49, "dash-id", challenge("-"), NAME),
        (51, "upper-bounds", challenge(" " + "I" * 18 + "~", b"\x00\xff" * 2048),
         "A1_" * 5 + "Z"),
        (60, "opaque-token", challenge(token=b"\x00\xfd\xff\x02"), NAME),
        (61, "empty-reason", disconnect(""), NAME),
        (73, "max-reason", disconnect("\U0001f30a" * 128), NAME),
        (74, "control-reason", disconnect("Fixture_only\n\x1b[31m\u202e"), NAME),
    ):
        expected = "challenge" if data[0] == 0xfd else "disconnect"
        yield Case(n, str(n), tag, expected, data, name)

    # Exercise each protocol with a wrong first byte and both incomplete bodies.
    for n in LABELS:
        yield Case(n, str(n), "old-id", "InvalidData", b"\x02")
        yield Case(n, str(n), "cut-token", "UnexpectedEof", challenge()[:-1])
        yield Case(n, str(n), "cut-reason", "UnexpectedEof", disconnect()[:-1])

    # Each malformed declaration ends at the offending field. A peer that
    # waits for a rejected body will time out rather than passing this case.
    key_prefix = b"\xfd" + text(IDENTIFIER)
    token_prefix = key_prefix + short(len(KEY)) + KEY
    for field, prefix, sizes in (
        ("id", b"\xfd", (-1, 21, 32767)),
        ("key", key_prefix, (-32768, -1, 0, 4097, 32767)),
        ("token", token_prefix, (-1, 0, 1, 3, 5, 32767)),
        ("reason", b"\xff", (-1, 257, 32767)),
    ):
        for size in sizes:
            yield Case(78, "78", f"{field}-size-{size}", "InvalidData", prefix + short(size))

    for tag, data in (
        ("unknown-id", b"\x00"),
        ("wrong-direction", b"\xfc"),
        ("status-id", b"\xfe"),
        ("id-control", b"\xfd" + text("id\x1f")),
        ("id-del", b"\xfd" + text("\x7f")),
        ("id-non-ascii", b"\xfd" + text("\u00e9")),
        ("id-pair", b"\xfd" + text("\U0001f30a")),
        ("id-unpaired-high", b"\xfd\x00\x01\xd8\x00"),
        ("id-unpaired-low", b"\xfd\x00\x01\xdc\x00"),
        ("reason-unpaired-high", b"\xff\x00\x01\xd8\x00"),
        ("reason-unpaired-low", b"\xff\x00\x01\xdc\x00"),
        ("reason-invalid-pair", b"\xff\x00\x02\xd8\x00\x00A"),
    ):
        yield Case(47, "47", tag, "InvalidData", data)

    yield from prefixes(74, "74")
    yield from slow_strings(73, "73")

    for n in (22, 23, 28, 29):
        yield Case(n, str(n), "too-early", "Unsupported", None)
    yield Case(29, "1.2.5", "too-early-label", "Unsupported", None)
    yield Case(None, "1.6.3", "preview-label", "InvalidInput", None)
    yield Case(None, "77", "unknown-number", "InvalidInput", None)
    for tag, name in (("empty", ""), ("long", "A" * 17), ("punctuation", "Probe-19"),
                      ("non-ascii", "Probe\u00e9")):
        yield Case(39, "39", f"name-{tag}", "InvalidInput", None, name)
