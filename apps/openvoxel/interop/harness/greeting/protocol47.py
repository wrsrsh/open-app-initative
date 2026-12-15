#!/usr/bin/env python3
"""Check both meanings of 47 against a pinned executable and audit the socket trace."""

import argparse
from collections import Counter
from hashlib import sha256
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import sys
import time

from audit import Trace, exact
from greeting_cases import HOSTS, TIMEOUT_MS
from peer import Failure, check, decode, no_pending_connection, remaining, verify_client
from wire47 import ERRORS, exchange, expected_output, fingerprint, initial, plan, verify_output


KIND = "voxel-link-protocol-47-v1"


def invoke(client, server, host, port, case):
    endpoint = f"[{host}]:{port}" if host == "::1" else f"{host}:{port}"
    cmd = [client, case.operation, endpoint, "--protocol", case.selector,
           "--json", "--timeout-ms", str(TIMEOUT_MS)]
    if case.operation == "join":
        cmd.extend(["--until", "disconnect"])
    if case.outcome == "profile":
        cmd.extend(["--name", "bad-profile"])
    deadline = time.monotonic() + 5
    with subprocess.Popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE, env={"LC_ALL": "C"}) as proc:
        try:
            wire = []
            for phase in case.phases():
                while True:
                    server.settimeout(min(0.1, remaining(deadline)))
                    try:
                        conn, addr = server.accept()
                        break
                    except TimeoutError:
                        check(proc.poll() is None, "client exited before connecting")
                with conn:
                    check(addr[0] == host, "unexpected peer address")
                    wire.append(exchange(conn, phase, case.outcome, host, port, deadline))
            status = proc.wait(timeout=remaining(deadline))
            no_pending_connection(server)
            result = verify_output(case, status, proc.stdout.read(4097), proc.stderr.read(1))
            return wire, status, result
        finally:
            if proc.poll() is None:
                proc.kill()
                proc.wait()


def run_case(client, host, case):
    check(host in HOSTS, "invalid loopback address")
    row = dict(host=host, operation=case.operation, selector=case.selector, outcome=case.outcome)
    family = socket.AF_INET6 if host == "::1" else socket.AF_INET
    try:
        with socket.socket(family, socket.SOCK_STREAM) as server:
            if family == socket.AF_INET6:
                server.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 1)
            server.bind((host, 0))
            server.listen(1)
            port = server.getsockname()[1]
            wire, status, result = invoke(client, server, host, port, case)
            row.update(port=port, wire=wire, exit=status, ok=True, result=result)
    except Failure as exc:
        row.update(ok=False, failure=str(exc))
    except (OSError, subprocess.SubprocessError) as exc:
        row.update(ok=False, failure=type(exc).__name__)
    return row


def report(rows, pin):
    return dict(kind=KIND, clientSHA256=pin, timeoutMs=TIMEOUT_MS,
                total=len(rows), passed=sum(row["ok"] for row in rows), tests=rows)


def run(client, pin, path):
    check(not os.path.lexists(path), "report already exists")
    verify_client(client, pin)
    rows = [run_case(client, host, case) for host in HOSTS for case in plan()]
    verify_client(client, pin)
    result = report(rows, pin)
    with open(path, "x", encoding="utf-8",
              opener=lambda name, flags: os.open(name, flags, 0o600)) as output:
        json.dump(result, output, indent=2)
        output.write("\n")
    print(f"{result['passed']}/{result['total']} protocol 47 checks passed")
    return int(result["passed"] != result["total"])


def verify(data, text, pin):
    check(re.fullmatch("[0-9a-f]{64}", pin), "invalid client digest")
    rows = data.get("tests")
    tests = [(host, case) for host in HOSTS for case in plan()]
    check(type(rows) is list and len(rows) == len(tests), "incomplete protocol 47 plan")
    trace = Trace(text)
    connections, outcomes, pairs = Counter(), Counter(), {}
    refused = 0
    for row, (host, case) in zip(rows, tests):
        check(type(row) is dict, "unexpected row")
        port = row.get("port")
        check(type(port) is int and 0 < port <= 65535, "invalid listener port")
        trace.endpoint(host)
        wire = []
        for phase in case.phases():
            trace.endpoint(host, port)
            connections[host] += 1
            expected = fingerprint(phase, host, port, initial(phase, host, port))
            wire.append(dict(expected, clientEOF=True))
        exact(row, dict(host=host, operation=case.operation, selector=case.selector,
                        outcome=case.outcome, port=port, ok=True, wire=wire,
                        exit=int(case.outcome in ERRORS), result=expected_output(case)[1]))
        if not wire:
            refused += 1
        outcomes[case.outcome] += 1
        for receipt in row["wire"]:
            phase = receipt["phase"]
            if phase != "detect":
                common = receipt["withoutPortSHA256"]
                check(pairs.setdefault((host, phase), common) == common,
                      "named and numeric handshakes disagree")
    exact(data, report(rows, pin))
    for host in HOSTS:
        check(pairs[host, "legacy-greeting"] != pairs[host, "join"], "wire families collapsed")
    return dict(clientSHA256=pin, verifiedCases=len(rows), connectionsByHost=dict(connections),
                outcomes=dict(outcomes), noConnectCases=refused, syscalls=trace.finish())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--client", type=Path, help="run a trusted client")
    action.add_argument("--trace", type=Path, help="audit the report against its socket trace")
    parser.add_argument("--report", type=Path, required=True)
    parser.add_argument("--sha256", required=True)
    args = parser.parse_args()
    try:
        if args.client is not None:
            return run(args.client.resolve(strict=True), args.sha256, args.report)
        for path in (args.report, args.trace):
            check(path.is_file() and 0 < path.stat().st_size <= 1_000_000, "invalid evidence file")
        raw, trace = args.report.read_bytes(), args.trace.read_bytes()
        result = verify(decode(raw), trace.decode("ascii"), args.sha256)
        result.update(reportSHA256=sha256(raw).hexdigest(), traceSHA256=sha256(trace).hexdigest())
        print(json.dumps(result, sort_keys=True, indent=2))
        return 0
    except Failure as exc:
        print(exc, file=sys.stderr)
    except (OSError, ValueError, RecursionError) as exc:
        print(type(exc).__name__, file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
