"""Independent, fixed wire expectations for the two protocol 47 families."""

from dataclasses import dataclass
from hashlib import sha256
from struct import pack

from greeting_cases import (DEFAULT_NAME, HOSTS, KEY, TIMEOUT_MS, TOKEN, challenge,
                            disconnect, greeting)
from peer import check, decode, remaining
from audit import exact


# The labels and byte expectations deliberately do not use the client catalog.
LEGACY = "1.4.2"
MODERN = ("1.8", *(f"1.8.{i}" for i in range(1, 10)))
ERRORS = {
    "wrong-legacy": ("InvalidInput", "expected a mapped legacy protocol or release"),
    "wrong-modern": ("InvalidInput", "unknown release or protocol number"),
    "no-login": ("Unsupported", "legacy login requires protocol 22, 23, 28 or 29"),
    "profile": ("InvalidData", "use 1–16 ASCII letters, digits or underscores for the local profile"),
    "auth": ("PermissionDenied", "server requires an authenticated or encrypted session"),
}


@dataclass(frozen=True)
class Case:
    operation: str
    selector: str
    outcome: str

    def phases(self):
        if self.outcome in ERRORS and self.outcome != "auth":
            return ()
        if self.selector == "auto":
            return ("detect", "join")
        return (self.operation,)


def plan():
    for selector in ("47", LEGACY):
        yield Case("legacy-status", selector, "status")
        yield Case("legacy-greeting", selector, "challenge")
        yield Case("legacy-greeting", selector, "disconnect")
        yield Case("legacy-login", selector, "no-login")
    for selector in ("47", *MODERN):
        yield Case("status", selector, "status")
        yield Case("join", selector, "play")
        yield Case("join", selector, "auth")
    for selector in MODERN:
        for operation in ("legacy-status", "legacy-greeting", "legacy-login"):
            yield Case(operation, selector, "wrong-legacy")
    for operation in ("status", "join"):
        yield Case(operation, LEGACY, "wrong-modern")
    for outcome in ("play", "auth"):
        yield Case("join", "auto", outcome)
    for selector in ("auto", "47"):
        yield Case("join", selector, "profile")


def short(data):
    # Every fixture string, packet body and byte array fits a one-byte VarInt.
    check(len(data) < 128, "fixture too long")
    return bytes([len(data)]) + data


def initial(phase, host, port):
    check(host in HOSTS and type(port) is int and 1 <= port <= 65535, "invalid endpoint")
    if phase == "legacy-greeting":
        return greeting(47, host, port, None)
    if phase == "legacy-status":
        return b"\xfe\x01"
    check(phase in ("detect", "status", "join"), "unknown phase")
    number = b"\xff\xff\xff\xff\x0f" if phase == "detect" else b"\x2f"
    intent = b"\x02" if phase == "join" else b"\x01"
    return short(b"\x00" + number + short(host.encode("ascii")) + pack(">H", port) + intent)


def fingerprint(phase, host, port, received):
    check(received == initial(phase, host, port), "unexpected initial bytes")
    # Compare the *received* handshakes across fresh listeners. Mask only the
    # checked port. The unmasked digest still binds each row to its actual port.
    if phase == "legacy-greeting":
        common = received[:-4] + bytes(4)
    elif phase == "legacy-status":
        common = received
    else:
        common = received[:-3] + bytes(2) + received[-1:]
    return {"phase": phase, "bytes": len(received), "sha256": sha256(received).hexdigest(),
            "withoutPortSHA256": sha256(common).hexdigest()}


NAME = short(DEFAULT_NAME.encode("ascii"))
LOGIN = b"\x02" + short(b"00000000-0000-4000-8000-000000000047") + NAME
ENTRY = b"\x01" + pack(">iBBBB", 71, 1, 0, 1, 3) + short(b"default") + b"\x00"
SETTINGS = b"\x15" + short(b"en_US") + b"\x04\x00\x01\x00"
POSE = pack(">dddff", -1.5, 67., 8.25, 90., -15.) + b"\x00"
KEEPALIVE = b"\x00\xff\xff\xff\xff\x0f"  # signed VarInt -1
END = b"\x40" + short(b'{"text":"end"}')
PLAY = ((LOGIN, None), (ENTRY, SETTINGS), (b"\x08" + POSE, b"\x06" + POSE),
        (KEEPALIVE, KEEPALIVE), (END, None))


def exchange(sock, phase, outcome, host, port, deadline):
    def read(count):
        data = bytearray()
        while len(data) < count:
            sock.settimeout(remaining(deadline))
            part = sock.recv(count - len(data))
            check(part, "incomplete request")
            data.extend(part)
        return bytes(data)

    def expect(data):
        check(read(len(data)) == data, "unexpected follow-up request")

    def send(data):
        sock.settimeout(remaining(deadline))
        sock.sendall(data)

    received = read(len(initial(phase, host, port)))
    receipt = fingerprint(phase, host, port, received)
    if phase == "legacy-greeting":
        send(challenge("-") if outcome == "challenge" else disconnect())
    elif phase == "legacy-status":
        send(disconnect("\0".join(("§1", "47", LEGACY, "test", "1", "3"))))
    elif phase in ("status", "detect"):
        expect(short(b"\x00"))
        # A misleading display label cannot switch a framed status to legacy.
        display = b"1.4.2" if phase == "detect" else b"1.8.8"
        info = (b'{"version":{"protocol":47,"name":"' + display
                + b'"},"players":{"online":1,"max":3}}')
        send(short(b"\x00" + short(info)))
        expect(b"\x09\x01")
        send(b"\x09\x01" + read(8))
    else:
        expect(short(b"\x00" + NAME))
        if outcome == "auth":
            send(short(b"\x01\x00" + short(KEY) + short(TOKEN)))
        else:
            for packet, reply in PLAY:
                send(short(packet))
                if reply is not None:
                    expect(short(reply))
    sock.settimeout(remaining(deadline))
    check(sock.recv(1) == b"", "extra bytes after final exchange")
    return dict(receipt, clientEOF=True)


def expected_output(case):
    result = case.outcome
    if result in ERRORS:
        return None, {"ok": False, "kind": ERRORS[result][0]}
    if result in ("challenge", "disconnect"):
        clock = "elapsed_us"
        expected = dict(requested_protocol=47, reply=result, response_sent=False,
                        login=False, play=False)
    elif result == "status":
        legacy = case.operation == "legacy-status"
        clock = "status_us" if legacy else "ping_us"
        expected = dict(protocol=47, version=LEGACY if legacy else "1.8.8", players=1, capacity=3)
        expected.update({"requested_protocol": 47} if legacy else {"mapped": True})
    else:
        clock = "session_us"
        expected = dict(protocol=47, compression=None, configurations=0, dimension=0,
                        joined=True, joins=1, disconnected=True, entity=71, game_mode=1,
                        hardcore=False, position=[-1.5, 67., 8.25], rotation=[90., -15.],
                        view_distance=None, simulation_distance=None, teleports=1,
                        keepalives=1, frames_in=len(PLAY), frames_out=5,
                        decoded_bytes=sum(len(packet) for packet, _ in PLAY))
    expected.update(ok=True, kind=case.operation)
    return clock, expected


def verify_output(case, code, raw, stderr):
    check(not stderr and 0 < len(raw) <= 4096 and raw.endswith(b"\n")
          and raw.count(b"\n") == 1, "unexpected client output")
    doc = decode(raw)
    clock, expected = expected_output(case)
    check(code == int(not expected["ok"]), "unexpected exit code")
    if clock is None:
        check(doc.pop("error", None) == ERRORS[case.outcome][1], "unexpected error text")
    else:
        elapsed = doc.pop(clock, None)
        check(type(elapsed) is int and 0 <= elapsed <= TIMEOUT_MS * 1000, "invalid duration")
    exact(doc, expected)
    return doc
