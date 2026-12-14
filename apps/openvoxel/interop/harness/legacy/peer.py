#!/usr/bin/env python3
"""Small offline CLI checks against deterministic, single-purpose TCP peers."""

import argparse
import errno
import hashlib
import json
import os
from pathlib import Path
import re
import socket
import struct
import subprocess
import sys
import time


# Independent stable-release expectations. See ../../docs/legacy.md for the
# historical tables and the explicit 1.2 request-field compatibility choice.
LABELS = {
    22: ("1.0.0",),
    23: ("1.1",),
    28: ("1.2.1", "1.2.2", "1.2.3"),
    29: ("1.2.4", "1.2.5"),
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
LOGIN = (22, 23, 28, 29)
NEGATIVE = {22: -(1 << 31), 23: -1, 28: -1091567610, 29: -65537}
CHALLENGES = {"refuse": "local-test-challenge", "plus": "+", "blank": "", "padded": "- "}
LOOPBACK = {socket.AF_INET: "127.0.0.1", socket.AF_INET6: "::1"}
CLI_TIMEOUT_MS = 1500
LIMIT = 3.0
ENV = {"LC_ALL": "C"}


def check(condition, why):
    if not condition:
        raise ValueError(why)


def text(value):
    encoded = value.encode("utf-16-be")
    return struct.pack(">h", len(encoded) // 2) + encoded


def endpoint(host, port):
    check(host in LOOPBACK.values() and 0 < port <= 65535, "Expected a loopback endpoint")
    return f"[{host}]:{port}" if host == "::1" else f"{host}:{port}"


def status_request(number, host, port):
    if number in (22, 23, 28, 29, 39):
        return b"\xfe"
    if number in (47, 49, 51, 60, 61):
        return b"\xfe\x01"
    check(number in (73, 74, 78), "Unknown status format")
    payload = bytes([number]) + text(host) + struct.pack(">I", port)
    return b"\xfe\x01\xfa" + text("MC|PingHost") + struct.pack(">H", len(payload)) + payload


def status_reply(number, label, mismatch):
    motd = "§aLocal §b🚲"
    reported, version = (93, "Fixture") if mismatch else (number, label)
    if number in (22, 23, 28, 29, 39):
        reported = version = None
        value = motd + "§12§345"
    else:
        value = "\0".join(("§1", str(reported), version, motd, "12", "345"))
    return b"\xff" + text(value), {
        "kind": "legacy-status", "requested_protocol": number,
        "version": version, "protocol": reported, "players": 12, "capacity": 345,
    }


def handshake(number, name, host, port):
    check(number in LOGIN, "Unsupported login")
    suffix = ";" + endpoint(host, port) if number in (28, 29) else ""
    return b"\x02" + text(name + suffix)


def login_request(number, name):
    prefix = b"\x01" + struct.pack(">i", number) + text(name)
    if number == 22:
        return prefix + bytes(16)
    if number == 23:
        return prefix + bytes(18)
    check(number in (28, 29), "Unsupported login")
    # Mode and dimension are each i32. The last three fields are bytes.
    return prefix + text("default") + bytes(11)


def login_reply(number):
    entity = -39000 - number
    head = b"\x01" + struct.pack(">i", entity)
    if number in (22, 23):
        # Empty reserved string, seed, optional level type, mode, four bytes.
        level = text("flat") if number == 23 else b""
        body = text("") + struct.pack(">q", -0x771122334455667) + level
        body += struct.pack(">i", 1) + b"\xff\x02\x80\x0c"
    else:
        check(number in (28, 29), "Unsupported login")
        body = text("") + text("default") + struct.pack(">ii", 1, -1) + b"\x02\x80\x0c"
    return head + body, entity


def plan():
    for number, releases in LABELS.items():
        for label in releases:
            yield number, label, "status"
            if number in LOGIN:
                yield number, label, "login"
                yield number, label, "refuse"
    for number in LOGIN:
        for case in ("positive", "no-echo", "cut-login", "cut-echo", "plus", "blank", "padded"):
            yield number, str(number), case
    for number in (22, 47, 78):
        for case in ("cut-status", "bad-text"):
            yield number, str(number), case
    yield 78, "78", "advertised-difference"


class Peer:
    def __init__(self, sock, result):
        self.sock = sock
        self.result = result
        self.events = result["wire"] = []

    def expect(self, name, data):
        # Only record a complete exact match. Avoid logging unexpected data.
        pieces = bytearray()
        while len(pieces) < len(data):
            piece = self.sock.recv(len(data) - len(pieces))
            check(piece, f"{name} ended after {len(pieces)} of {len(data)} bytes")
            pieces.extend(piece)
        if pieces != data:
            index = next(i for i, (a, b) in enumerate(zip(pieces, data)) if a != b)
            raise ValueError(f"{name} differs at byte {index} of {len(data)}")
        self.events.append({"client": name, "length": len(data), "hex": data.hex()})

    def send(self, name, data):
        # Split the length, string units and signed integers over writes.
        boundaries = sorted({0, 1, 2, 3, len(data) // 2, len(data) - 1, len(data)})
        parts = [data[a:b] for a, b in zip(boundaries, boundaries[1:]) if data[a:b]]
        for i, part in enumerate(parts):
            if i:
                time.sleep(0.001)
            self.sock.sendall(part)
        self.events.append({"server": name, "length": len(data), "hex": data.hex(), "writes": len(parts)})

    def eof(self, *, refusal=False):
        # On a refused challenge keep our end writable. The client must be
        # the first to close, without sending even a single further byte.
        if not refusal:
            self.sock.shutdown(socket.SHUT_WR)
        extra = self.sock.recv(1)
        self.result["extraClientByteObserved"] = bool(extra)
        check(not extra, "Unexpected bytes after final client packet")
        self.result["clientEOF"] = True


def exchange(peer, number, token, case, host, port, name):
    if case in ("status", "advertised-difference", "cut-status", "bad-text"):
        peer.expect("status", status_request(number, host, port))
        payload, fields = status_reply(number, token, case == "advertised-difference")
        if case == "bad-text":
            peer.send("invalid-utf16", b"\xff\x00\x01\xd8\x01")
            return "InvalidData"
        if case == "cut-status":
            peer.send("incomplete-status", payload[:-1])
            return "UnexpectedEof"
        peer.send("status", payload)
        return fields

    peer.expect("handshake", handshake(number, name, host, port))
    if case in CHALLENGES:
        peer.send("challenge", b"\x02" + text(CHALLENGES[case]))
        return "Unsupported"
    peer.send("offline", b"\x02" + text("-"))
    peer.expect("login", login_request(number, name))
    body, entity = login_reply(number)
    if case == "cut-login":
        peer.send("incomplete-login", body[:-1])
        return "UnexpectedEof"
    peer.send("login", body)
    if case != "no-echo":
        nonce = (1 << 31) - 1 if case == "positive" else NEGATIVE[number]
        keepalive = b"\x00" + struct.pack(">i", nonce)
        if case == "cut-echo":
            peer.send("incomplete-keepalive", keepalive[:-1])
            return "UnexpectedEof"
        peer.send("keepalive", keepalive)
        peer.expect("echo", keepalive)
    return {
        "kind": "legacy-login", "protocol": number, "login": True,
        "entity": entity, "keepalives": int(case != "no-echo"),
    }


def decode(stdout):
    def unique(pairs):
        check(len(pairs) == len(dict(pairs)), "Duplicate JSON key")
        return dict(pairs)

    obj = json.loads(stdout, object_pairs_hook=unique)
    check(isinstance(obj, dict), "Expected one CLI JSON object")
    return obj


def validate(code, obj, expected):
    if isinstance(expected, str):
        check(code == 1 and obj.get("ok") is False, "Negative case was accepted")
        check(set(obj) == {"ok", "kind", "error"}, "Unexpected failure fields")
        check(obj["kind"] == expected, f"Expected {expected}, received {obj['kind']}")
        check(isinstance(obj["error"], str) and obj["error"], "Missing diagnostic")
        if expected == "Unsupported":
            check("offline" in obj["error"].lower(), "Unexpected reason for refusing login")
        return
    timing = "status_us" if expected["kind"] == "legacy-status" else "login_us"
    check(code == 0 and obj.get("ok") is True, f"CLI failed with {obj.get('kind')}")
    check(set(obj) == set(expected) | {"ok", timing}, "Unexpected success fields")
    check(type(obj[timing]) is int and obj[timing] > 0, f"Invalid {timing}")
    for key, value in expected.items():
        check(type(value) is type(obj[key]) and value == obj[key], f"Incorrect field {key}")


def command(client, host, port, token, case, name):
    op = "legacy-status" if case in ("status", "cut-status", "bad-text", "advertised-difference") else "legacy-login"
    args = [client, op, endpoint(host, port), "--protocol", token, "--json", "--timeout-ms", str(CLI_TIMEOUT_MS)]
    if op == "legacy-login":
        args.extend(("--name", name))
    return args


def listen(family):
    server = socket.socket(family, socket.SOCK_STREAM)
    try:
        if family == socket.AF_INET6:
            server.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
        server.bind((LOOPBACK[family], 0))
        server.listen(1)
        server.settimeout(LIMIT)
        return server
    except BaseException:
        server.close()
        raise


def run_case(client, server, number, token, case):
    host, port = server.getsockname()[:2]
    check(host == LOOPBACK[server.family], "Incorrect listener host")
    name = "Q" if token.isdigit() else "Offline_Guest_01"
    result = {"host": host, "port": port, "protocol": number, "token": token, "case": case, "ok": False}
    args = command(client, host, port, token, case, name)
    with subprocess.Popen(args, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE, env=ENV) as child:
        try:
            sock, address = server.accept()
            with sock:
                check(address[0] == host and sock.getsockname()[:2] == (host, port), "Wrong endpoint")
                sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
                sock.settimeout(LIMIT)
                peer = Peer(sock, result)
                expected = exchange(peer, number, token, case, host, port, name)
                peer.eof(refusal=case in CHALLENGES)
            stdout, stderr = child.communicate(timeout=LIMIT)
            result["exit"] = child.returncode
            check(not stderr, "Unexpected CLI stderr")
            obj = decode(stdout)
            validate(child.returncode, obj, expected)
            result["cli"] = obj
            server.setblocking(False)
            try:
                extra, _ = server.accept()
            except BlockingIOError:
                pass
            else:
                extra.close()
                raise ValueError("Unexpected second connection")
            result["ok"] = True
        except (OSError, ValueError, subprocess.SubprocessError) as exc:
            result["failure"] = str(exc)[:240]
        finally:
            if child.poll() is None:
                child.kill()
                child.communicate(timeout=LIMIT)
    return result


def catalogue(client):
    proc = subprocess.run([client, "versions", "--json"], stdin=subprocess.DEVNULL,
                          capture_output=True, env=ENV, timeout=LIMIT, check=True)
    data = decode(proc.stdout)
    check(data.get("ok") is True and data.get("kind") == "versions" and not proc.stderr,
          "Missing CLI catalogue")
    expected = [{"protocol": number, "releases": list(labels), "offline_login": number in LOGIN}
                for number, labels in LABELS.items()]
    actual = data.get("legacy")
    check(isinstance(actual, list) and all(isinstance(row, dict) and
          type(row.get("offline_login")) is bool and type(row.get("protocol")) is int for row in actual),
          "Invalid catalogue types")
    check(sorted(actual, key=lambda row: row["protocol"]) == expected, "Release catalogue mismatch")
    return expected


def fingerprint(path):
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for part in iter(lambda: handle.read(65536), b""):
            digest.update(part)
    return digest.hexdigest()


def verify_client(client, expected):
    check(re.fullmatch("[0-9a-f]{64}", expected), "Expected an exact lowercase SHA-256")
    check(client.is_file() and os.access(client, os.X_OK), "Client must be an executable file")
    check(fingerprint(client) == expected, "Client checksum mismatch")


def run(client, expected):
    verify_client(client, expected)
    start = time.monotonic()
    report = {
        "kind": "early-loopback", "clientSHA256": expected, "python": sys.version.split()[0],
        "catalogue": catalogue(client), "timeoutMs": CLI_TIMEOUT_MS,
        "families": [], "tests": [],
    }
    for family, host in LOOPBACK.items():
        if family == socket.AF_INET6 and not socket.has_ipv6:
            report["families"].append({"host": host, "skipped": "IPv6 unavailable in Python"})
            continue
        results = []
        for number, token, case in plan():
            check(time.monotonic() - start < 90, "Suite time budget exhausted")
            try:
                listener = listen(family)
            except OSError as exc:
                if family != socket.AF_INET6 or results or exc.errno not in (
                        errno.EAFNOSUPPORT, errno.EPROTONOSUPPORT, errno.EADDRNOTAVAIL, errno.ENOPROTOOPT):
                    raise
                report["families"].append({"host": host, "skipped": str(exc)})
                break
            with listener:
                result = run_case(client, listener, number, token, case)
            results.append(result)
            if not result["ok"]:
                print(host, token, case, result["failure"], file=sys.stderr)
        else:
            passed = [r for r in results if r["ok"]]
            labels = {case: [r["token"] for r in passed if r["case"] == case]
                      for case in ("status", "login", "refuse")}
            report["families"].append({
                "host": host, "passed": len(passed), "total": len(results),
                "verifiedLabels": labels,
                "negativeEchoes": len(labels["login"]),
                "refusalsWithoutFurtherBytes": sum(r["case"] in CHALLENGES for r in passed),
            })
            print(f"{host} {len(passed)}/{len(results)}", file=sys.stderr)
        report["tests"].extend(results)
    verify_client(client, expected)
    report["total"] = len(report["tests"])
    report["passed"] = sum(r["ok"] for r in report["tests"])
    report["durationMs"] = int((time.monotonic() - start) * 1000)
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--client", type=Path, required=True)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--report", type=Path, required=True)
    args = parser.parse_args()
    try:
        check(not os.path.lexists(args.report), "Report already exists")
        result = run(args.client.resolve(strict=True), args.sha256)
        with open(args.report, "x", encoding="utf-8",
                  opener=lambda path, flags: os.open(path, flags, 0o600)) as output:
            json.dump(result, output, ensure_ascii=True, indent=2)
            output.write("\n")
        print(f"{result['passed']}/{result['total']} loopback checks passed")
        return int(result["passed"] != result["total"])
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        print(exc, file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
