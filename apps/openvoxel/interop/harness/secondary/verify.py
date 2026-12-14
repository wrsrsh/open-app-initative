#!/usr/bin/env python3
"""Recheck the identities, exchanges and exact local socket sequence."""

import argparse
from collections import Counter
from hashlib import sha256
import itertools
import json
from pathlib import Path
import sys

# Reuse the strict socket and address parser from the early protocol harness.
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "legacy"))
from audit import calls


def require(ok, description):
    if not ok:
        raise ValueError(description)


def verify(report, trace):
    hosts = ("::1", "127.0.0.1")
    plan = list(itertools.product(hosts, (776, 777, 778), ("status", "keepalive", "disconnect")))
    require(report["library"] == "github.com/ezchr/go-mcjava v0.2.9", "Unexpected codec")
    require(report["passed"] == len(report["tests"]) == len(plan), "Incomplete matrix")
    expected = []
    for test, case in zip(report["tests"], plan):
        host, number, mode = case
        require((test["host"], test["protocol"], test["mode"]) == case, "Incorrect case order")
        port = test["port"]
        require(type(port) is int and 0 < port < 65536, "Invalid port")
        family = "AF_INET6" if host == "::1" else "AF_INET"
        expected.extend([("socket", family), ("bind", host, 0), ("listen",),
                         ("socket", family), ("connect", host, port)])
        client = test["client"]
        require(test["ok"] is True and client["ok"] is True and client["protocol"] == number, "CLI mismatch")
        events = [event.split()[0] for event in test["events"]]
        if mode == "status":
            require(client["kind"] == "status" and client["ping_us"] > 0, "Missing status ping")
            require(events == ["<handshake", "<status.request", ">status.response",
                               "<status.ping", ">status.pong"], "Incomplete status exchange")
            continue
        pattern = ["<handshake", "<login.hello", ">login.compression"]
        if number == 778 and mode == "disconnect":
            pattern.extend([">login.apply_options", "<login.options_applied"])
        pattern.extend([">login.finished", "<login.ack", "<config.settings", ">config.packs",
                        "<config.reply", ">config.keepalive", "<config.echo", ">config.registry",
                        ">config.finish", "<config.done", ">play.join", ">play.position",
                        "<play.confirm", "<play.loaded", ">play.ping", "<play.pong",
                        ">play.keepalive", "<play.echo"])
        if mode == "disconnect":
            pattern.append(">play.disconnect")
        require(events == pattern, "Unexpected control exchange sequence")
        require(client["kind"] == "join" and client["joined"] is True, "Missing Play entry")
        require(client["frames_in"] == test["sent"] == sum(e.startswith(">") for e in events),
                "Wrong inbound count")
        require(client["frames_out"] == test["received"] == sum(e.startswith("<") for e in events),
                "Wrong outbound count")
        require(client["decoded_bytes"] == test["decodedBytes"], "Wrong byte count")
        require(client["keepalives"] == client["teleports"] == client["configurations"] == 1,
                "Wrong control counts")
        nonce = int(test["playNonce"])
        require(abs(nonce) > 2**53 and nonce % 2 == 1 and
                (nonce < 0) == client["disconnected"] == (mode == "disconnect"), "Wrong challenge")
    observed = list(calls(trace))
    require(observed == expected, "Wrong address, socket type, port, order or number of calls")
    return {
        "connections": dict(Counter(t["host"] for t in report["tests"])),
        "syscalls": dict(Counter(row[0] for row in observed)),
        "operations": dict(Counter(t["mode"] for t in report["tests"])),
        "clientSHA256": report["clientSHA256"],
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("trace", type=Path)
    args = parser.parse_args()
    raw = args.report.read_bytes()
    trace = args.trace.read_bytes()
    summary = verify(json.loads(raw), trace.decode())
    summary.update(reportSHA256=sha256(raw).hexdigest(), traceSHA256=sha256(trace).hexdigest())
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
