#!/usr/bin/env python3
"""Review a completed early-loopback report and its own Linux strace."""

import argparse
from collections import Counter
import json
from pathlib import Path
import re

from peer import CHALLENGES, check, fingerprint, plan


def calls(trace):
    for line in trace.splitlines():
        if re.search(r"--- SIGCHLD |<\.\.\. (socket|bind|listen|connect) resumed>", line):
            continue
        match = re.match(r"\s*(?:\d+\s+)?(socket|bind|listen|connect)\(", line)
        check(match, "Unexpected trace line")
        op = match[1]
        if op == "listen":
            yield (op,)
        elif op == "socket":
            sock = re.search(r"socket\((AF_INET6?), SOCK_STREAM[|,]", line)
            check(sock, "Unexpected socket type")
            yield op, sock[1]
        else:
            port = re.search(r"sin6?_port=htons\((\d+)\)", line)
            check(port, "Missing port")
            if 'sa_family=AF_INET,' in line and 'sin_addr=inet_addr("127.0.0.1")' in line:
                host = "127.0.0.1"
            elif 'sa_family=AF_INET6,' in line and 'inet_pton(AF_INET6, "::1", &sin6_addr)' in line:
                host = "::1"
            else:
                raise ValueError("Unexpected socket address")
            yield op, host, int(port[1])


def verify(report, trace):
    check(report["kind"] == "early-loopback", "Wrong report kind")
    families = report["families"]
    check([f["host"] for f in families] == ["127.0.0.1", "::1"], "Wrong address families")
    check("skipped" not in families[0], "Missing IPv4 evidence")
    expected = [(f["host"], n, token, case) for f in families if "skipped" not in f
                for n, token, case in plan()]
    tests = report["tests"]
    check(len(tests) == report["total"] == report["passed"] == len(expected), "Incomplete run")
    wanted = []
    refused = 0
    for test, entry in zip(tests, expected):
        host, port = test["host"], test["port"]
        family = "AF_INET6" if host == "::1" else "AF_INET"
        check((host, test["protocol"], test["token"], test["case"]) == entry, "Unexpected case order")
        check(test["ok"] is True and test["clientEOF"] is True and
              test["extraClientByteObserved"] is False, "Missing clean client close")
        check(type(port) is int and 0 < port <= 65535, "Invalid peer port")
        wanted.extend([("socket", family), ("bind", host, 0), ("listen",),
                       ("socket", family), ("connect", host, port)])
        for record in test["wire"]:
            check(len(bytes.fromhex(record["hex"])) == record["length"], "Wire size mismatch")
            if "server" in record:
                check(record["writes"] >= 2, "Missing split writes")
        if test["case"] in CHALLENGES:
            check([r.get("client") for r in test["wire"]] == ["handshake", None] and
                  test["wire"][1]["server"] == "challenge" and test["exit"] == 1 and
                  test["cli"]["kind"] == "Unsupported", "Client did not refuse the challenge")
            refused += 1
        if test["case"] in ("login", "positive"):
            nonce, echo = test["wire"][-2:]
            check(nonce["server"] == "keepalive" and echo["client"] == "echo" and
                  nonce["hex"] == echo["hex"] and echo["length"] == 5, "Keepalive mismatch")
    actual = list(calls(trace))
    check(actual == wanted, "Trace differs from the exact loopback connection plan")
    return {"connectionsByHost": dict(Counter(t["host"] for t in tests)), "refusals": refused,
            "syscalls": dict(Counter(call[0] for call in actual))}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("trace", type=Path)
    args = parser.parse_args()
    report = json.loads(args.report.read_text(encoding="utf-8"))
    result = verify(report, args.trace.read_text(encoding="utf-8"))
    result.update(clientSHA256=report["clientSHA256"], reportSHA256=fingerprint(args.report),
                  traceSHA256=fingerprint(args.trace))
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
