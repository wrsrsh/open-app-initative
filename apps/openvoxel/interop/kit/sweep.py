#!/usr/bin/env python3
"""Audit the complete release_sweep --all receipt and Linux socket trace."""
import argparse
from collections import Counter
import json
from pathlib import Path
import re

from build import check, sha


HOSTS = ("127.0.0.1", "::1")
# SHA-256 of the canonical rows derived from the legacy and schema peers.
# See docs/release-sweep.md. A new roster needs an independent review.
ROSTER = "3f6bceb73e3a1eb2b653a7838acc2d481c7948dd9cb0e4ac0294c5eb415a958a"


def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(",", ":")).encode()


def receipt(raw, pin):
    check(re.fullmatch("[0-9a-f]{64}", pin), "expected a lowercase SHA-256")
    check(len(raw) <= 16384, "oversized sweep report")
    data = json.loads(raw)
    check(isinstance(data, dict), "expected sweep report")
    rows = data.get("releases")
    check(sha(canonical(rows)) == ROSTER, "unexpected release roster or stage")
    expected = {
        "kind": "voxel-link-sweep", "schema_version": 1, "synthetic": True,
        "ok": True, "client_sha256": pin, "checks": 792, "connections": 960,
        "hosts": HOSTS, "names": 104, "releases": rows, "authentication_stops": 208,
        "stages": {"play": 84, "offline_login": 7, "first_reply": 13},
        "early_echoes": 14, "play_entries": 336, "position_replies": 336,
        "play_echoes": 336,
    }
    # Also reject duplicate fields, trailing records and JSON type changes.
    check(raw == canonical(expected) + b"\n", "unexpected sweep result or client pin")
    return rows


def verify_selection(data, row, pin):
    """Check every line of the public launcher against one trusted roster row."""
    stages = {"play": "Play entry", "offline_login": "offline login", "first_reply": "first reply only"}
    stage = row["stage"]
    play = 4 if stage == "play" else 0
    early = 2 if stage == "offline_login" else 0
    expected = (
        "Kit checksums match.\n"
        f"PASS   {row['release']} (protocol {row['protocol']}) reached {stages[stage]} in "
        f"{row['checks']} checks on IPv4 and IPv6 loopback.\n"
        f"Matched {play} position replies, {play} Play echoes and {early} early echoes.\n"
        "2 authentication stops, zero responses. All peers were synthetic.\n"
        f"Client SHA-256   {pin}\n"
    )
    check(data == expected.encode("ascii"), f"incorrect selector output for {row['release']}")


def address(host, port):
    if host == "::1":
        return (f"{{sa_family=AF_INET6, sin6_port=htons({port}), sin6_flowinfo=htonl(0), "
                'inet_pton(AF_INET6, "::1", &sin6_addr), sin6_scope_id=0}', 28)
    return (f'{{sa_family=AF_INET, sin_port=htons({port}), sin_addr=inet_addr("127.0.0.1")}}', 16)


class Trace:
    """Tie each connect to the assigned port of that case, including auto."""

    def __init__(self, text):
        self.lines = iter(text.splitlines())
        self.calls = Counter()
        self.runner = None
        self.children = set()

    def read(self, name, pattern):
        line = next(self.lines, "")
        match = re.fullmatch(r"\s*([1-9]\d*)\s+" + name + pattern, line)
        check(match, f"unexpected trace at {name} call {self.calls[name] + 1}")
        self.calls[name] += 1
        return match.groups()

    def socket(self, host):
        family = "AF_INET6" if host == "::1" else "AF_INET"
        return self.read("socket", rf"\({family}, SOCK_STREAM\|SOCK_CLOEXEC, "
                         r"IPPROTO_(?:IP|TCP)\)\s+= (\d+)")

    def case(self, host, automatic):
        pid, fd = self.socket(host)
        if self.runner is None:
            self.runner = pid
        check(pid == self.runner, "unexpected listener process")
        addr, size = address(host, 0)
        for op, args in [("bind", f"({fd}, {addr}, {size})"), ("listen", f"({fd}, 128)")]:
            check(self.read(op, re.escape(args) + r"\s+= 0") == (pid,), "listener PID changed")
        bound, _ = address(host, "PORT")
        args = re.escape(f"({fd}, {bound}, [128 => {size}])").replace("PORT", r"([1-9]\d{0,4})")
        owner, port = self.read("getsockname", args + r"\s+= 0")
        check(owner == pid and int(port) <= 65535, "invalid listener address")
        dest, _ = address(host, port)
        child = None
        for _ in range(2 if automatic else 1):
            client, sock = self.socket(host)
            if child is None:
                check(client != pid and client not in self.children, "expected a new client")
                self.children.add(client)
                child = client
            check(client == child, "different client after detection")
            endpoint = re.escape(f"({sock}, {dest}, {size})")
            result = r"\s+= (?:0|-1 EINPROGRESS \(Operation now in progress\))"
            check(self.read("connect", endpoint + result) == (client,), "connect PID changed")


def audit_cases(text, rows):
    trace = Trace(text)
    for row in rows:
        for host in HOSTS:
            for _ in range(3):
                trace.case(host, False)
            if row["stage"] == "play":
                trace.case(host, True)
    check(next(trace.lines, None) is None, "extra socket calls")
    check(len(trace.children) == sum(row["checks"] for row in rows), "wrong process count")
    return dict(trace.calls)


def audit(text, rows):
    counts = audit_cases(text, rows)
    check(counts == {
        "socket": 1752, "bind": 792, "listen": 792, "getsockname": 792, "connect": 960,
    }, "incomplete sweep")
    return counts


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--trace", type=Path, required=True)
    args = parser.parse_args()
    raw = args.report.read_bytes()
    rows = receipt(raw, args.sha256)
    trace = args.trace.read_bytes()
    counts = audit(trace.decode("ascii"), rows)
    print(json.dumps({"clientSHA256": args.sha256, "reportSHA256": sha(raw),
                      "traceSHA256": sha(trace), "syscalls": counts, "ok": True},
                     sort_keys=True))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        raise SystemExit(str(error)) from error
