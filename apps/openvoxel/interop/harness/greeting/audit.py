#!/usr/bin/env python3
"""Compare a complete greeting report to its Linux socket-only trace."""

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
import sys

from greeting_cases import COMPLETE, HOSTS, KINDS, TIMEOUT_MS, greeting, plan
from peer import Failure, check, decode, fragments, summary


def exact(actual, expected):
    # Ordinary Python equality would equate false with 0 and 1.0 with 1.
    check(json.dumps(actual, sort_keys=True) == json.dumps(expected, sort_keys=True),
          "report fields differ from the greeting plan")


def verify_row(row, case, host, suite="baseline"):
    check(type(row) is dict, "invalid row")
    port = row.get("port")
    check(type(port) is int and 0 < port <= 65535, "invalid listener port")
    complete = case.expected in COMPLETE
    elapsed = row.get("elapsedUs")
    if complete:
        check(type(elapsed) is int and 0 <= elapsed <= TIMEOUT_MS * 1000, "invalid elapsed time")
    wire = None
    if case.data is not None:
        check(type(row.get("wire")) is dict, "missing exchange")
        duration = row["wire"].get("replyToCloseMs")
        check(type(duration) is int and 0 <= duration <= 5000, "invalid close time")
        if case.expected == "TimedOut":
            check(1400 <= duration <= 2450, "wrong timeout interval")
        wire = {"requestBytes": len(greeting(case.protocol, host, port, case.name)),
                "requestMatched": True, "replyBytes": len(case.data),
                "writes": len(fragments(case)), "clientEOF": True,
                "extraClientByteObserved": False, "replyToCloseMs": duration}
    expected = {"host": host, "port": port, "scenario": case.scenario,
                "selector": case.selector, "protocol": case.protocol,
                "expected": case.expected, "ok": True, "exit": 0 if complete else 1,
                "elapsedUs": elapsed if complete else None, "wire": wire}
    if suite == "protocol-39" and complete:
        expected["flags"] = {"response_sent": False, "login": False, "play": False}
    exact(row, expected)


def address(host, port):
    if host == "::1":
        return ("{sa_family=AF_INET6, sin6_port=htons(%d), sin6_flowinfo=htonl(0), "
                'inet_pton(AF_INET6, "::1", &sin6_addr), sin6_scope_id=0}, 28' % port)
    return ('{sa_family=AF_INET, sin_port=htons(%d), sin_addr=inet_addr("127.0.0.1")}, 16'
            % port)


class Trace:
    """Read one complete strace call at a time, in the precise planned order."""

    def __init__(self, text):
        self.lines = iter(text.splitlines())
        self.runner = None
        self.counts = Counter()

    def consume(self, op, pattern):
        line = next(self.lines, "")
        match = re.fullmatch(r"\s*(\d+)\s+" + pattern, line)
        check(match, "trace differs from the expected " + op + " call")
        self.counts[op] += 1
        return match.groups()

    def endpoint(self, host, port=None):
        family = "AF_INET6" if host == "::1" else "AF_INET"
        pid, fd = self.consume(
            "socket", rf"socket\({family}, SOCK_STREAM(?:\|SOCK_CLOEXEC)?, "
            r"IPPROTO_(?:IP|TCP)\)\s+= (\d+)")
        if port is None:
            if self.runner is None:
                self.runner = pid
            check(pid == self.runner, "unexpected listener process")
            bind = re.escape(f"bind({fd}, {address(host, 0)})")
            check(self.consume("bind", bind + r"\s+= 0") == (pid,), "bind process mismatch")
            listen = re.escape(f"listen({fd}, 1)")
            check(self.consume("listen", listen + r"\s+= 0") == (pid,), "listen process mismatch")
        else:
            check(pid != self.runner, "listener initiated a connection")
            connect = re.escape(f"connect({fd}, {address(host, port)})")
            result = r"\s+= (?:0|-1 EINPROGRESS \(Operation now in progress\))"
            check(self.consume("connect", connect + result) == (pid,), "connect process mismatch")

    def finish(self):
        check(next(self.lines, None) is None, "unplanned extra syscall")
        return dict(self.counts)


def verify(report, text, sha, suite="baseline"):
    check(re.fullmatch("[0-9a-f]{64}", sha), "invalid client digest")
    rows = report.get("tests")
    scenarios = [(host, case) for host in HOSTS for case in plan(suite)]
    check(type(rows) is list and len(rows) == len(scenarios), "incomplete report")
    trace = Trace(text)
    connected = Counter()
    for row, (host, case) in zip(rows, scenarios):
        verify_row(row, case, host, suite)
        trace.endpoint(host)
        if case.data is not None:
            trace.endpoint(host, row["port"])
            connected[host] += 1
    counts = trace.finish()
    version, duration = report.get("python"), report.get("durationMs")
    check(type(version) is str and re.fullmatch(r"3\.\d+\.\d+", version), "invalid Python version")
    check(type(duration) is int and duration > 0, "invalid duration")
    exact(report, {"kind": KINDS[suite], "schema": 1, "clientSHA256": sha,
                   "python": version, "timeoutMs": TIMEOUT_MS, "total": len(rows),
                   "passed": len(rows), "durationMs": duration,
                   "verifiedByHost": summary(rows), "tests": rows})
    return {"clientSHA256": sha, "connectionsByHost": dict(connected),
            "noConnectCases": len(rows) - sum(connected.values()), "syscalls": counts,
            "verifiedCases": len(rows), "verifiedByHost": report["verifiedByHost"]}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sha256", required=True)
    parser.add_argument("--suite", choices=KINDS, default="baseline")
    parser.add_argument("report", type=Path)
    parser.add_argument("trace", type=Path)
    args = parser.parse_args()
    try:
        for path in (args.report, args.trace):
            check(path.is_file() and 0 < path.stat().st_size <= 1_000_000,
                  "invalid or oversized evidence file")
        raw, trace = args.report.read_bytes(), args.trace.read_bytes()
        result = verify(decode(raw), trace.decode("ascii"), args.sha256, args.suite)
        result.update(reportSHA256=hashlib.sha256(raw).hexdigest(),
                      traceSHA256=hashlib.sha256(trace).hexdigest())
        print(json.dumps(result, sort_keys=True, indent=2))
        return 0
    except Failure as exc:
        print(exc, file=sys.stderr)
    except (OSError, ValueError, RecursionError) as exc:
        print(type(exc).__name__, file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
